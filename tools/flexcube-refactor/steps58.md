# The 58 steps of a FLEXCUBE internal transfer

State before the refactor, 29 Dec 2026, from reports/flexcube-internal-transfer-flow.png.

## 1. Setup before any transfer
- 1.1 Product [Have it] The type of transfer. Every contract takes its defaults from a product. (FTTM_PRODUCT) Before the refactor: IFTK for KHR and IFTU for USD.
- 1.2 Product preferences [Missing] Fields to re-key, back value days, future value allowed, cross currency allowed. Before the refactor: The product table has no such settings. The rules are written in the packages.
- 1.3 Events and accounting [Missing] For each event: which account role, which amount tag, debit or credit. Before the refactor: Debit and credit are fixed in ACPKS_FTDTRONL.
- 1.4 Advices for each event [Missing] Which advice the customer gets, and at which event. Before the refactor: The advice types are fixed in the code.
- 1.5 Transaction limits [Partly] Amount limits, and how many approval levels a high amount needs. (FTTM_LIMIT) Before the refactor: Minimum, maximum and daily limit. No approval levels.The bank and its users
- 1.6 User rights [Partly] Who may enter, amend, delete or authorize, and up to which amount. (SMPKS_USER, SMTB_USER) Before the refactor: Only checks that the user is active. SMTB_ROLE_LIMIT is not read.
- 1.7 Branch date and holidays [Missing] Each branch has its own business date and holiday calendar. (STTM_DATES, STTM_LCL_HOLIDAY) Before the refactor: The tables have data, but the code uses the server clock (SYSDATE).
- 1.8 Exchange rates [Have it] Rates are maintained centrally and picked up by the contract. (CYTB_RATES_HISTORY) Before the refactor: Used for the local currency value.
- 1.9 Deposit GL accounts [Have it] The general ledger account behind each customer account. (FTTM_BRANCH_PARAM) Before the refactor: Taken from the account, then its class, then the branch.
- 1.10 Duplicate check rules [Missing] Which fields to compare, and over how many days. Before the refactor: There is no setup for this.↓

## 2. Entry
- 2.1 Bank screen [Missing] Staff enter the contract in FT Contract Online. (FTDTRONL) Before the refactor: No staff screen, only a REST API.
- 2.2 Gateway or upload [Partly] Other systems send transfers. Upload stops once EOTI is marked. (GWPKS_FTSERVICE.PR_NEW) Before the refactor: REST API calls the gateway package. There is no EOTI check.
- 2.3 Record what came in [Missing] Each uploaded transaction is stored with a status, U for unprocessed. (GWTB_MSG_IN_LOG) Before the refactor: The table exists, but nothing writes to it.Build the contract
- 2.4 Check the user [Partly] The user needs rights for this action. (SMPKS_USER.FN_IS_ACTIVE) Before the refactor: Active user only. Not branch, product or amount.
- 2.5 Give a reference number [Have it] A 16-character number that identifies the contract from now on. (FN_RESOLVE_REF_NUMBERS) Before the refactor: FT + date + sequence.
- 2.6 Apply product defaults [Partly] The product fills in many of the fields. (FN_PRODUCT_DEFAULT) Before the refactor: Only picks the product by currency. No other fields are filled.
- 2.7 Fill in the rest [Have it] Customer, currency, dates and rate. (FN_ENRICH) Before the refactor: Customer from the debit account, today as the date, rate from the rate table.
- 2.8 Or hold, if incomplete [Missing] Save an unfinished contract as Hold. Nothing processes it, not even end of day. Before the refactor: No Hold status.↓

## 3. Validate and save
- 3.1 Mandatory fields [Have it] Accounts, amount and user must be present. (FN_CHECK_MANDATORY) Before the refactor: FT-001 to FT-003.
- 3.2 Accounts and customers [Have it] Both must be open and allow the debit or the credit. (FN_CHECK_ACCOUNT) Before the refactor: Also blocked, frozen and dormant.
- 3.3 Currency and amount [Partly] Two currencies are possible if the product allows it. (FN_DEFAULT_AND_VALIDATE) Before the refactor: One currency only (FT-006).
- 3.4 Value date [Partly] Past dates within the back value days, or future dates if allowed. (FTPKS_FTDTRONL_CUSTOM) Before the refactor: Today only (FT-023). No holiday check.
- 3.5 Duplicate transfer [Partly] Warns if a similar transfer was entered in the last days. (FTPKS_FTDTRONL_KERNEL) Before the refactor: Only refuses the same source reference (FT-017).Decide and store
- 3.6 Limits and balance [Have it] Is the amount within the limits, and is the money available? (FTPKS_FTDTRONL_KERNEL) Before the refactor: Minimum, maximum, daily total and balance (FT-014, 015, 016, 022).
- 3.7 Ignore, override or error [Missing] The bank decides how serious each message is. An override lets the user confirm and continue. (FBTB_OVD) Before the refactor: Every failed check stops the transfer.
- 3.8 Netting group [Missing] Accounts in one netting group are not posted now. The debit amount is blocked until the netting batch. Before the refactor: Always posted one by one.
- 3.9 MIS and advice choice [Missing] Add reporting codes, and choose the advices for this contract. Before the refactor: Not captured.
- 3.10 Save as unauthorized [Have it] Stored and waiting for a second user. It can still be deleted. Event SAVE. (CSTB_CONTRACT, FTTB_CONTRACT_MASTER) Before the refactor: Saved as CAPTURED. The amount is held on account A.↓

