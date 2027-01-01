# FLEXCUBE refactor in 10 scheduled steps

Every evening the next step runs in Claude Code, on branch `refactor/flexcube` and in the schema `BANKING_DEV`.
A step starts only after you approved the one before it.
Order: 01, 02, 05 to 09 (fund transfer), then 03 and 04 (customer, account), then 10. Nothing is pushed to GitHub.

## Once
1. `bash tools/db/setup-backup-dir.sh` creates the backup folder. It uses the database administrator in the container.
2. `.\tools\flexcube-refactor\register-task.ps1` schedules the runs at 20:00. Another time: `-At 22:30`.

The computer must be on, Docker must run, you must be logged in, and the branch must be `refactor/flexcube` without
uncommitted changes (`reports/` does not count).

## After each step
| Command (in `tools\flexcube-refactor`) | What it does |
|---|---|
| `.\status.ps1` | Shows all steps |
| read `results\NN.md`, and `git show` | What the step did |
| `.\approve.ps1 NN` | Accept it. The next step runs at the next scheduled time |
| `.\run-next.ps1` | Start the next approved step now |
| `.\restore.ps1 NN` | Undo it: git and the whole database go back to before the step |

`FAILED` means the tests or a safety check failed; the reason is in `logs\runner.log`. Then restore, change the prompt in
`prompts\NN.md` if needed, commit that, and run again. `restore` also removes data that you entered after the step started.

To stop everything: `Unregister-ScheduledTask "FLEXCUBE refactor"`
