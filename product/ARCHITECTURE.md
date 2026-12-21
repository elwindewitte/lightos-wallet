# Wallet — architecture

How the tool works, for whoever builds on it. Product behaviour is in `SPEC.md`; reasons
for each choice are in `DECISIONS.md`.

## Overview
```
LP3 tool (Compose, Light SDK)
 ├─ Cards ─────────► Room (wallet.db) via lightContext
 ├─ Recents ───────► DataStore via lightContext
 ├─ Scanning ──────► LightQrCodeScanner (the SDK's camera, Google ML Kit)
 └─ Showing a code ► our own encoders, drawn on a Compose Canvas
```
No keys, accounts or servers. Everything lives in `tool/src/main/kotlin/com/thelightphone/wallet/`:
screens at the top level, `data/` (storage) and `code/` (encoding, input checks).

## `lighttool.toml`
```toml
id = "io.github.elwindewitte.wallet"
label = "Wallet"
permissions = ["android.permission.CAMERA"]
capabilities = []
```

## Storage — Room, one source of truth
- `LoyaltyCard` (`LoyaltyCard.kt`) is the UI model: `id` (stable row id), `name`, `code`,
  `codeType`. Rename / delete / selection key on `id`. Names are unique (trimmed,
  case-insensitive): `NameCardScreen` and `EditCardNameScreen` share `NameEditor.kt`, which
  checks `CardRepository.isNameTaken` (DAO `nameExists`, `COLLATE NOCASE`, excluding the
  card being renamed) and shows a `LightFullscreenModal` on a clash.
- `data/`: `CardEntity` (`@Entity "cards"`), `CardDao` (`observeCards(): Flow`, plus
  `suspend` `insert` / `rename` / `deleteByIds`), `WalletDatabase` (`@Database`), and
  `CardRepository` — a process singleton (`getInstance { … }`) that maps entity↔model and
  exposes `observeCards(): Flow<List<LoyaltyCard>>`. Follows the `examples/authenticator`
  pattern.
- **Schema changes & migrations.** Each DB version's structure is exported to
  `tool/schemas/com.thelightphone.wallet.data.WalletDatabase/<version>.json` (committed;
  `exportSchema = true` + the `ksp { room.schemaLocation }` arg in `tool/build.gradle.kts`).
  **Prefer Room `@AutoMigration`**, which diffs these JSON files. Since SDK 0.2.1,
  `buildDatabase()` also takes an optional `configure` lambda for the Room builder, so a
  hand-written `Migration` can be registered with `addMigrations` when an auto-migration
  can't express the change. An update that changes the schema without a migration makes
  Room throw on open (the tool crashes; data stays on disk).
  To change the schema:
  1. Edit the entity, bump `version` in `@Database`, and add
     `autoMigrations = [AutoMigration(from = N, to = N + 1)]` (with an `AutoMigrationSpec`
     for renames/deletes, e.g. `@RenameColumn`, `@DeleteColumn`).
  2. Build; Room writes `N+1.json`. Commit it next to the old one. Never edit or delete a
     released version's JSON.
  3. Test on the emulator: install the old release, add cards, install the new build over
     it (TEST_PLAN § 9 "Survives an update"), and check the cards are intact.
  4. Bump `versionCode` in `tool/lighttool.toml` as for any release.
- Wiring: `HomeScreen` builds the repository once in a field via
  `lightContext.buildDatabase(WalletDatabase::class.java, CardRepository.DATABASE_NAME)`
  and passes it to `HomeScreenViewModel`, which surfaces the list with
  `repository.observeCards().stateIn(...)`. Writes are fire-and-forget on
  `viewModelScope`; the Room `Flow` re-emits, so there is no in-memory list to keep in
  sync. No seed data — a fresh install starts empty (Browse shows an empty-state hint).

## Screens & navigation
- `HomeScreen` (`@InitialScreen`) — the card list (Search / SELECT / ＋ bottom bar). With no
  cards it shows a first-run empty state instead: a short centered explanation and a
  bottom bar with a single text button, ADD (the Authenticator pattern).
