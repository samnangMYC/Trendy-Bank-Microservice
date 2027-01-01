// Draws the pictures of ../README.md. Run: node build.js   (needs Google Chrome; set CHROME for another path)
const fs = require('fs'), os = require('os'), path = require('path'), { execFileSync } = require('child_process');
const CHROME = process.env.CHROME || 'C:/Program Files/Google/Chrome/Application/chrome.exe';
const OUT = path.join(__dirname, '..');

const CSS = `
*{box-sizing:border-box;margin:0;padding:0}
body{font-family:'Segoe UI',Arial,sans-serif;color:#1b2733;background:#fff;font-size:18px;line-height:1.32}
.page{padding:44px 48px}
h1{font-size:38px;line-height:1.15;color:#12202d}
.sub{font-size:20px;color:#4a5a69;margin:8px 0 22px}
code{font-family:Consolas,monospace;font-size:.86em;font-weight:600;color:#1f5d78}
.pill{display:inline-block;font-size:15px;font-weight:700;padding:2px 10px;border-radius:20px;color:#fff;background:#8a5a00;white-space:nowrap}
.pill.g{background:#1e6b42}.pill.r{background:#a32d2d}.pill.b{background:#1f5d78}.pill.n{background:#5a6875}
.box{width:100%;height:100%;border:2px solid #9fb1c1;border-left:9px solid #1f5d78;border-radius:8px;background:#fff;padding:8px 14px;display:flex;flex-direction:column;justify-content:center;gap:3px}
.box b{font-size:19px}.box.maker{border-left-color:#6a3fa0}.box.checker{border-left-color:#8a5a00}.box.batch{border-left-color:#4a5a69}
.box.ok{border-color:#1e6b42;background:#eef7f1}.box.bad{border-color:#a32d2d;background:#fdf2f2}.box.wait{border-color:#b98a2c;background:#fdf8ec}
.box.end{border-left-width:2px;text-align:center;align-items:center}
.dia{width:100%;height:100%;display:flex;align-items:center;justify-content:center;text-align:center;font-weight:600;font-size:18px;padding:0 17%;line-height:1.2}
.note{margin-top:26px;border:2px dashed #9fb1c1;border-radius:8px;padding:14px 20px;font-size:18px}
.note b{color:#12202d}
.stage{display:grid;grid-template-columns:230px 1fr 60px 520px;align-items:stretch}
.stage .nm{background:#1f4e63;color:#fff;font-weight:700;font-size:19px;padding:14px 16px;border-radius:8px 0 0 8px;display:flex;align-items:center}
.stage .st{border:2px solid #9fb1c1;border-left:none;border-radius:0 8px 8px 0;padding:10px 18px}
.stage .st b{font-size:20px}.stage .st code{display:inline-block;margin-top:3px}
.stage .ar{display:flex;align-items:center;justify-content:center;color:#a32d2d;font-size:30px}
.stage .er b{white-space:nowrap}.stage .er{align-content:center;background:#fdf2f2;border:2px solid #dcaaaa;border-radius:8px;padding:10px 16px;font-size:17px}
.stage .er.w{background:#fdf8ec;border-color:#dcc28a}.stage .er.g{background:#eef7f1;border-color:#9ccbb0}
.dn{font-size:22px;line-height:24px;color:#4a5a69;margin-left:520px}
.hd{display:grid;grid-template-columns:230px 1fr 60px 520px;font-weight:700;color:#4a5a69;margin-bottom:8px}
.fin{border-radius:8px;color:#fff;padding:16px 22px;font-size:20px;background:#8a5a00}
.off{font-size:14px;font-weight:700;color:#5a6875;border:1.5px dashed #8fa0ae;border-radius:5px;padding:0 7px;white-space:nowrap}
h2{font-size:25px;margin:30px 0 12px;color:#12202d}
table{border-collapse:collapse;width:100%;font-size:18px}
th{background:#1f4e63;color:#fff;text-align:left;padding:9px 14px}td{padding:9px 14px;border-bottom:1px solid #cfd9e1;vertical-align:top}
.num{text-align:right}
.two{display:grid;grid-template-columns:1fr 1fr;gap:28px}
.eod{display:grid;grid-template-columns:repeat(7,1fr);gap:26px;position:relative}
.eod>div{border:2px solid #9fb1c1;border-radius:8px;overflow:hidden;position:relative}
.eod .wrap{overflow:visible;border:none;position:relative}
.eod h3{background:#1f4e63;color:#fff;font-size:20px;padding:9px 12px}.eod p{padding:10px 12px;font-size:17px}
svg text{font-family:'Segoe UI',Arial,sans-serif}`;

