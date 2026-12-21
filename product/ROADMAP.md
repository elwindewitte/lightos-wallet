# Wallet — roadmap

The Wallet is older than the tool template, so it has no numbered milestones before 1.0. What each
version brought is in `CHANGELOG.md`.

## Milestones
| Milestone | Done when |
|---|---|
| **1.0** — built, 1.0.0 | Add, show, find, rename and delete cards. |
| **Daily use** — fixes as 1.0.x | Used at real tills for a while. Every miss is fixed or written down. |
| **Submission** | Every box in `TEST_PLAN.md` is ticked, and it's submitted to Light's Tool Library. |

## Still open
- Scan a card of every type on a real phone, and compare each saved number with the card
  (`TEST_PLAN.md` § 4). So far only on the emulator, with a simulated camera.
- An in-store test at a real till, and a check in a dim room (`TEST_PLAN.md`).

## Ideas, not agreed
- Show the scanned number on the "Card name" screen, so a wrong read is caught before saving
  (`ARCHITECTURE.md` Risk 1).
- Move text fields to the SDK's `editText`, which Light asks tools to use, so keyboard updates arrive
  without a rebuild.
- More code types, when a real card needs one.
