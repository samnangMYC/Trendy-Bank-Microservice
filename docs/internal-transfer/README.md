# Internal transfer: process flow

How a new internal transfer runs in this project, from the request to the end of the day. Drawn from the Oracle packages in
`db/oracle/fund-transfer` and the API of `fund-transfer-service`, as they were on 1 January 2027.

A is the account that pays, B is the account that receives.

## 1. The whole process

![The whole process](1-whole-process.png)

## 2. Enter a transfer

![Enter a transfer](2-enter.png)

## 3. Approve and post

![Approve and post](3-approve-and-post.png)

## 4. Status of a transfer

![Status of a transfer](4-status.png)

## 5. Correct, delete, reject or reverse

![Correct, delete, reject or reverse](5-correct-reject-reverse.png)

## 6. End of day

![End of day](6-end-of-day.png)

## Built, but switched off

The pictures mark these with "off now". The settings are in [db/oracle/README.md](../../db/oracle/README.md).

- Past and future value dates. So PENDING_RELEASE cannot happen yet.
- Fee and tax.
- Warning about a similar transfer.
- Fields that the checker types again, and several approval levels.
- Automatic approval of small channel transfers. So every channel transfer waits for a checker.

## Known problems

- Text of more than about 85 Khmer letters is refused with FT-999, because the columns count bytes.
- The packages accept more decimals than the currency has. The API does not.
- Advices are written, but nothing sends them to the customer.

## Change a picture

Edit `source/build.js` and run `node source/build.js`. It needs Google Chrome.