// --- small SVG helpers: boxes and questions have HTML inside, arrows go through given points ---
const fo = (x, y, w, h, html) => `<foreignObject x="${x}" y="${y}" width="${w}" height="${h}"><div xmlns="http://www.w3.org/1999/xhtml" class="fit" style="width:${w}px;height:${h}px">${html}</div></foreignObject>`;
const box = (x, y, w, h, cls, html) => fo(x, y, w, h, `<div class="box ${cls}"><div>${html}</div></div>`);
const dia = (x, y, w, h, text) => `<polygon points="${x + w / 2},${y} ${x + w},${y + h / 2} ${x + w / 2},${y + h} ${x},${y + h / 2}" fill="#eaf2f6" stroke="#1f5d78" stroke-width="2.5"/>` + fo(x, y, w, h, `<div class="dia"><div>${text}</div></div>`);
const arrow = (pts, o = {}) => `<polyline points="${pts.map(p => p.join(',')).join(' ')}" fill="none" stroke="${o.c || '#33475a'}" stroke-width="2.6" stroke-linejoin="round" ${o.dash ? 'stroke-dasharray="8 6"' : ''} ${o.plain ? '' : `marker-end="url(#${o.c === '#a32d2d' ? 'ar' : o.c === '#1e6b42' ? 'ag' : 'a'})"`}/>`;
const label = (x, y, t, o = {}) => `<text x="${x}" y="${y}" font-size="${o.s || 17}" font-weight="600" text-anchor="${o.a || 'start'}" fill="${o.c || '#33475a'}" stroke="#fff" stroke-width="6" paint-order="stroke">${t}</text>`;
const mk = (id, c) => `<marker id="${id}" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7.5" markerHeight="7.5" orient="auto"><path d="M0,0 L10,5 L0,10 z" fill="${c}"/></marker>`;
const svg = (w, h, body) => `<svg width="${w}" height="${h}" viewBox="0 0 ${w} ${h}"><defs>${mk('a', '#33475a')}${mk('ar', '#a32d2d')}${mk('ag', '#1e6b42')}</defs>${body}</svg>`;
const R = '#a32d2d', G = '#1e6b42';
const page = (title, sub, body) => `<h1>${title}</h1><div class="sub">${sub}</div>${body}`;

