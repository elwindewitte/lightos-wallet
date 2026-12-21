# Wallet — decision log

Each decision has what we chose, why, and what we rejected. Don't reopen one without new
facts. If it changes, edit the entry and add the date and reason. This log was started on
2026-12-21; earlier decisions were written down afterwards, from the code and its notes, with
the date they landed.

## D1 — Scope: cards on this phone, nothing else (2026-07)
- **Chosen:** add, find, show, rename and delete cards, all stored on the phone.
- **Why:** the job is getting a code scanned at the till, which needs no network or account.
- **Catch:** a lost or reset phone means adding the cards again (`ARCHITECTURE.md` Risk 2).
- **Rejected for v1:** cloud sync and accounts, payment and NFC cards, sharing.

## D2 — Versions
- **Chosen:** plain semver from 1.0.0 on, one changelog section per version. `versionCode` rises with
  every build, never repeats.
- **Why:** the same way of working as the other `lightos-*` tools, so the template's release
  workflow and `/create-pr` work here too (since 1.0.1, 2026-12-21).

## D3 — Drawing codes: our own encoders (2026-07-07)
- **Chosen:** plain-Kotlin encoders in `code/`, with a trimmed port of Nayuki's QR generator (MIT).
- **Why:** no barcode library was on Light's allow-list. The output was checked bit for bit against
  independent encoders and is pinned by tests.
- **Catch:** every new code type needs an encoder of our own.
- **Since then:** `com.google.zxing:core` is allowed now. Ours work and are tested, so there's no
  reason to swap. Consider ZXing first when a new type is needed.

## D4 — Store the number and type, never an image (2026-07-07)
- **Chosen:** a card is a name, a value and a code type; the code is drawn when the card opens.
- **Why:** it's always sharp at the screen's size, and drawing can improve without touching data.

## D5 — A barcode must read the same several times (2026-12-21)
- **Chosen:** matching reads in a row, half a second apart: 1 for QR, 2 for Code 128, EAN and UPC, 3
  for Code 39 and ITF.
- **Why:** two real cards were saved with a wrong number from one blurry frame, one of them with a
  valid check digit. Code 39 and ITF have no required check digit, so they need the most.
- **Catch:** a barcode takes 1–2 seconds. A Code 39 partly out of view can still read short
  (`ARCHITECTURE.md` Risk 1).
- **Rejected:**
  - **Reads straight after each other:** they all saw the same blur and agreed on the wrong number.
  - **Changing the SDK's scanner:** the Wallet carries no SDK edits.

## D6 — Search and select are their own screens (2026-10-19)
- **Chosen:** separate screens, not modes of the card list.
- **Why:** the back key pops the SDK's screen stack without telling the current screen, so leaving a
  mode with it closed the tool.

## D7 — Card names are unique (2026-10)
- **Chosen:** a name another card has, ignoring capitals and outer spaces, is refused.
- **Why:** two identical rows in the list can't be told apart.

## D8 — Lists look like LightOS's own (2026-12-21)
- **Chosen:** the text size, spacing and margin of the Notes list, as measured for Transit and used in
  Driving.
- **Why:** it should feel native, and bigger names are easier to tap at a till.

## D9 — Joined to the `lightos-tool` template by a merge (2026-12-21)
- **Chosen:** one merge of the template into this older repo; `/sync-template` from then on.
- **Why:** both come from Light's SDK, so git relates them already, and the Wallet's history stays.
- **Rejected:** starting a new repo from the template, which loses that history.
