# Milk Collection Fat/SNF Payout System

An offline app for village milk collection centres: record each member farmer's milk,
fat and SNF at every shift, price it from your rate chart, and run the short payout
cycle with a member passbook — in place of the paper register and the rate-chart booklet.

Explainer site: **https://sreenivas-sadhu-prabhakara.github.io/milk-collection-fat-snf-payout-system/** ·
part of [Open MSME](https://sreenivas-sadhu-prabhakara.github.io/openmsme/) (catalog id MSME-054).

## What it does

- **Shift register.** Day + shift (morning/evening), member number, quantity, fat %, SNF %.
  The rate and the amount are shown before saving. One can per member per shift — a
  re-test replaces the first reading instead of paying twice. Shift totals with
  quantity-weighted average fat and SNF; the shift register copies out as CSV.
- **Rate chart, cow and buffalo.** Two-axis pricing — a price per kg of milk fat plus a
  price per kg of SNF — paid per litre (through a kg-per-litre factor) or per kg. The
  formula fills every 0.1 % cell from the lowest to the highest fat and SNF; any cell can
  be overridden by hand to match a printed chart exactly. A fat-only chart is an SNF price
  of zero.
- **Refused and capped milk.** Below the chart's lowest fat or SNF: recorded as refused,
  paid zero. Above the highest: paid at the top row/column.
- **Rates are frozen.** Each delivery stores the rate and amount it was priced at; editing
  the chart later never reprices milk already taken.
- **Payout cycle.** Ten-day (1–10, 11–20, 21–end), fortnightly (1–15, 16–end) or weekly
  (Mon–Sun). Per member: opening balance + milk − deductions − paid = closing; payable is
  the positive part. **Record payout** writes one payment per member, dated the cycle's
  last day; running it twice writes nothing the second time. Deductions larger than the
  milk earned carry forward as a negative opening balance — never a negative payment.
- **Member passbook.** Every can, deduction (cattle feed, advance, …) and payment with a
  running balance; copy a cycle or the whole passbook as text to send to the farmer.
- **CSV and backup.** Payout sheet and shift register as CSV; whole-book JSON backup and
  restore by copy/paste.
- **Offline and private.** No account, no server, no analytics, no network calls.

## Who it's for

Village milk collection centres — cooperative society or private agent — and their
member farmers, in India and the Philippines, who price milk on fat and SNF twice a day
and settle every week to ten days on paper today. Built for the counter at 6 a.m.: a cheap
Android phone or the centre's PC, big number fields, no sign-up.

## Worked example

Example cow chart (the app's placeholder; replace with yours): fat ₹340.00/kg, SNF
₹230.00/kg, per litre at 1.030 kg/L.

| Step | Value |
| --- | --- |
| 10.00 L at fat 3.5, SNF 8.5: 0.035 × 340 + 0.085 × 230 | ₹31.45 per kg |
| × 1.030 kg/L = 32.3935, rounded once, half up | ₹32.39 per L |
| 10.00 L × ₹32.39 | ₹323.90 |
| Evening 8.00 L at fat 4.0, SNF 8.6 → ₹34.38/L | ₹275.04 |
| Next morning fat 2.5 (below the 3.0 minimum) | refused, ₹0.00 |
| Opening balance ₹161.95, cattle feed −₹500.00 | |
| **Payable** (avg fat 3.72, SNF 8.54 over 18.00 L) | **₹260.89** |

These figures are asserted in `test/statements_test.dart`.

## The named rules it implements

| Rule / standard | Where it applies | What the app does |
| --- | --- | --- |
| Two-axis fat + SNF milk pricing (dairy-cooperative practice, not a statute) | Every rate | `rate = (fat% × fat price/kg + SNF% × SNF price/kg) [× kg per litre]`, integer arithmetic, rounded once to the paisa; hand-set cells override the formula (`lib/domain/rate_chart.dart`) |
| Short payout cycles (practice: 10-day, fortnightly, weekly) | Payout | Cycle boundaries incl. month ends and leap years (`lib/domain/cycle.dart`); statement and payment run (`lib/domain/statements.dart`) |
| Food Safety and Standards Act, 2006; Food Safety and Standards (Food Products Standards and Food Additives) Regulations, 2011 — minimum fat/SNF per class of milk, varying by state (India) | Chart minimums | **Not hard-coded.** Lowest fat and SNF are user-set chart parameters; milk below them is recorded as refused. Example values are placeholders — check current rules |
| Republic Act No. 7884 (National Dairy Development Act, NDA) and Republic Act No. 9711 (FDA Act of 2009) (Philippines) | Context | None — the app keeps a payout record and files nothing with either body |

## Install and run

Flutter 3.44 or newer (Dart 3.12).

```sh
flutter pub get
flutter run                      # connected Android phone or emulator
flutter run -d chrome            # or in a browser on the centre's PC

flutter test                     # rate chart, cycles, payout, passbook, export, widget flow
flutter analyze
dart format --output=none --set-exit-if-changed .

flutter build apk --release      # Android
flutter build web --release      # static files to serve from the centre's PC
```

### Layout

```
lib/
  domain/   pure Dart: money, readings, rate chart, cycles, book, statements, export
  data/     the one-document local store (shared_preferences) and the app state
  ui/       Collect, Members + passbook, Payout, Rate chart, Settings
test/       unit tests per domain rule + widget tests of the counter flow
docs/       the explainer site published with GitHub Pages
```

`lib/domain/` imports no Flutter, storage or plugins; a test enforces it, and another
fails the build if anything in `lib/` reaches for a network client.

Fat and SNF are held as tenths of a percent and quantity as thousandths of a litre/kg
(`int`); money is integer paise/centavos. No binary floating point touches an amount.

### Where the data is stored

One JSON document under the key `milkcollection.book.v1` via `shared_preferences`
(Android SharedPreferences; browser localStorage on web). Nothing else, nowhere else.

| Dependency | Why |
| --- | --- |
| `shared_preferences` | The smallest well-known local store that works on Android and web. The book is one JSON document; a database engine would be more moving parts for no gain. |
| `flutter_lints` | Lint rules, development only. |

## Scope and accuracy — what it does NOT do

- **No statutory numbers.** It holds no FSSAI / state minimum fat-SNF values and no
  official or union rate. Every price, range and minimum is yours to set; the example
  charts are placeholders — check current rules and your buyer's chart.
- **No instrument connection.** It does not read an analyser, electronic scale or
  lactometer; readings are typed in, at 0.1 % resolution for fat/SNF.
- **No SNF-from-CLR calculation.** Enter SNF as your analyser reports it. (Judgement call:
  the lactometer formula and its constants vary by source, so it is left out rather than
  guessed.)
- **Below-minimum milk is refused, not penalised.** Some centres buy sub-standard milk at a
  reduced rate; here it is recorded at zero. Above-maximum readings are capped, not
  extrapolated.
- **Payout date.** Payments recorded by *Record payout* are dated the cycle's last day;
  record a payment on another date from the member's page if you need to.
- **Weekly cycles run Monday–Sunday**; other week starts are not configurable.
- **No money movement or messaging.** It records that you paid; it does not pay, and it
  copies text rather than sending SMS/WhatsApp.
- **One device, no sync.** Two counters cannot share a book, and there is no automatic
  backup — use *Copy backup* in Settings.
- **Not included:** bonus/incentive/patronage-refund, TDS or tax, union dispatch and
  shortage reconciliation, multi-centre roll-up, printed slips, non-English interface.

MIT licensed. Part of Open MSME.