// --- 1. The whole flow ---
function overview() {
  const H = 2530, lanes = [[0, 470, 'Maker or customer', '#6a3fa0'], [490, 560, 'Transfer service and Oracle', '#1f5d78'], [1070, 480, 'Checker (another user)', '#8a5a00'], [1570, 400, 'End of day (batch)', '#4a5a69']];
  let s = lanes.map(([x, w, t, c]) => `<rect x="${x}" y="0" width="${w}" height="${H}" rx="10" fill="#f5f8fa"/><path d="M${x},52 V10 a10,10 0 0 1 10,-10 H${x + w - 10} a10,10 0 0 1 10,10 V52 z" fill="${c}"/><text x="${x + w / 2}" y="34" text-anchor="middle" font-size="22" font-weight="700" fill="#fff">${t}</text>`).join('');
  // maker
  s += box(50, 80, 385, 88, 'maker', '<b>Branch: staff enters a transfer</b><br>TRF-001');
  s += box(50, 190, 385, 88, 'maker', '<b>Mobile or internet: customer sends a transfer</b><br>TRF-005');
  s += box(540, 80, 460, 198, '', '<b>1. Write the request to the log, check the sender</b><br>Branch: the user is active.<br>Channel: it is open, and the debit account is the customer’s.<br><code>GWPKS_FTSERVICE</code>');
  s += arrow([[435, 124], [540, 124]]) + arrow([[435, 234], [540, 234]]);
  s += dia(560, 318, 420, 146, '2. Source reference already used?');
  s += arrow([[770, 278], [770, 318]]);
  s += box(50, 346, 385, 90, 'ok', '<b>The first transfer is returned</b><br>Nothing is posted twice');
  s += arrow([[560, 391], [435, 391]], { c: G }) + label(552, 372, 'same transfer', { a: 'end', c: G });
  s += arrow([[770, 464], [770, 510]]) + label(782, 492, 'new');
  s += box(50, 486, 385, 92, 'wait', '<b>Not complete yet? Save on hold</b><br>No money is held <span class="pill n">HOLD</span>');
  s += arrow([[50, 124], [26, 124], [26, 532], [50, 532]], { dash: 1 });
  s += box(540, 510, 460, 216, '', '<b>3. Fill in the rest and check everything</b><br>Product, business date, rate, both accounts, currency, fees, limits, user rights, similar transfers, balance.<br>Details: picture 2.<br><code>FTPKS_FTDTRONL_MAIN, _KERNEL, _SERVICES</code>');
  s += arrow([[435, 540], [540, 540]]) + label(487, 530, 'complete', { a: 'middle' });
  s += box(50, 622, 385, 112, 'bad', '<b>Refused, nothing is saved</b><br>The maker gets a code and a text, corrects it or confirms the warnings, and sends it again');
  s += arrow([[540, 680], [435, 680]], { c: R }) + label(487, 668, 'not OK', { a: 'middle', c: R });
  s += arrow([[770, 726], [770, 778]]) + label(782, 758, 'OK');
  s += box(540, 778, 460, 110, 'wait', '<b>4. Save it and hold amount + fee on account A</b><br>Balances do not change yet. Event <code>SAVE</code><br><span class="pill">CAPTURED</span>');
  s += arrow([[770, 888], [770, 934]]);
  s += dia(540, 934, 460, 160, '5. From a channel, and within its automatic limit?');
  // checker
  s += box(1115, 957, 390, 114, 'checker', '<b>6. Another user checks the transfer</b><br>Warnings are confirmed. Important fields are typed again, if set up');
  s += arrow([[1000, 1014], [1115, 1014]]) + label(1012, 1004, 'no');
  s += dia(1130, 1122, 360, 130, 'Is it right?') + arrow([[1310, 1071], [1310, 1122]]);
  s += box(1115, 560, 390, 130, 'bad', '<b>Reject with a reason</b><br>The held money is free again.<br><span class="pill r">REJECTED</span> final for a channel');
  s += arrow([[1490, 1187], [1530, 1187], [1530, 625], [1505, 625]], { c: R }) + label(1496, 1176, 'no', { c: R });
  s += arrow([[1115, 625], [1000, 625]], { c: R }) + label(1058, 592, 'maker', { a: 'middle', c: R }) + label(1058, 612, 'corrects it', { a: 'middle', c: R });
  s += box(1115, 400, 390, 96, 'maker', '<b>Or the maker deletes it</b><br>Also possible from HOLD and CAPTURED<br><span class="pill n">CANCELLED</span>');
  s += arrow([[1310, 560], [1310, 496]], { c: R });
  s += dia(1110, 1304, 400, 140, 'Is one more approval needed?') + arrow([[1310, 1252], [1310, 1304]]) + label(1322, 1284, 'yes');
  s += arrow([[1110, 1374], [1088, 1374], [1088, 1046], [1115, 1046]]) + label(1078, 1330, 'yes:', { a: 'end' }) + label(1078, 1351, 'next user', { a: 'end' });
  // value date
  s += arrow([[770, 1094], [770, 1530]]) + label(782, 1124, 'yes: no checker');
  s += arrow([[1310, 1444], [1310, 1492], [770, 1492]], { plain: 1 }) + label(1298, 1472, 'no: approved. Event AUTH', { a: 'end' });
  s += dia(550, 1530, 440, 140, '7. Is the value date later than today?');
  s += box(1610, 1552, 325, 96, 'wait', '<b>Wait for the value date</b><br><span class="pill">PENDING_RELEASE</span>');
  s += arrow([[990, 1600], [1610, 1600]]) + label(1002, 1590, 'yes');
  s += box(1610, 1702, 325, 96, 'batch', '<b>On that day, Autobook continues it</b>') + arrow([[1772, 1648], [1772, 1702]]);
  s += arrow([[770, 1670], [770, 1712]]) + label(782, 1698, 'no');
  s += box(540, 1712, 460, 122, '', '<b>8. Check again and lock both accounts</b><br>Branches are open for postings, both accounts are still usable, the value date has not passed');
  s += arrow([[1610, 1745], [1000, 1745]]);
  s += dia(570, 1874, 400, 130, 'Is the money there?') + arrow([[770, 1834], [770, 1874]]);
  s += box(1115, 1872, 390, 134, 'wait', '<b>Wait for money in account A</b><br>Then authorize it again, or reject it<br><span class="pill">FUNDING_EXCEPTION</span>');
  s += arrow([[970, 1939], [1115, 1939]]) + label(982, 1929, 'no');
  s += arrow([[1310, 1872], [1310, 1805], [1000, 1805]]) + label(1298, 1795, 'authorize again', { a: 'end' });
  s += arrow([[770, 2004], [770, 2046]]) + label(782, 2032, 'yes');
  s += box(540, 2046, 460, 146, 'ok', '<b>9. Post everything together</b><br>Debit A, credit B, fee and tax, ledger with debit = credit. Held money is used. Events <code>INIT</code>, <code>LIQD</code><br><span class="pill g">PROCESSED</span>');
  s += box(1610, 2071, 325, 96, 'batch', '<b>Write the debit and credit advice</b><br>Nothing sends them yet');
  s += arrow([[1000, 2119], [1610, 2119]]) + label(1012, 2109, 'end of the day');
  // reversal
  s += box(50, 2250, 385, 92, 'maker', '<b>Was it a mistake?</b><br>Ask for a reversal, with a reason');
  s += arrow([[540, 2119], [242, 2119], [242, 2250]], { dash: 1 }) + label(528, 2109, 'only if needed', { a: 'end' });
  s += box(1115, 2250, 390, 92, 'checker', '<b>Another user approves it</b><br>If rejected, it stays PROCESSED');
  s += box(540, 2396, 460, 100, 'ok', '<b>Post the opposite entries</b><br>On the date of today. Event <code>REVR</code><br><span class="pill b">REVERSED</span>');
  s += arrow([[435, 2296], [1115, 2296]]) + arrow([[1310, 2342], [1310, 2446], [1000, 2446]]);
  return page('New internal transfer: the whole process', 'From the request to the posting, in a branch or from a channel. TRF numbers are the API operations.', svg(1970, H, s));
}