- `SearchScreen` (returns the tapped `LoyaltyCard`; Home opens it) and `SelectCardsScreen`
  (bulk delete; returns the ids to delete after `DeleteCardConfirmScreen`) are **separate
  screens, not modes of Home**. Reason: the SDK's hardware-back path
  (`LightActivity.handleOnBackPressed` → its own `goBack()`) pops the back stack without
  calling `LightViewModel.onBackPressed()`, and the guardrail blocks `androidx.activity`
  (no `BackHandler`). So don't rely on `onBackPressed()` for in-screen modes — give each
  "mode" its own screen and let the back stack handle it.
- `CardDetailScreen` — opens one card and renders its code full-screen (see rendering).
  A bottom bar carries two text buttons, **RENAME** and **DELETE**, each navigating
  straight to its own screen. Edits are pushed back to the list through
  `onRename(id, …)` / `onDelete(id)` callbacks (not screen results) so they survive the
  hardware back button, which pops without a result.
- Rename / delete: the detail screen's RENAME → `EditCardNameScreen` (title "Rename") and DELETE →
  `DeleteCardConfirmScreen` (confirm). Bulk delete runs from Home's Select mode through
  the same confirm screen.
- Add flow (camera): `HomeScreen` ＋ → `ScanCardScreen` → (scanner popped, per SDK camera
  guidance) → Home pushes `NameCardScreen` → save.
- Add flow (manual): `ScanCardScreen` "Enter manually" → `EnterCodeScreen` → NEXT pushes
  `PickCodeTypeScreen(code)` → pick pushes `NameCardScreen`. Each step stays on the stack
  so Back returns one step with input kept (`EnterCodeViewModel` holds the
  `TextFieldState`); the finished `ScannedCode(code, codeType, name)` bubbles back up via
  `goBack` and Home saves it directly because `name` is set.
- Input checks (`code/CodeInput.kt`, plain Kotlin): `typesFor(value)` filters the type
  picker to types that can encode the value; `check()` flags a full-length EAN/UPC with a
  wrong check digit (shown with the SDK's `LightFullscreenModal`, LightOS's error pattern);
  `normalize()` appends the EAN/UPC check digit and uppercases Code 39. Codes are stored
  normalized (`HomeScreenViewModel.addCard`) and displayed normalized (`CardCodeView`), so
  the printed number always matches the bars. Empty NEXT/SAVE does nothing.
- Conventions: go forward with `navigateTo(screenFactory = { … }, resultCallback = { … })`;
  `goBack(result)` returns a value, while `goBack(null)` / `goBack()` delivers no result (a
  cancel) — a `resultCallback` only fires for a non-null result.

## Supported code types & rendering
Rendering is the core of this tool. A
card stores only its raw value + `CodeType` (`tool/.../code/CodeType.kt`, the source of
truth); nothing is stored as an image. `CodeEncoder.encode(value, type)` turns that pair
into drawable geometry at display time.

| `CodeType` | Symbology            | Kind | Accepted input |
| ---------- | -------------------- | ---- | -------------- |
| `QR`       | QR Code              | 2D   | any UTF-8 string (byte mode) |
| `CODE_128` | Code 128             | 1D   | ASCII 32–126; auto Code C for digit runs, else Code B |
| `EAN_13`   | EAN-13               | 1D   | 12 digits (check digit appended) or 13 |
| `EAN_8`    | EAN-8                | 1D   | 7 digits (check digit appended) or 8 |
| `UPC_A`    | UPC-A                | 1D   | 11 digits (check digit appended) or 12 |
| `CODE_39`  | Code 39              | 1D   | uppercased `0-9 A-Z` and `- . space $ / + %` |
| `ITF`      | Interleaved 2 of 5   | 1D   | an even number of digits |

`CodeType` also carries `is2d` and `displayLabel` (labels for the manual type picker).

**How they're drawn** — all encoders are plain Kotlin, vendored as source under
`tool/.../code/`, no Gradle dependency and no Android APIs (passes the plugin
guardrails; why not a library: `DECISIONS.md` D3):
- `QrEncoder.kt` — a trimmed MIT-licensed port of Nayuki's QR generator (byte mode,
  auto version + ECC boost, full mask selection). Emits a `CodeGeometry.QrMatrix`.