## 4. Verify and authorize
- 4.1 Re-key important fields [Missing] The checker types values such as amount, value date or accounts again. A wrong value stops here. (FTDTRAUT) Before the refactor: No re-key.
- 4.2 Verify the details [Partly] The checker compares the contract with the customer's request. (VW_FT_CONTRACT) Before the refactor: Can be read by reference. No list of waiting transfers.
- 4.3 Confirm the overrides [Missing] The checker sees each override and accepts it or not. Before the refactor: There are no overrides.
- 4.4 More approval levels [Missing] High amounts need several users. The last one gives the final approval. Before the refactor: Always one checker.
- 4.5 Final authorization [Have it] The contract is approved and can be processed. Event AUTH. (GWPKS_FTSERVICE.PR_AUTHORIZE) Before the refactor: The checker must not be the maker (FT-025).If something is wrong
- 4.6 Reject with a reason [Partly] The contract goes to Failed Verification for repair. Event CANC. (GWPKS_FTSERVICE.PR_REJECT) Before the refactor: The reject is final. The held amount is released.
- 4.7 Keep an audit record [Have it] Who rejected it, when and why. (FTTB_CONTRACT_MCK) Before the refactor: User, time and remarks are stored.
- 4.8 Then amend and try again [Missing] A user with amend rights corrects it. Each change makes a new version. Before the refactor: Must be entered again as a new transfer.
- 4.9 Or delete it [Partly] Allowed before authorization. The status becomes Cancelled. (Action DELETE) Before the refactor: Only happens as part of a reject.↓

## 5. Process and account
- 5.1 Is there enough money? [Partly] If the debit is more than the available balance, the contract waits as Funding Exception for approval. (FN_SPENDABLE) Before the refactor: Checked again, but refused (FT-022). No exception queue.
- 5.2 Start the transfer [Have it] The initiation event of the contract. Event INIT. (FTTB_CONTRACT_EVENT) Before the refactor: Logged only. The entries are posted by LIQD.
- 5.3 Post the entries [Partly] Dr REMITTER, tag AMT_EQUIV / Cr BENEFICIARY, tag TFR_AMT Event LIQD. (ACPKS_FTDTRONL.PR_POST_EVENT) Before the refactor: Same debit and credit, with one fixed tag, TRANSFER.
- 5.4 Update the balances [Have it] Account balance, value-dated balance and balance history. (STTM_CUST_ACCOUNT, ACTB_VD_BAL, ACTB_ACCBAL_HISTORY) Before the refactor: All three are updated at once.
- 5.5 Write the log and the GL [Have it] Every entry is logged, and the ledger must balance. (ACTB_DAILY_LOG, GLTB_JOURNAL_*) Before the refactor: A journal with two equal lines.Finish
- 5.6 Send the advices [Partly] Debit advice to A, credit advice to B. (FTTB_ADVICE) Before the refactor: Stored as PENDING. Nothing sends them.
- 5.7 Close the contract [Have it] All accounting and messages are done. The contract is Liquidated. (FTTB_CONTRACT_MASTER) Before the refactor: Status PROCESSED.Other cases
- 5.8 Two branches [Missing] Extra entries between the branches keep each branch in balance. (ACTM_IB_SETUP) Before the refactor: Refused (FT-021).
- 5.9 Future value: wait [Missing] The authorized contract waits as Pending Release until its value date. Before the refactor: Refused (FT-023).
- 5.10 Future value: Autobook [Missing] A batch finds the contracts that are due, takes the rate, posts the entries and creates the advices. Before the refactor: No batch.↓

## 6. After posting
- 6.1 View events and entries [Partly] Every event with its date, its accounting entries and its overrides. (FTTB_CONTRACT_EVENT) Before the refactor: Stored, but the API returns only the transfer itself.
- 6.2 Queues and dashboard [Missing] How many transfers are in each status, by queue. (FTDDSHBD) Before the refactor: No list or search.
- 6.3 Reverse the transfer [Partly] Only after authorization. Event REVR. (FTPKS_FTDTRONL_MAIN, action REVERSE) Before the refactor: Exists in the package, not in the API. It has no maker and checker check.
- 6.4 Cancel the accounting [Have it] The entries of the contract are taken back. No advice is generated. (ACPKS_FTDTRONL) Before the refactor: Posts opposite entries, and also stores two reversal advices.

## 7. End of day and next day
- 7.1 EOTI [Missing] End of transaction input. Blocked if a transaction is unauthorized, or if total debit and credit differ. (AETB_EOC_*) Before the refactor: Transfers can be entered at any time. The end-of-day tables are empty.
- 7.2 EOFI [Missing] End of financial input. No more accounting entries for this day. Before the refactor: No such stop.
- 7.3 EOD [Missing] End of day. All activities of the day are complete. Before the refactor: No end-of-day process.
- 7.4 Change the date [Missing] The system date moves to the next day and is authorized. (STTM_DATES) Before the refactor: The table still shows 13 Oct 2026.Open the next day
- 7.5 BOD [Missing] Beginning of day. Automatic work runs before users can enter anything. Autobook can run here or at EOD. Before the refactor: No batch.
- 7.6 EOPD [Partly] Work that can wait: GL statements, archive and purge. (ACPKS_FTDTRONL.PR_EOD_ARCHIVE) Before the refactor: The archive procedure exists, but nothing calls it.
- 7.7 Transaction input [Missing] The branch is open again for new transfers. Before the refactor: There is no branch stage.