// --- rows of pictures 2 and 3 ---
const off = '<span class="off">off now</span>';
const row = ([n, t, d, c, e, k]) => `<div class="stage"><div class="nm">${n}</div><div class="st"><b>${t}</b><br>${d}<br><code>${c}</code></div><div class="ar" style="${k ? 'color:#4a5a69' : ''}">→</div><div class="er ${k || ''}">${e}</div></div>`;
const rows = a => `<div class="hd"><div>Stage</div><div>What happens</div><div></div><div>Error, or another result</div></div>` + a.map(row).join('<div class="dn">↓</div>');

function entry() {
  return page('Enter a transfer, step by step', 'The order of the checks in Oracle. The first check that fails stops the transfer, and nothing of it is saved.', rows([
    ['1. Receive', 'Write the request to the log', 'It stays there also when the transfer is refused.', 'GWPKS_MSG_LOG → GWTB_MSG_IN_LOG', 'The log gets the error code or the contract number at the end', 'g'],
    ['2. Sender', 'Who sends it?', 'Branch: the maker is an active user. Channel: it is open, and the customer owns account A.', 'GWPKS_FTSERVICE, SMPKS_USER', '<b>FT-026</b> user not active<br><b>FT-034</b> channel closed · <b>FT-ACC-006</b> not the customer’s account'],
    ['3. Repeat?', 'Was this source reference used before?', 'The reference is required, with at most 16 characters.', 'FTPKS_FTDTRONL_KERNEL.FN_FIND_SOURCE_REF', 'Same transfer: the first one is returned<br><b>FT-017</b> used for another transfer · <b>FT-001</b> missing or too long', 'w'],
    ['4. Number', 'Give the contract number', 'FT + business date + 8 digits, for example FT27010100000001.', 'FTPKS_FTDTRONL_UTILS.FN_NEW_CONTRACT_REF', 'Cannot fail on user input', 'g'],
    ['5. Fields', 'Are the main fields there?', 'Both accounts and the amount. Amount above 0. Two different accounts.', 'SERVICES.FN_CHECK_MANDATORY', '<b>FT-001</b> missing · <b>FT-002</b> amount · <b>FT-003</b> same account'],
    ['6. Fill in', 'Product, customer, dates and rate', 'KHR uses IFTK, USD uses IFTU. The date is the business date of the branch.', 'SERVICES.FN_PRODUCT_DEFAULT, FN_ENRICH', '<b>FT-029</b> currency not available · <b>FT-020</b> debit account not found'],
    ['7. Day', 'Is the branch open? May the maker work there?', `Value date is today. Past or future dates and holidays: set per product ${off}`, 'KERNEL.FN_PRE_DEFAULT_AND_VALIDATE', '<b>FT-040</b> branch closed · <b>FT-035</b> branch, <b>FT-036</b> product not allowed for the user · <b>FT-023</b> value date · <b>FT-041</b> holiday'],
    ['8. Accounts', 'Lock both accounts and check them', 'Open, not blocked, frozen or dormant, debit and credit allowed. One currency. Ledger accounts exist, also between two branches.', 'SERVICES.FN_DEFAULT_AND_VALIDATE', '<b>FT-033</b> busy for 10 seconds · <b>FT-ACC-001…007</b>, <b>FT-CIF-001</b> account or customer · <b>FT-005…008</b> rate, currency, ledger · <b>FT-021</b> branches'],
    ['9. Product, fee', 'Is the product open? Calculate fee and tax', `Fixed or percent, with minimum and maximum ${off}. The entries of the product must post the whole transfer.`, 'FTPKS_FTDTRONL_CHARGE, ACPKS_FTDTRONL', '<b>FT-009…011</b>, <b>FT-013</b> product · <b>FT-012</b> fee setup · <b>FT-047</b> entry setup'],
    ['10. Limits', 'Minimum, maximum, total of the day', `Product limits, then channel limits, then what this user may enter. Then similar transfers ${off}`, 'KERNEL.FN_POST_DEFAULT_AND_VALIDATE', '<b>FT-032</b> no limit set · <b>FT-014</b> low · <b>FT-015</b> high · <b>FT-016</b> day total · <b>FT-034</b> channel · <b>FT-037</b> user · <b>FT-038</b> similar'],
    ['11. Money', 'Can account A pay amount + fee?', 'Without blocked, uncollected and already held money, and without the minimum balance.', 'FTPKS_FTDTRONL_UTILS.FN_SPENDABLE', '<b>FT-022</b> not enough money'],
    ['12. Warnings', 'Did the maker confirm the warnings?', 'The bank sets for some messages: error, warning or ignore. A channel does not ask; then the checker decides.', 'FTPKS_FTDTRONL_OVERRIDE', '<b>FT-039</b> confirm the warnings and send again', 'w'],
    ['13. Save', 'Save the contract and hold the money', 'Contract, both parties, fee, warnings, waiting approval, event SAVE.', 'SERVICES.FN_UPLOAD_DB → FTTB_CONTRACT_MASTER, CSTB_CONTRACT …', 'Two equal requests at the same moment: only one is saved', 'g'],
  ]) + `<div class="dn">↓</div><div class="two"><div class="fin"><b>CAPTURED</b><br>Waits for a checker. Amount + fee are held, balances are not changed.</div><div class="fin" style="background:#1e6b42"><b>Channel within its automatic limit, no warnings</b> <span class="off" style="color:#fff;border-color:#fff">off now</span><br>The system approves it at once. Go on with picture 3.</div></div>
  <div class="note"><b>Own rules of the bank:</b> <code>FTPKS_FTDTRONL_CUSTOM</code> is called before and after the stages of fields, checks, saving and posting. It is empty now. &nbsp; <b>Save on hold</b> does only steps 1–7 (not the value date) and 13, and holds no money. &nbsp; ${off} = built, but switched off in the setup.</div>`);
}

