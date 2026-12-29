#!/usr/bin/env bash
# Runs the refactor one step at a time. A step starts only when a person approved all steps before it.
#   refactor.sh run          start the next step (the scheduled task does this)
#   refactor.sh status       show all steps
#   refactor.sh approve NN   accept step NN
#   refactor.sh restore NN   undo step NN: git and database go back to before it
# States: TODO, RUNNING, REVIEW, FAILED, APPROVED
set -uo pipefail
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
. "$HERE/../db/common.sh"
cd "$ROOT" || exit 1
STATUS=${REFACTOR_STATUS:-$HERE/status.csv}
PROMPTS=${REFACTOR_PROMPTS:-$HERE/prompts}
LOGS=$HERE/logs
BRANCH=refactor/flexcube
CLAUDE=${CLAUDE_BIN:-$HOME/.local/bin/claude.exe}
GUARDED="tools/db tools/flexcube-refactor/prompts tools/flexcube-refactor/*.sh tools/flexcube-refactor/*.ps1 .gitattributes .gitignore"
mkdir -p "$LOGS"

say()       { echo "$(date '+%F %T')  $*" | tee -a "$LOGS/runner.log"; }
field()     { awk -F, -v n="$1" -v f="$2" '$1==n {print $f}' "$STATUS"; }
# step, state, commit before the step, name of the backup
set_state() {
    awk -F, -v OFS=, -v n="$1" -v s="$2" -v c="${3-}" -v b="${4-}" -v d="$(date '+%F %T')" \
        '$1==n {$3=s; $4=d; if (c!="") $5=c; if (b!="") $6=b} {print}' "$STATUS" > "$STATUS.new" && mv "$STATUS.new" "$STATUS"
}
dirty()     { git status --porcelain -- . ':(exclude)reports'; }
oracle_up() { [ "$(echo "SELECT 'UP' FROM DUAL;" | bash tools/db/sql.sh --strict 2>/dev/null | tr -d ' \r\n')" = UP ]; }

run_tests() {   # log file
    { echo "== SQL tests"; [ -f db/oracle/test/run_all.sql ] && bash tools/db/sql.sh --strict db/oracle/test/run_all.sql; } >> "$1" 2>&1 \
        || { say "SQL tests failed or are missing"; return 1; }
    local bad
    bad=$(echo "SELECT DISTINCT OBJECT_NAME FROM USER_OBJECTS WHERE STATUS <> 'VALID' ORDER BY 1;" | bash tools/db/sql.sh --strict | tr -d ' \r' \
          | grep . | grep -vxFf <(tr -d ' \r' < db/oracle/known_invalid.txt 2>/dev/null | grep .))
    [ -z "$bad" ] || { say "Invalid objects:" $bad; return 1; }
    echo "== Java tests" >> "$1"
    ./gradlew test --rerun-tasks --continue --console=plain >> "$1" 2>&1 || { say "Java tests failed"; return 1; }
}

