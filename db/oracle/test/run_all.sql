-- All SQL tests. Every test rolls its data back; the first file with a failed test stops the run:
--   bash tools/db/sql.sh --strict db/oracle/test/run_all.sql
@@ft_flow_test.sql
@@ft_errors_test.sql
@@account_closure_test.sql
PROMPT All SQL tests passed.