function approve() {
  const t = (cap, r) => `<div><h2>${cap}</h2><table><tr><th>Dr / Cr</th><th>Account</th><th>Amount tag</th></tr>${r.map(x => `<tr>${x.map(y => `<td>${y}</td>`).join('')}</tr>`).join('')}</table></div>`;
  return page('Approve and post, step by step', 'What happens when the checker authorizes (TRF-003). If a step fails, everything of this call is undone.', rows([
    ['1. Contract', 'Lock the contract and read it', 'The user must be active. The status must be CAPTURED or FUNDING_EXCEPTION.', 'GWPKS_FTSERVICE, SERVICES.FN_RESOLVE_REF_NUMBERS', '<b>FT-026</b> user not active · <b>FT-019</b> not found · <b>FT-033</b> busy · <b>FT-024</b> not waiting for approval'],
    ['2. Checker', 'May this user approve it?', 'Not the maker. Allowed in the branch, for the product and for this amount.', 'SERVICES.FN_AUTHORIZE, FTPKS_FTDTRONL_APPROVAL', '<b>FT-025</b> is the maker · <b>FT-035</b> branch · <b>FT-036</b> product · <b>FT-037</b> amount'],
    ['3. Read well', 'Type fields again, confirm the warnings', `Amount, value date or accounts, as set for the product ${off}`, 'APPROVAL.FN_CHECK_REKEY, OVERRIDE.FN_ACCEPT', '<b>FT-042</b> a typed value is different · <b>FT-039</b> confirm the warnings', ''],
    ['4. Level', 'Save this approval. Is it the last one?', `High amounts can need several users ${off}`, 'APPROVAL.FN_APPROVE → FTTB_CONTRACT_MCK', 'Not the last: stays <span class="pill">CAPTURED</span> for the next user<br><b>FT-046</b> this user approved it already', 'w'],
    ['5. Date', 'Is the value date today?', 'Event AUTH is written.', 'SERVICES.FN_AUTHORIZE', 'Later: <span class="pill">PENDING_RELEASE</span> Autobook goes on with step 6 on that day', 'w'],
    ['6. Day', 'Can both branches post today?', 'The value date has not passed while it waited for the checker.', 'KERNEL.FN_PRE_PROCESS', '<b>FT-040</b> closed for postings · <b>FT-028</b> value date has passed: reject it, so that the maker can correct it'],
    ['7. Accounts', 'Lock both accounts and check them again', 'Always in the same order, so two transfers cannot block each other.', 'UTILS.PR_LOCK_ACCOUNTS, SERVICES.FN_RECHECK_ACCOUNTS', '<b>FT-033</b> busy · <b>FT-ACC-001…007</b>, <b>FT-CIF-001</b> account or customer · <b>FT-006</b> currency'],
    ['8. Money', 'Free the held money. Is it enough for amount + fee?', 'The balance can have changed since the transfer was entered.', 'UTILS.FN_SPENDABLE', 'No: <span class="pill">FUNDING_EXCEPTION</span> money is held again, event FUND<br><b>FT-022</b> still not enough at the next try', 'w'],
    ['9. Status', 'Set PROCESSED and prepare the advices', 'Events INIT and LIQD. One advice for A and one for B, status PENDING.', 'FTTB_CONTRACT_EVENT, FTTB_ADVICE', 'Undone together with step 10 if the posting fails', 'g'],
    ['10. Accounts', 'Write the entries and change both balances', 'Current and available balance, balance per value date, balance history.', 'ACPKS_FTDTRONL → ACTB_DAILY_LOG, STTM_CUST_ACCOUNT, ACTB_VD_BAL', '<b>FT-999</b> the entry setup was changed and is not complete any more'],
    ['11. Ledger', 'Write the journal and change the ledger balances', 'Debit must equal credit in every branch.', 'GLPKS_FTDTRONL → GLTB_JOURNAL_HEADER, _DETAIL, GLTB_ACCOUNT_BALANCE', '<b>FT-999</b> debit and credit differ, or a ledger account cannot be used · <b>FT-033</b> busy'],
  ]) + `<div class="dn">↓</div><div class="fin" style="background:#1e6b42"><b>PROCESSED</b> &nbsp; Account A paid, account B has the money, and the ledger balances.</div>
  <div class="two">${t('Entries in one branch', [['Dr', 'Account A (REMITTER)', 'AMT_EQUIV'], ['Cr', 'Account B (BENEFICIARY)', 'TFR_AMT'], ['Dr / Cr', `A / fee income ${off}`, 'CHARGE'], ['Dr / Cr', `A / tax payable ${off}`, 'TAX']])}${t('Entries between two branches', [['Dr', 'Branch of A: account A', 'AMT_EQUIV'], ['Cr', 'Branch of A: due to the other branch', 'AMT_EQUIV'], ['Dr', 'Branch of B: due from the other branch', 'TFR_AMT'], ['Cr', 'Branch of B: account B', 'TFR_AMT']])}</div>`);
}

