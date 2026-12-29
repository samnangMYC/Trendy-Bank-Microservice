You work unattended in C:\Trendy-Bank-Microservice, branch refactor/flexcube, database schema BANKING_DEV.
Nobody can answer questions. If a decision is missing, take the safest option and write it under "Decisions" in the result
file. If you cannot finish safely, undo your database changes, stop, and explain why.

Rules
- Run all SQL through tools/db/sql.sh. Never print a password. Do not go around a refused command.
- Do not drop or empty tables, and do not delete rows that were there before. Only add tables, columns, constraints, seed rows.
- Keep the signatures and error codes that the Java services call (PKG_CUSTOMER_*, PKG_ACCOUNT_*, GWPKS_FTSERVICE, VW_*),
  unless the step says otherwise. New parameters go last, with a default.
- One package = one responsibility. Order of stages: resolve reference, check mandatory, product default, enrich, default and
  validate, upload, process. KERNEL = product rules, CUSTOM = rules of this bank.
- Only the outer caller commits. Services return FALSE with a code and text, or raise -201xx, as the package does today.
- SQL lives in db/oracle/<area>/ and is run by db/oracle/install.sql. Every script can be run twice without harm.
- FLEXCUBE facts come from Oracle's public guides. Never present a guessed name as a real FLEXCUBE name; say it is ours.
- Write a failing test first, then the code. Test data is rolled back.

Finish
1. Run db/oracle/test/run_all.sql, then the Java tests of account-service, customer-service and fund-transfer-service.
2. No object may be invalid, except those listed in db/oracle/known_invalid.txt.
3. Write tools/flexcube-refactor/results/NN.md, one page: what changed, decisions, test numbers, what to check by hand.
4. Commit everything as one local commit. Do not push. Do not edit status.csv.

How to use the tools here
- You may run only: bash tools/db/sql.sh, ./gradlew, ls, mkdir, and git status, diff, log, show, add, mv, commit, ls-files.
  Everything else is refused. Run one command per call, without cd, pipes or redirects. Use Read, Grep, Glob, Write and Edit
  for files. You cannot change tools/db, the scripts, the prompts or status.csv; the runner fails the step if you do.
- bash tools/db/sql.sh [--strict] [--out db/oracle/<file>] <file.sql>. Nothing is saved unless the script says COMMIT (DDL
  saves by itself). Without --strict it goes on after an error and still ends with exit code 0, so read the output.
  Use --out for large exports. Put helper scripts that should not be kept in db/oracle/tmp/ (git ignores it).
- The runner makes a backup before you start, and a person reviews your work afterwards.
- db/oracle/test/run_all.sql must end with an error (RAISE_APPLICATION_ERROR) if any test failed, and roll back its data. The
  runner runs it with --strict, then "./gradlew test --rerun-tasks --continue --parallel", and trusts only its own results.
- Do not add reports/ to git. End the commit message with: Co-Authored-By: Claude <noreply@anthropic.com>
- Read the results of the earlier steps in tools/flexcube-refactor/results/ first.
