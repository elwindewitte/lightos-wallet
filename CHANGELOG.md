# Changelog

What changed in Wallet, newest first. Each version lists what's **New**, what's
**Improved** and what's **Fixed**; a heading is left out when there's nothing under it.
Versions follow `versionName` in `tool/lighttool.toml`.

## 1.0.1 — 2026-12-21

### Improved
- **Bigger list text.** Card names are the size of LightOS's own lists, such as Notes, with the
  same spacing and margin.

### Fixed
- **Wrong numbers from scanning.** One blurry moment could save a card with a wrong number. A
  barcode now has to read the same a few times in a row, which takes a second or two. Check the
  cards you already scanned: if a number doesn't match the card, delete it and scan it again.
- **No automatic capitals in card numbers.** Typing a code by hand no longer starts with a
  capital letter.

## 1.0.0 — 2026-10-29

### New
- **Store your cards.** Scan a loyalty or membership card's barcode or QR code, or type its
  number, and give it a name.
- **Show a card at the till.** Its code is drawn as large as the screen allows, black on white,
  with the number under it.
- **Find and manage cards.** Search by name with recently opened cards first, rename a card, and
  delete one or several at once.
