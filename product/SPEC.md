# Wallet — product spec

What the tool does, screen by screen. Written for design: what each screen shows and
why, not how it is built (see `ARCHITECTURE.md`). Decisions and their reasons live in
`DECISIONS.md`.

## Principles
- **One job:** show the right card's code at the till, so it scans. No offers, points, feeds or
  shops.
- **Black & white only.** The LP3 display is greyscale, so size, weight and shape carry all
  meaning. A code is always black on white, whatever the theme.
- **The code is the headline.** On an open card it's the largest thing on screen, with nothing
  over or beside it.
- **Never save a code that won't work.** Only types the Wallet can draw are scanned or offered, and
  a barcode must read the same several times before it's accepted.
- **No pull-back mechanics.** The tool does nothing unasked: no notifications, no badges.

## Visual language (used on every screen)
| Element | Look | Notes |
|---|---|---|
| List row | Large text (the SDK's `Heading`), 0.5 grid units above and below | As LightOS's own lists (Notes) and Driving's planned drives. Long names wrap |
| List margin | 2 grid units on the left; the scrollbar runs along the right edge | Search results use 1, to line up with the search field |
| Select circle | A ring, filled when selected, 1.2 units, before the name | Select mode only |
| Code surface | White, full width, the code in black with the number under it | Barcodes 6 units high; QR codes square, at most 16 units |
| Bottom bar | Text buttons in capitals, icons for Search and ＋ | |
| Message | LightOS's full-screen message with ✕ | Duplicate name, wrong check digit |

## Flow
```
Card list ──► Card ──► Rename
   │            └────► Delete? (confirm)
   ├── Search ──► Card
   ├── SELECT ──► Delete? (confirm)
   └── ＋ ──► Scan card ──► Card name ──► Card list
                  └── ENTER MANUALLY ──► Card number ──► Code type ──► Card name
```

## 1. Card list (the screen the tool opens on)
- Every card by name, alphabetical, ignoring capitals. No top bar, so more cards fit. Tap a card to
  open it.
- Bottom bar: Search, SELECT, ＋.
- **Empty:** the title "Wallet", "No cards yet. Add your first one." and one button, ADD.

## 2. Card
- Top bar: back and the card's name, cut off with "…" when long.
- The code surface, straight under it. A barcode fills the width in whole pixels, so its edges stay
  sharp.
- The number under the code matches the bars, check digit included.
- Bottom bar: RENAME, DELETE.

## 3. Search
- A text field with ✕ to close, the results, and the keyboard.
- **Nothing typed:** the cards opened before, most recent first, remembered across restarts. With
  none yet: "Type to search your cards".
- **Typing** filters all cards by name, ignoring capitals. No match: "No cards found".
- Return hides the keyboard so the results get the whole screen; tapping the field brings it back.

## 4. Select
- The list with a circle before each name. The title counts: "Select to delete…", then "2 selected".
- Bottom bar: CANCEL, DELETE. Deleting asks first.

## 5. Scan card
- The live camera with a viewfinder. The type is detected, never asked. The camera permission is
  asked the first time.
- Reads QR, Code 128, EAN-13, EAN-8, UPC-A, Code 39 and ITF, and ignores everything else.
- A QR code is accepted at once. A barcode takes a second or two: it has to read the same 2 or 3
  times in a row.
- Bottom bar: ENTER MANUALLY.

## 6. Card number, then Code type (by hand)
- **Card number:** a text field, never capitalized automatically. NEXT does nothing while it's empty.
- **Code type:** only the types that can hold what was typed. A wrong last digit in an EAN or UPC
  shows a message with the digit it should be; a missing one is filled in.
- Back goes one step at a time and keeps what was typed.

## 7. Card name and Rename
- A text field with SAVE, which does nothing while it's empty.
- A name another card has (ignoring capitals) shows "A card called “…” already exists. Choose another
  name." and keeps what was typed.

## 8. Delete?
- "Delete “name”?" or "Delete 3 cards?", then "This can’t be undone." CANCEL or DELETE.

## Out of v1
Cloud sync, accounts, payment and NFC cards, sharing (`DECISIONS.md` D1).