// --- 4. Status map ---
function status() {
  const n = (x, y, w, h, name, cls, txt) => fo(x, y, w, h, `<div class="box end ${cls}"><div><b style="font-size:21px">${name}</b><br>${txt}</div></div>`);
  let s = '';
  s += `<circle cx="70" cy="520" r="17" fill="#12202d"/>` + label(70, 562, 'New', { a: 'middle', s: 19 });
  s += n(110, 190, 250, 90, 'HOLD', 'wait', 'Not complete');
  s += n(330, 465, 290, 110, 'CAPTURED', 'wait', 'Waits for a checker,<br>money is held');
  s += n(720, 130, 300, 100, 'PENDING_RELEASE', 'wait', 'Approved, waits for its date, money is held');
  s += n(1080, 300, 310, 100, 'FUNDING_EXCEPTION', 'wait', 'Approved, but not enough money');
  s += n(1330, 465, 290, 110, 'PROCESSED', 'ok', 'Posted to accounts<br>and ledger');
  s += n(1860, 465, 250, 110, 'REVERSED', 'ok', 'Opposite entries<br>posted. Final');
  s += n(330, 730, 290, 110, 'REJECTED', 'bad', 'Back to the maker.<br>Final for a channel');
  s += n(1080, 735, 290, 100, 'CANCELLED', 'bad', 'Kept in the history. Final');
  s += arrow([[87, 520], [330, 520]]) + label(208, 510, 'enter', { a: 'middle' });
  s += arrow([[70, 503], [70, 235], [110, 235]]) + label(82, 420, 'save unfinished');
  s += arrow([[360, 235], [400, 235], [400, 465]]) + label(390, 380, 'maker completes', { a: 'end' });
  s += arrow([[500, 465], [500, 180], [720, 180]]) + label(512, 168, 'approve, later date');
  s += arrow([[570, 465], [570, 350], [1080, 350]]) + label(582, 340, 'approve, not enough money');
  s += arrow([[1020, 180], [1550, 180], [1550, 465]], { c: G }) + label(1060, 168, 'value date has come (Autobook)', { c: G });
  s += arrow([[1020, 205], [1230, 205], [1230, 300]]) + label(1242, 262, 'not enough money');
  s += arrow([[1390, 350], [1460, 350], [1460, 465]], { c: G }) + label(1448, 432, 'authorize again, money is there', { a: 'end', c: G });
  s += arrow([[620, 520], [1330, 520]], { c: G }) + label(900, 510, 'approve: date is today, money is there', { a: 'middle', c: G });
  s += arrow([[1620, 520], [1860, 520]]) + label(1740, 500, 'reversal approved', { a: 'middle' }) + label(1740, 546, 'by another user', { a: 'middle' });
  s += arrow([[420, 575], [420, 730]], { c: R }) + label(408, 660, 'checker rejects', { a: 'end', c: R });
  s += arrow([[530, 730], [530, 575]]) + label(542, 690, 'maker corrects');
  s += arrow([[620, 785], [1080, 785]], { c: R }) + label(850, 775, 'maker deletes', { a: 'middle', c: R });
  s += arrow([[590, 575], [590, 630], [1180, 630], [1180, 735]], { c: R }) + label(880, 620, 'maker deletes', { a: 'middle', c: R });
  s += n(790, 20, 160, 48, '<span style="font-size:17px">CANCELLED</span>', 'bad', '').replace('<br></div>', '</div>') + arrow([[870, 130], [870, 68]], { c: R }) + label(882, 106, 'checker rejects', { c: R });
  s += n(155, 75, 160, 48, '<span style="font-size:17px">CANCELLED</span>', 'bad', '').replace('<br></div>', '</div>') + arrow([[235, 190], [235, 123]], { c: R }) + label(247, 164, 'maker deletes', { c: R });
  s += n(1690, 326, 160, 48, '<span style="font-size:17px">CANCELLED</span>', 'bad', '').replace('<br></div>', '</div>');
  s += arrow([[1390, 328], [1538, 328]], { c: R, plain: 1 }) + `<path d="M1538,328 a12,12 0 0 1 24,0" fill="none" stroke="${R}" stroke-width="2.6"/>` + arrow([[1562, 328], [1622, 328], [1622, 350], [1690, 350]], { c: R }) + label(1690, 312, 'checker rejects', { c: R });
  const ex = [['Start', '–', '200,000', '0', '10,000', '–'], ['Entered', 'CAPTURED', '200,000', '<b>50,000</b>', '10,000', 'No entries'], ['Approved and posted', 'PROCESSED', '<b>150,000</b>', '0', '<b>60,000</b>', 'Dr 50,000 = Cr 50,000'], ['Only if reversed', 'REVERSED', '<b>200,000</b>', '0', '<b>10,000</b>', 'The opposite entries, on the date of the reversal']];
  return page('Status of a transfer', 'Every status, and who moves the transfer to the next one.', svg(2130, 860, s) + `<h2>Example: A sends 50,000 KHR to B, without a fee</h2><table><tr><th>Step</th><th>Status</th><th class="num">A balance</th><th class="num">A held</th><th class="num">B balance</th><th>Ledger</th></tr>${ex.map(r => `<tr>${r.map((c, i) => `<td class="${i > 1 && i < 5 ? 'num' : ''}">${c}</td>`).join('')}</tr>`).join('')}</table>`);
}