- `Barcode1DEncoders.kt` — the five 1D symbologies, each producing a
  `CodeGeometry.BarPattern` (run-length bar/space widths). GS1 for EAN/UPC, ISO/IEC
  15417 for Code 128, ISO/IEC 16388 for Code 39 and ITF.
- `CodeGeometry.kt` is the drawable model; `CardCodeView.kt` scales it to fill the
  screen on a Compose Canvas — black on white with a quiet-zone border, snapped to whole
  pixels for crisp scanning. Invalid input throws `Barcode1DEncoders.EncodeException`.

Growing the set: add an enum case, a `CodeEncoder.encode` branch, and an encoder. The set
is deliberately small for v1 and grows as real cards turn up types we don't yet handle.

## Camera scanning
- The tool cannot own the camera: the guardrail blocks `LocalContext`, and CameraX / ML
  Kit are `implementation`-only in `sdk/ui` (not on the tool's classpath). The camera
  lives in the SDK; the tool owns the *screen*.
- `ScanCardScreen` uses the SDK's `LightQrCodeScanner` (`sdk/client/.../LightClientUiUtils.kt`,
  wrapping `sdk/ui/.../LightCodeScanner.kt`) with `formats` = the `LightBarcodeFormats`
  constants we can render, and reads results from `onScannedBarcode` (`LightScannedBarcode`:
  `value`, `format` as an `Int`, `rawBytes`). Without `onScannedBarcode` it only reports QR.
  ML Kit auto-detects the symbology, so there is **no QR-vs-barcode prompt** — the detected
  format maps straight to a `CodeType`, and unrenderable formats are never enabled.
  **One read is never trusted for barcodes.** The SDK reports the first frame that decodes,
  and a blurry one can give a wrong but valid-looking number (two real cards were saved
  wrong this way). `ScanConfirmer` wants matching reads in a row (QR 1, Code 128 / EAN / UPC
  2, Code 39 / ITF 3); `ScanCardScreen` restarts the scanner via `key(attempt)` for each
  one, 500 ms apart so the reads don't all see the same blur. Not covered: a Code 39 partly
  outside the camera's view can read as a shorter number, consistently.
- ML Kit's `rawValue` must match what `Barcode1DEncoders` expects, so a scanned code redraws
  identically (e.g. EAN/UPC check digits). Verify this when adding a symbology.

## Text input & the LP3 keyboard
- Name / code entry uses the SDK `LightTextInputEditor` (`EditCardNameScreen`,
  `NameCardScreen`, `EnterCodeScreen`). Each **must** be a `LightScreen` (owning its own
  ViewModelStore) with a **distinct editor title** — the SDK caches the keyboard view
  model by title, so a shared title leaves later editors unresponsive.
- Search uses the embedded keyboard directly (`SearchScreen` + `SearchKeyboardCallback`)
  because `LightTextInputEditor` has no slot for live results between field and keyboard.
  It builds an `EnQwertyLp3KeyboardViewModel` the same way `LightTextInputEditor` does
  (copy that file when the keyboard library changes); `SearchKeyboardCallback` mirrors the
  SDK's `internal` `TextInputKeyboardCallback`, except Return hides the keyboard (tap the
  search field to show it again). Default order is most-recently-opened; recents are
  ids persisted in the tool's DataStore (`data/RecentCardsStore.kt`, key
  `recent_card_ids`) by `HomeScreenViewModel`.

## Risks
1. **A barcode partly out of view.** ML Kit can read a Code 39 that runs off the camera's picture as a
   shorter number, the same one every time, so repeat reads don't catch it (seen on the emulator,
   2026-12-21). Fallback: compare the number with the card (`TEST_PLAN.md` § 4).
2. **Cards aren't backed up.** LightOS backups only cover files under `files/shared`; the Room database
   isn't one. A lost or reset phone means scanning the cards again.
3. **Usage data from ML Kit.** The SDK's scanner sends Google anonymous usage statistics, never card
   numbers. It's disclosed in `README.md`; only Light can change it.