cmd_run() {
    local n state rest base backup log prompt
    mkdir "$LOGS/lock" 2>/dev/null || { say "Another run is active (or it crashed: then delete $LOGS/lock)"; exit 1; }
    trap 'rmdir "$LOGS/lock"' EXIT
    while IFS=, read -r n _ state rest; do
        case "$state" in
            APPROVED) ;;
            TODO)     break ;;
            state)    ;;
            *)        say "Step $n is $state. Look at it first: approve.ps1 $n or restore.ps1 $n"; exit 0 ;;
        esac
        n=
    done < "$STATUS"
    [ -n "$n" ] || { say "All steps are approved. Nothing to do."; exit 0; }

    [ "$(git branch --show-current)" = "$BRANCH" ] || { say "Not started: switch to branch $BRANCH"; exit 1; }
    [ -z "$(dirty)" ] || { say "Not started: there are uncommitted changes"; dirty; exit 1; }
    oracle_up || { say "Not started: Oracle does not answer. Is Docker running?"; exit 1; }

    base=$(git rev-parse HEAD)
    backup="before_${n}_$(date +%Y%m%d_%H%M%S)"
    log="$LOGS/$n-$(date +%Y%m%d-%H%M%S).log"
    say "Step $n: backup $backup"
    bash tools/db/backup.sh "$backup" >> "$log" 2>&1 || { say "Not started: the backup failed, see $log"; exit 1; }
    set_state "$n" RUNNING "$base" "$backup"

    say "Step $n: Claude starts, log $log"
    prompt=$(cat "$PROMPTS/00-rules.md"; echo; cat "$PROMPTS/$n.md")
    printf '%s\n' "$prompt" | timeout "${STEP_TIMEOUT:-4h}" "$CLAUDE" -p --permission-mode dontAsk \
        --allowedTools "Read" "Glob" "Grep" "Edit(/**)" "Write(/**)" "Bash(bash tools/db/sql.sh:*)" "Bash(./gradlew:*)" "Bash(ls:*)" "Bash(mkdir:*)" \
            "Bash(git status:*)" "Bash(git diff:*)" "Bash(git log:*)" "Bash(git show:*)" "Bash(git ls-files:*)" \
            "Bash(git add:*)" "Bash(git mv:*)" "Bash(git commit:*)" \
        --disallowedTools "Edit(/tools/db/**)" "Write(/tools/db/**)" "Edit(/tools/flexcube-refactor/prompts/**)" "Write(/tools/flexcube-refactor/prompts/**)" \
            "Edit(/tools/flexcube-refactor/*.*)" "Write(/tools/flexcube-refactor/*.*)" "Edit(/.git*)" "Write(/.git*)" "Edit(/.claude/**)" "Write(/.claude/**)" \
        >> "$log" 2>&1
    local code=$? failed=
    [ $code = 0 ] || { say "Claude ended with code $code"; failed=1; }
    [ "$(git branch --show-current)" = "$BRANCH" ] || { say "The branch was changed"; failed=1; }
    [ -z "$(dirty)" ] || { say "Uncommitted changes were left behind"; failed=1; }
    [ "$(git rev-parse HEAD)" != "$base" ] || { say "Nothing was committed"; failed=1; }
    [ -z "$(git diff --name-only "$base" -- $GUARDED)" ] || { say "Protected files were changed"; failed=1; }
    [ -f "$HERE/results/$n.md" ] || { say "results/$n.md is missing"; failed=1; }
    run_tests "$log" || failed=1
    if [ -n "$failed" ]; then
        set_state "$n" FAILED; say "Step $n: FAILED. Log: $log"; exit 1
    fi
    set_state "$n" REVIEW
    say "Step $n: ready for review. Read tools/flexcube-refactor/results/$n.md, then approve.ps1 $n or restore.ps1 $n"
}

cmd_approve() {
    local state; state=$(field "$1" 3)
    case "$state" in
        REVIEW) ;;
        FAILED) read -r -p "Step $1 FAILED. Type yes to accept it anyway: " a; [ "$a" = yes ] || exit 1 ;;
        *) echo "Step $1 is '${state:-unknown}'. Only REVIEW or FAILED can be approved."; exit 1 ;;
    esac
    set_state "$1" APPROVED; say "Step $1: approved"
}

cmd_restore() {
    local n=$1 state base backup last safe
    state=$(field "$n" 3); base=$(field "$n" 5); backup=$(field "$n" 6)
    [ -n "$state" ] && [ "$state" != TODO ] && [ -n "$base" ] && [ -n "$backup" ] || { echo "Step $n has nothing to undo."; exit 1; }
    last=$(awk -F, 'NR>1 && $3!="TODO" {x=$1} END {print x}' "$STATUS")
    [ "$n" = "$last" ] || { echo "Undo step $last first."; exit 1; }
    [ "$(git branch --show-current)" = "$BRANCH" ] || { echo "Switch to branch $BRANCH first."; exit 1; }
    echo "This undoes step $n:"
    echo "  - git: $BRANCH goes back to ${base:0:7}. The work stays on a branch undone/... and in git stash."
    echo "  - database: ALL objects and data of $DB_USER are replaced by backup $backup."
    echo "    Everything entered in the database after that backup is lost from it. A new backup is made first."
    read -r -p "Type  restore $n  to continue: " a; [ "$a" = "restore $n" ] || { echo "Nothing was changed."; exit 1; }
    safe="undone_${n}_$(date +%Y%m%d_%H%M%S)"
    bash tools/db/backup.sh "$safe" || { echo "Stopped: the new backup failed. Nothing was changed."; exit 1; }
    bash tools/db/restore.sh "$backup" || { echo "The database restore FAILED. The state before it is in backup $safe."; exit 1; }
    [ -z "$(dirty)" ] || git stash push -u -m "$safe" -- . ':(exclude)reports' || exit 1
    git branch "undone/$safe" && git reset --hard "$base" && set_state "$n" TODO
    say "Step $n: undone. Old database: backup $safe. Old commits: branch undone/$safe"
}

case "${1:-}" in
    run)     cmd_run ;;
    status)  awk -F, 'NR==1 {next} {printf "%s  %-45s %-9s %s\n", $1, $2, $3, $4}' "$STATUS" ;;
    approve) cmd_approve "${2:?step number, for example 01}" ;;
    restore) cmd_restore "${2:?step number, for example 01}" ;;
    *)       sed -n '2,8p' "${BASH_SOURCE[0]}"; exit 2 ;;
esac