// --- 5. Other actions ---
function actions() {
  const P = (t, k = '') => `<span class="pill ${k}">${t}</span>`;
  const a = [
    ['Correct or complete', 'TRF-006', 'The maker', 'HOLD, CAPTURED, REJECTED', 'The old version is kept, its held money is free. All checks of picture 2 from step 5 run again, then the new amount is held. Event AMND.', P('CAPTURED'), 'FT-043 too late to change<br>FT-044 not the maker<br>and the codes of picture 2'],
    ['Delete', 'TRF-007', 'The maker', 'HOLD, CAPTURED, REJECTED', 'Held money is free. The contract stays in the history. Event CANC.', P('CANCELLED', 'n'), 'FT-043 too late to delete<br>FT-044 not the maker'],
    ['Reject, before approval', 'TRF-004', 'Another user, with a reason', 'CAPTURED', 'Held money is free. The maker can correct or delete it. For a channel it is final. Event REJT.', P('REJECTED', 'r'), 'FT-027 no reason<br>FT-025 is the maker<br>FT-035, 036 branch, product'],
    ['Reject, after approval', 'TRF-004', 'Another user, with a reason', 'PENDING_RELEASE, FUNDING_EXCEPTION', 'Held money is free. Event CANC.', P('CANCELLED', 'n'), 'The same as above<br>FT-024 already posted or finished'],
    ['Ask for a reversal', 'TRF-008', 'A user, with a reason', 'PROCESSED', 'Only the request is saved. The user can choose to keep the fee. No balance changes.', P('PROCESSED', 'g') + '<br>request waits', 'FT-030 not posted<br>FT-045 asked already<br>FT-035…037 rights of the user'],
    ['Approve the reversal', 'TRF-009', 'Another user than the one who asked', 'PROCESSED, request waits', 'Account B must have the money. Every entry is posted again with debit and credit exchanged, on the date of today. Advices that are not written yet are cancelled. Event REVR.', P('REVERSED', 'b'), 'FT-025 is the one who asked<br>FT-031 account B has not enough money<br>FT-040 branch closed<br>FT-045 no request waits'],
    ['Reject the reversal', 'TRF-010', 'Another user than the one who asked, with a reason', 'PROCESSED, request waits', 'The transfer stays posted. The reversal can be asked again.', P('PROCESSED', 'g'), 'FT-027 no reason<br>FT-025, FT-045 as above']];
  return page('Correct, delete, reject or reverse', 'What can happen besides the normal approval. The reversal needs two users, like the transfer.',
    `<table><tr><th style="width:190px">Action</th><th style="width:200px">Who</th><th style="width:220px">Status before</th><th>What happens</th><th style="width:170px">Status after</th><th style="width:330px">Errors</th></tr>${a.map(x => `<tr><td><b>${x[0]}</b><br><code>${x[1]}</code></td><td>${x[2]}</td><td>${x[3]}</td><td>${x[4]}</td><td>${x[5]}</td><td style="color:#8a2525">${x[6]}</td></tr>`).join('')}</table>`);
}

// --- 6. End of day ---
function endOfDay() {
  const st = [
    ['1. EOTI', 'No new transfers from now on.<br><br>The day can close only if nothing waits and debit = credit.', 'EOD-003 day has not come · EOD-004 transfers or reversals wait for a checker · EOD-005 debit and credit differ'],
    ['2. EOFI', 'No more postings on this date.'],
    ['3. EOD', 'Write the texts of the debit and credit advices.<br><br>Set the turnover of the day to 0.'],
    ['4. DATE', 'The business date moves to the next working day. Weekends and holidays are skipped.'],
    ['5. BOD', '<b>Autobook</b> posts the transfers whose value date has come.<br><br>One that fails keeps waiting and does not stop the others.'],
    ['6. EOPD', 'Copy the entries of the closed day to the history.'],
    ['7. TI', 'The branch is open again for new transfers.']];
  return page('End of day for transfers', 'Started by hand with tools/db/end-of-day.sh USER. All branches finish one stage before the next stage starts. <code>AEPKS_BRANCH_EOD</code>',
    `<div class="eod">${st.map(([h, p, e], i) => `<div class="wrap"><div style="border:2px solid #9fb1c1;border-radius:8px;overflow:hidden;height:100%;background:#fff"><h3>${h}</h3><p>${p}</p>${e ? `<p style="color:#a32d2d;font-size:16px"><b>Refused:</b> ${e}</p>` : ''}</div>${i < 6 ? '<span style="position:absolute;right:-25px;top:6px;font-size:24px;color:#33475a">→</span>' : ''}</div>`).join('')}</div>
    <div class="two" style="margin-top:26px"><div class="note" style="margin:0"><b>What stays for the next day:</b> HOLD, PENDING_RELEASE and FUNDING_EXCEPTION. <b>CAPTURED may not stay:</b> authorize, reject or delete it first.</div><div class="note" style="margin:0"><b>If a stage fails:</b> the finished stages are kept. Correct the problem and run it again; it goes on at the stage that failed.</div></div>`);
}

const PICS = [['1-whole-process', overview, 2066], ['2-enter', entry, 1800], ['3-approve-and-post', approve, 1800], ['4-status', status, 2226], ['5-correct-reject-reverse', actions, 1800], ['6-end-of-day', endOfDay, 2000]];
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'ftflow-'));
// The script reports the height of the page, and every box whose text does not fit.
const probe = `<script>const bad=[...document.querySelectorAll('.fit')].filter(f=>{const c=f.firstElementChild.firstElementChild;return c.offsetHeight>f.offsetHeight-12||c.scrollWidth>f.offsetWidth-4}).map(f=>f.textContent.slice(0,40));document.body.dataset.r=JSON.stringify({h:Math.ceil(document.querySelector('.page').getBoundingClientRect().height),bad})</script>`;
const chrome = (...a) => execFileSync(CHROME, ['--headless=new', '--disable-gpu', '--hide-scrollbars', `--user-data-dir=${path.join(tmp, 'p')}`, ...a], { stdio: ['ignore', 'pipe', 'ignore'], maxBuffer: 1e8 }).toString();
for (const [name, fn, w] of PICS) {
  const f = path.join(tmp, name + '.html'), url = 'file:///' + f.replace(/\\/g, '/');
  fs.writeFileSync(f, `<!DOCTYPE html><meta charset="utf-8"><style>${CSS}</style><body><div class="page" style="width:${w}px">${fn()}</div>${probe}`);
  const r = JSON.parse(chrome(`--window-size=${w},1000`, '--dump-dom', url).match(/data-r="([^"]*)"/)[1].replace(/&quot;/g, '"').replace(/&amp;/g, '&'));
  chrome(`--window-size=${w},${r.h}`, '--force-device-scale-factor=1.5', `--screenshot=${path.join(OUT, name + '.png')}`, url);
  console.log(name, w + 'x' + r.h, r.bad.length ? 'TEXT DOES NOT FIT: ' + r.bad.join(' | ') : 'ok');
}
fs.rmSync(tmp, { recursive: true, force: true });
