# CLAUDE.md — Wallet (LightOS tool)

## What this is
**Wallet** stores loyalty and membership cards on the Light Phone III and shows their barcodes and
QR codes for scanning in-store. It is built on the Light SDK (a fork of `lightphone/light-sdk`, via
the `elwindewitte/lightos-tool` template). Everything stays on the phone: no keys, accounts or
server, and it works offline.

**Its one job:** show the right card's code at the till, so it scans.

**In v1:** add a card by scanning it with the camera or typing its number and code type, store
cards on the device, list and search them, open one to show its code full-screen in high contrast,
rename and delete cards.

**Explicitly out of v1:** cloud sync or accounts, payment and NFC cards, sharing
(`product/DECISIONS.md` D1). Ask before adding anything beyond this scope.

**Status:** 1.0 is built, and in daily use before going to Light's Tool Library
(`product/ROADMAP.md`). The tool lives in `tool/src/main/kotlin/com/thelightphone/wallet/` (id
`io.github.elwindewitte.wallet`; the package predates the template's naming rule). There are no SDK
edits: `sdk/`, `plugin/` and the build files match Light's. Keep it that way.

**Testing on the emulator** (things that cost time once):
- Use the scripts: `./scripts/start-emulator.sh` boots the emulator (always with `-writable-system`,
  or Android drops the LightOS app and its settings) and `./scripts/install-emulator.sh` builds and
  installs. The second swaps in the emulator's `serverPackage` for that build only, so
  `tool/lighttool.toml` stays on `com.lightos` in git.
- **The emulator queue doesn't recognise these scripts** (it only sees `adb` and `gradlew install`).
  Run `.claude/scripts/emulator-queue wait` before them.
- With a phone plugged in, prefix scripts with `ANDROID_SERIAL=emulator-5554`, or Gradle installs the
  emulator build on the phone too.
- LightOS Settings → Allowed Tools must be **All Tools**, or the Wallet is refused ("unable to request
  camera permission").
- `./scripts/load-mock-cards.sh` **replaces every card** on the emulator with 10 fake Dutch ones
  (`scripts/mock-cards.sql`, every code type except ITF) and clears recents.
- Launch with `adb shell am start -n io.github.elwindewitte.wallet/com.thelightphone.sdk.LightActivity`.
  Give it a few seconds: a tap right after a restart can get lost.
- Test scanning without a card: `./scripts/start-emulator.sh -camera-back videofile:/abs/path.mp4`
  uses a video as the camera. It's read again from the start each time the camera opens, so replacing
  the file mid-scan gives each read its own picture. ML Kit needs the whole code in view.
- The emulator shows Roboto, not LightOS's Akkurat (licensed; never commit font files). Judge
  typography on the phone.

**Read these before building** (they are the source of truth for the product):
- `product/SPEC.md` — screens, flows and the visual language (for design).
- `product/ARCHITECTURE.md` — storage and database changes, screens, code types and drawing,
  scanning, risks.
- `product/ROADMAP.md` — what's done and what's next.
- `TEST_PLAN.md` — the checklist to run before a release or submission.
- `CHANGELOG.md` — what is new, improved and fixed per version. Add a line for every
  user-visible change, under the unreleased version.
- **Versions.** Plain semver from 1.0.0 on. If the top version already shipped, open the next one:
  a `## X.Y.Z — unreleased` section at the top of `CHANGELOG.md`, with `versionName` to match and
  `versionCode` one higher in `tool/lighttool.toml`. Start the title of the PR that ships it with the
  version (`1.0.2: …`); merging it dates and tags the version (`tool-release.yml`). `versionCode`
  must rise with every build, never repeat.
- `product/DECISIONS.md` — what was decided, why, and what was rejected. Don't re-argue
  a decision there without new facts; update the log if one changes.

## Design constraints (non-negotiable)
- The display renders black & white. Design for high contrast; never rely on color.
- One screen, one job. No feeds, no dashboards, no cross-linking.
- No notifications, badges, or any mechanic designed to pull the user back to the tool.
- The scannable code is the whole point: when a card is open, render the barcode as
  large, bright, and unobstructed as the screen allows.
- Lists look like LightOS's own (Notes); see "Visual language" in `product/SPEC.md`.

## Technical rules — from SDK source (fork of lightphone/light-sdk)
All facts below are read from this repo's source, not guessed. File references are
relative to the repo root. Re-verify after each `/sync-sdk` — the SDK is early
and changing fast. **Current SDK version: 0.4.7** (`gradle.properties` `sdkVersion`).

### Where the tool code goes
- Write the tool in the `tool/` module: `tool/src/main/kotlin/`.
- Tool metadata (id, label, version, permissions) lives in `tool/lighttool.toml`,
  NOT in `build.gradle.kts`. You cannot set `applicationId`/`versionCode`/
  `versionName`/`namespace` in the build script — the plugin generates the
  AndroidManifest from `lighttool.toml` (`plugin/.../ManifestGenerator.kt`).
- `versionName` must be `major.minor.patch` semver (e.g. `0.0.1`) — the plugin now
  rejects anything else (`LightToolMetadata.validateVersionName`). `"1.0"` fails; use `"1.0.0"`.
- **Tool ids in Light's namespaces are reserved** (SDK 0.2.5): any id whose *second* segment
  is `lightphone` or `thelightphone` (`com.thelightphone.*`, `org.lightphone.*`, …) is
  Light's. Locally it's only a build **warning** (`LightToolPolicy.isReservedToolId`, warned in
  `LightSdkPlugin.kt`), but the dashboard won't register it and the build server rejects it.
  The template's id is now `com.example.mytool`. **The convention for tools made from this template
  is `io.github.<username>.<toolname>`** (GitHub username, lowercase; tool name = repo name minus
  `lightos-`, lowercase, only `a-z0-9`, e.g. `lightos-transit` → `io.github.elwindewitte.transit`), with the Kotlin package to match. This is a house rule,
  not Light's: Light only needs a valid, non-reserved, globally unique id (`docs/tool_metadata/README.md`).
  **Never change a published id.** Light treats a new id as a different tool. `/review-tool` checks both.
  The bundled `examples/` keep `com.thelightphone.*` ids, so `check` prints that warning for them; ignore it.
- `serverPackage` (in `lighttool.toml`) **must be `com.lightos`** since SDK 0.2.0 — any
  other value fails the build (`LightToolMetadata.validateServerPackage`) unless you pass
  `-DlightSdk.allowAltServerPackage=true`. For the LightOS emulator, set
  `serverPackage = "com.thelightphone.sdk.emulator"` *and* build with that flag, e.g.
  `./gradlew :tool:installDebug -DlightSdk.allowAltServerPackage=true`
  (`docs/system_app/README.md` §9). Set it back to `com.lightos` before submitting.
- The SDK library you build against is `sdk/client`; shared UI is in `sdk/ui`.

### Navigation
- A screen extends `LightScreen<ResultType, ViewModelType>` (or `SimpleLightScreen<ResultType>`)
  and implements `@Composable Content()`. Source: `sdk/client/.../LightScreen.kt`.
- Exactly one screen is annotated `@InitialScreen` (KSP fails the build otherwise).
- Move forward: `navigateTo(::NextScreen) { result -> ... }`. Go back: `goBack(result)`.
  `goBack(null)` / `goBack()` delivers no result (a cancel) — a `resultCallback` only
  fires for a non-null result.
- The SDK owns the back stack and wires the hardware back button — do not hand-roll
  navigation. Optional VM hook `onBackPressed(): Boolean` (return true to consume).

### What you're allowed to use (guardrail is a Gradle plugin)
The `com.thelightphone.light-sdk` plugin (`plugin/.../LightSdkPlugin.kt`) fails the
build if you pull in anything off the allow-list. Since SDK 0.2.0 it also rejects
**non-exact versions** — `1.+`, ranges like `[1,2)`, `latest.*`, and `-SNAPSHOT` all fail
(`LightSdkPlugin.findVersionViolation`); pin exact versions. Allowed deps include: Compose,
`activity-compose`, coroutines, `androidx.lifecycle`, `androidx.datastore`,
`androidx.room`, `androidx.work`, `androidx.startup`, okhttp, ktor,
kotlinx-serialization, kotlinx-io, `org.jetbrains.kotlinx:kotlinx-datetime`,
`org.bouncycastle:bcprov-jdk18on` (crypto provider), `com.google.zxing:core`
(barcode encode/decode), `org.sol4k:sol4k` (+ `tweetnacl`, `utilities` — Solana),
`androidx.core:core-splashscreen`,
`org.unifiedpush.android:connector`, `com.thelightphone.toolmanager` and
`com.github.lightphone.light-tool-manager` (the Tool Manager client/server libs, from JitPack since
0.2.13, see below), `androidx.media3`,
`de.connect2x.trixnity:trixnity-client*` (Matrix chat SDK; added 0.2.0), and the LP3 keyboard
(`com.thelightphone.lp3keyboard` / `com.github.lightphone:light-keyboard`, now v0.0.21).
The exact
allow-list is source of truth in
`plugin/src/main/resources/com/thelightphone/plugin/allowed-dependencies.txt` (moved out of
`LightSdkPlugin.kt` in SDK 0.2.0; loaded into `ALLOWED_DEPENDENCIES`) — re-check it; it
grows most syncs. Matching is stricter too: an entry without `:` matches that group and its
subgroups only (`androidx.room` no longer matches `androidx.roomx`).
Blocked: raw Android APIs — `android.content.Context`/`Intent`/`BroadcastReceiver`,
`LocalContext.current`, `startActivity`, `getSystemService`, reflection.
Use the `lightContext` wrapper instead of a raw Context.
- **If you need functionality whose library isn't on the allow-list** (e.g. a
  particular encoder/parser), a technique that passes the guardrail is to vendor a
  **dependency-free, plain-Kotlin** implementation as *source* under `tool/...` — no
  Gradle dependency and no Android APIs, so the plugin allows it. Prefer an allowed
  library when one exists; vendoring is the fallback.

### Permissions
- Declared in `tool/lighttool.toml` `permissions = [...]`; allow-list is in
  `plugin/.../LightToolMetadata.kt` (`INTERNET`, `CAMERA`, `RECORD_AUDIO`, location,
  notifications, etc. — check the source for the current set).
- Runtime request: `rememberPermissionRequestLauncher(Manifest.permission.X)`
  then `.launch()`; check with `checkPermission(...)`.
- **`capabilities = [...]`** (new, Aug 2026) is a *separate* `lighttool.toml` list for
  opt-in SDK features that need manifest plumbing beyond a plain permission. Allow-list:
  `LightToolPolicy.ALLOWED_CAPABILITIES` in `plugin/.../LightToolMetadata.kt` — currently
  `"detached-audio"`, `"tool-manager-provider"` (added SDK 0.1.2), and (added SDK 0.2.0)
  `"audio-dash"` (puts `media3-exoplayer-dash` on your classpath, at the SDK's media3
  version, for DASH streams) and `"cleartext-http"` (sets `usesCleartextTraffic="true"`
  so the tool can reach plain-`http://` servers, e.g. a NAS at `192.168.x`), and (added SDK
  0.2.10) `"alerts"` (scheduled alerts, see "Alerts" below). Docs:
  `docs/tool_metadata/README.md`. A capability generates
  its own permissions, so hand-writing one of those permissions is now a **build error**
  telling you to declare the capability instead. Don't list both. (Exception:
  `POST_NOTIFICATIONS`, which `alerts` generates but you may also list yourself.)
- **Some permissions imply another one** (new, SDK 0.1.2): declaring
  `ACCESS_FINE_LOCATION` makes the plugin also emit `ACCESS_COARSE_LOCATION` into the
  generated manifest, because Android lint flags fine-without-coarse. You only list fine.
  Source: `LightToolPolicy.PERMISSION_IMPLIED_PERMISSIONS`.

### Camera / scanning
- The tool cannot own the camera directly: the guardrail blocks `LocalContext`, and
  CameraX / ML Kit are `implementation`-only in `sdk/ui` (not on the tool's classpath).
  The camera lives in the SDK; the tool owns the *screen*.
- Call the client wrapper `LightQrCodeScanner(onScanned, onBack, title, formats,
  onScannedBarcode)` (`sdk/client/.../LightClientUiUtils.kt`); it handles the camera
  permission flow. It defaults to QR-only and `onScanned(String)`. Since Oct 2026 (still
  SDK 0.2.0) it can also decode other symbologies: pass
  `formats = LightBarcodeFormats.COMMON` (or a list of constants such as `AZTEC`, `PDF417`,
  `CODE_128`, `EAN_13`), and pass `onScannedBarcode` to get a `LightScannedBarcode`
  (`value`, `format`, and `rawBytes` for binary payloads such as Aztec tickets). When
  `onScannedBarcode` is set, it receives *every* scan and `onScanned` is skipped. When it
  isn't, non-QR scans are silently dropped. Compare `format` against `LightBarcodeFormats.*`.
- The underlying UI composable was renamed `LightQrCodeScanner` → **`LightCodeScanner`**
  (`sdk/ui/.../LightCodeScanner.kt`, which also defines `LightBarcodeFormats` and
  `LightScannedBarcode`); its `title` and `formats` are now required. Tools should use the
  client wrapper, not this. Other camera surfaces (photo capture etc.) would still have to
  be added in the SDK (`sdk/ui` + `sdk/client`), not the tool. Re-verify after each `/sync-sdk`.

### Audio (playback, recording, capture, synthesis)
- The tool never touches a raw Android audio API. The entry point is the `LightAudio`
  factory, built from the screen's `sealedActivity`:
  `val audio = DefaultLightAudio(sealedActivity)`. Source:
  `sdk/client/.../audio/LightAudio.kt`. It exposes four builders, one per job:
  - `newPlayer(LightPlayerSpec(usage, playback, cache))` → `LightAudioPlayer`: file/asset/URL
    playback (ExoPlayer under the hood). **Changed in SDK 0.2.0** — it used to be
    `newPlayer(usage, playback)`. Feed it a queue of `LightAudioItem`
    (`LightAudioSource.FileSource` / `AssetSource` / `UrlSource` + `LightMediaMetadata`,
    plus an optional stable `id` — defaults to the URL; set it for rotating signed URLs so
    the cache still hits). Reactive `StateFlow`s: `positionMs`, `durationMs`, `isPlaying`,
    `currentMediaItemIndex`, `queue` (`List<LightQueueItem>`), `availability`
    (`LightAudioPlayerAvailability`, now incl. `Refused`). Controls: `play/pause/stop/seekTo`,
    `seekToDefaultPosition(index)`, `skipToNext/Previous`; queue editing
    `addMediaItem` / `removeMediaItem` / `moveMediaItem` / `replaceMediaItem` (0.2.0).
    **`skipForward`/`skipBack` (15s) were removed in 0.2.0** — do it yourself with
    `seekTo(positionMs ± 15_000)` clamped to `durationMs`. Props `speed`, `skipSilence`,
    `pauseAtEndOfMediaItems`. Manages audio focus automatically (ducks on transient loss,
    pauses/resumes). Call `release()` when done.
  - **Player additions** (SDK 0.2.14): `playWhenReady` (stays `true` while buffering, unlike
    `isPlaying`) and `playbackState` (`Idle`/`Buffering`/`Ready`/`Ended`) flows; `repeatMode`
    (`LightRepeatMode.Off/One/All`); `volume` (0..1, this player only); `deviceVolume` flow +
    `setDeviceVolume()` (the phone's media volume); `setMediaQueue(items, startIndex,
    startPositionMs)` to resume partway (a `seekTo` straight after goes to 0, because the duration
    isn't known yet); bulk `addMediaItems` / `replaceMediaItems` (one queue update, use for shuffles).
  - **Live radio titles** (SDK 0.4.3): `player.streamMetadata` → `LightStreamMetadata(title, url)?`,
    the raw ICY fields from Icecast/SHOUTcast streams. To show the title on the lock screen of a
    *detached* player, set `LightPlayerSpec(streamDisplay = LightStreamDisplay.IcyTitle)`
    (default `Off`; must match when reconnecting, like usage and cache).
  - `LightMediaCache(name, sizeBytes)` in the spec gives streamed audio an on-disk LRU
    cache keyed by `LightAudioItem.id` (`sdk/client/.../audio/LightMediaCache.kt`). Reusing
    a cache name with a different size in one process throws `IllegalArgumentException`.
  - `newRecorder(cfg)` → `LightAudioRecorder`: mic → encoded file. `RecorderConfig`.
  - `newCapture(cfg)` → `LightAudioCapture`: raw PCM mic stream as a `Flow` of buffers,
    for real-time processing/visualization. `CaptureConfig` can request `MicSource.Unprocessed`.
  - `newVoice(usage, sampleRate)` → `LightAudioVoice`: low-level monophonic PCM sink for
    synthesis/tones; use several voices for overlapping sounds.
- `LightAudioUsage` (`Music` / `Speech` / `Alarm` / `VoiceCall`) sets the Android audio
  attributes — pick the one matching the sound so the OS uses the right volume stream and
  focus policy.
- Recording/capture require the `RECORD_AUDIO` permission in `lighttool.toml`. LightOS
  drives the grant; the SDK throws a typed `LightAudio*Exception` if it's denied.
- **Per-item usage** (SDK 0.2.3): `LightAudioItem(..., usage = LightAudioUsage.Speech)` lets one
  queue mix speech and music. Only `Music` and `Speech` count (others are ignored with a log
  warning); `null` follows `LightPlayerSpec.usage`. `LightQueueItem.usage` reports it back. The
  item's usage drives audio processing and the lock-screen controls: previous/next for `Music`,
  ±15s for `Speech`. `Alarm`/`VoiceCall` hide nothing. The tool's own controller keeps every
  command. Source: `sdk/client/.../audio/AudioTypes.kt`, `LightAudioService.kt`.
- Since 0.2.3 tapping the platform media session opens the tool (`setSessionActivity`). No wiring
  needed. A detached reconnect must still match `LightPlayerSpec.usage`, even while the current
  item plays with a different usage.
- Foreground audio is supported (playback survives when the tool isn't front-most).
- **Detached playback** (new, Aug 2026): pass `LightAudioPlayback.Detached` to
  `newPlayer(...)` and playback keeps running in a foreground service after the tool's
  activity is destroyed; a later screen reconnects to the same session. Requires
  `capabilities = ["detached-audio"]` in `lighttool.toml` — without it the SDK throws
  `LightAudioPlayerException` telling you to add it. Only **one** detached player handle
  may exist at a time, and reconnecting must use the same `LightPlayerSpec` (usage *and*
  cache, since 0.2.0) as the live session. A detached session that is **paused with no tool holding the handle** is torn
  down after an idle timeout — raised from 60s to **15 minutes** in SDK 0.1.1
  (`IDLE_STOP_MS`), so a user can wander off and still resume. Active playback is never
  subject to it. Source: `sdk/client/.../audio/LightAudioService.kt`,
  `DetachedSessionState.kt`; rationale in `docs/design_decisions/detached_audio.md`.
- Full worked reference: `examples/audio-demo/`.

### NFC (new, Aug 2026)
- Entry point mirrors audio: `val nfc = DefaultLightNfc(sealedActivity)`. Source:
  `sdk/client/.../nfc/LightNfc.kt`. Read-only — this is a **reader**, no card emulation.
- `nfc.availability` → `LightNfcAvailability` (`Unsupported` / `PermissionMissing` /
  `Disabled` / `Ready`). Note it can be genuinely unknown early; don't render
  "unsupported" before the adapter has reported in.
- `nfc.newReader(LightNfcReaderConfig(...))` → `LightNfcReader`, emitting `LightNfcTap`
  (serial number + decoded NDEF `records`, with `.text` / `.uri` shortcuts). Config
  covers `technologies` (NfcA/B/F/V), `skipNdefCheck`, `platformSounds`,
  `presenceCheckDelayMs`.
- **Smart cards / ISO-DEP** (new, SDK 0.2.0): `reader.withIsoDep { card -> card.transceive(apdu) }`
  holds reader mode open while your block runs and gives you a `LightIsoDep`
  (`transceive(ByteArray)`, `maxTransceiveLength`, `timeoutMs`) for raw APDU exchange —
  e.g. transit/EMV/ID cards. Non-smart-card tags and a card pulled away surface as
  `LightNfcReadException`. Source: `sdk/client/.../nfc/LightIsoDep.kt`. Still read-side only.
- Requires `android.permission.NFC` in `lighttool.toml` permissions.
- Ready-made UI: `LightNfcTapReader(state, onBack, ...)` in `sdk/ui`, driven by a
  `LightNfcTapState` — it already renders the disabled/no-permission/unsupported copy.

### Connectivity (new, Sep 2026 — SDK 0.1.1)
- `lightContext.connectivity` → `LightConnectivity` (`sdk/client/.../LightConnectivity.kt`).
  Read-only network state; no raw `ConnectivityManager` in the tool.
- `currentStatus: NetworkStatus` for a one-shot read; `observeNetworkStatus(): Flow<NetworkStatus>`
  for live updates (already `distinctUntilChanged().conflate()`, and it unregisters its
  callback when the flow is cancelled — just collect it from a scope).
- `NetworkStatus(isConnected, isWifi, isMetered)`. `isMetered` is true unless the network
  reports `NET_CAPABILITY_NOT_METERED` — i.e. treat "unknown" as metered, so it's the right
  signal for "should I hold off on a big download?".
- Both members are annotated `@RequiresPermission(ACCESS_NETWORK_STATE)`. That permission is
  not currently in `LightToolPolicy`'s allow-list for `lighttool.toml` — the SDK library
  declares it, so a tool doesn't hand-declare it. Verify on the emulator before relying on it.

### Dialer (partial, Sep 2026 — SDK 0.1.1)
- `LightServiceMethod.OpenDialer(phoneNumber)` exists in `sdk/shared`, handled in
  `LightSdkService` and dispatched to a `LightSdkServer.onOpenDialer` hook the enclosing
  LightOS app sets. **This is OS-side plumbing — there is no tool-facing wrapper yet.**
  Don't design around it until the SDK exposes something on `lightContext` / the screen API.

### Bluetooth settings (new, SDK 0.4.7)
- `suspend openBluetoothSettings(): LightResult<Unit>` (top-level, `sdk/client/.../LightSettings.kt`)
  opens LightOS on its Bluetooth screen, e.g. to pair headphones. No permission needed. It only
  opens the screen: a tool can't list, pair or connect devices. An older LightOS returns an error,
  so handle `LightResult.Error`.

### Location (new, Sep 2026 — SDK 0.1.2)
- There is no `lightContext.location` wrapper. Location goes through the service-method
  channel: `callRemoteServiceMethod(LightServiceMethod.GetCurrentLocation, Unit)`.
  Source: `sdk/shared/.../LightServiceMethod.kt`. Four methods:
  - `GetCurrentLocation` → `Response(latitude, longitude, accuracyMeters, timestampMs)`,
    all nullable — it reads the **cached** location LightOS last stored, so treat nulls as
    "not known yet" rather than an error.
  - `GetDefaultLocation` → `Response(latitude, longitude)` — the home/default location the
    *user* set in LightOS for tools like directions/rideshare. No GPS involved.
  - `RequestLocationUpdates` / `ReleaseLocationUpdates` — tell LightOS to start/stop
    actually listening. Listening stays on while *any* tool has asked within ~1 minute, so
    re-request on a timer (the demo re-requests every 30s) and release in a `finally`.
- Declare `android.permission.ACCESS_FINE_LOCATION` in `lighttool.toml`; request it at
  runtime with `rememberPermissionRequestLauncher`. All but `GetDefaultLocation` need it.
- Worked reference: `examples/ui-demo/.../UiDemoLocationScreen.kt`. The emulator can spoof
  a location (`sdk/emulator/.../EmulatorLocationHelper.kt`), so this is testable without a phone.

### Tool Manager — local file transfer & sideloading (new, Sep 2026 — SDK 0.1.2)
- The **Tool Manager** is a browser-based UI (served from the phone/emulator over local
  WiFi) that lets a user move files to and from a tool's private storage, and lets a
  developer install an APK. Docs: `docs/tool_manager/README.md`,
  `docs/sideloading/README.md`. Repo: `lightphone/light-tool-manager`.
- To expose your tool's files to it: add `capabilities = ["tool-manager-provider"]` in
  `lighttool.toml` (the plugin then generates a `LightFileProvider` `<provider>` with the
  discovery `meta-data`), then override `getToolManagerManifest(): ClientToolManifest?` on
  your `@EntryPoint` object to declare the directory structure/UI the user will see
  (`ClientLeafNode` + `FileBrowserSpec`, or `ClientBranchNode` to nest). Each spec's
  `path` becomes a directory under your tool's `files/shared`.
- Optional hook: `override suspend fun onToolManagerDataUpdate()` on the same entry point
  runs (in a WorkManager worker, ~10 min budget) whenever the user changes your files.
  Source: `sdk/client/.../EntryPoint.kt`, `LightToolManagerNotifyJob.kt`.
- **Jobs** (SDK 0.2.0): the Tool Manager can start a tool's `@LightJob` by its key and poll
  its status (`sdk/client/.../LightToolManagerJobBridge.kt`); the job's
  `LightJobResult.Success(message, outputFilePath)` / `Error(reason)` are what it shows.
  Worked reference: `examples/tool-manager-demo/`.
- Worked reference: `examples/tool-manager-demo/`.
- **Developer uninstall** (SDK 0.2.3): the Tool Manager's developer section gained an uninstall
  form that takes a package name. It's gated by the OS-side `LightSdkServer.canBeUninstalledByToolManager`,
  which defaults to `false`. The emulator turns it on; don't assume production LightOS does.

### Backups (new, SDK 0.2.3)
- Users can back tool data up to their own cloud storage (Google Drive, Dropbox, WebDAV). It
  piggybacks on the Tool Manager: add `capabilities = ["tool-manager-provider"]`, then set
  `canBeBackedUp = true` on each `ClientLeafNode` in `getToolManagerManifest()` (`showHiddenFiles =
  true` includes dotfiles). Docs: `docs/backups/README.md`. Worked reference:
  `examples/tool-manager-demo/`. There's no new permission or capability, and no backup API to call.
- **Only files under `files/shared` are backed up**, so write them via `lightContext.fileShare`
  under the leaf's `path`. A Room database, DataStore, or anything else in `filesDir` is **not**
  backed up unless you export it there yourself.
- Files are picked by last-modified time, so a rewritten file must get a new mtime or it won't
  re-upload. Backups are append-only: deleting locally doesn't delete from the cloud. Subfolder
  paths are flattened in the cloud layout, so same-named files from different folders share a
  daily window folder.
- **Off by default for third-party tools**: the user must switch the tool on in Settings >
  Backups > Sources. Never assume `canBeBackedUp` means it's being backed up, and tell users where
  the switch is. There is no restore path in the SDK or docs yet, so don't promise one.
- Emulator test: `adb forward tcp:8090 tcp:8090` and `adb forward tcp:54449 tcp:54449`, then
  Settings > Backups > Provider, Sources, and Last Run > Run Backup Now. The server side
  (`sdk/server/.../backup/`, `com.thelightphone.backup`) is LightOS-only and not for tools.

### Notifications (new, SDK 0.2.4)
- `lightContext.notifications` → `LightNotifications` (`sdk/client/.../LightNotifications.kt`).
  `post(title, text)` shows a single notification for the tool. Calling it again replaces the
  previous one. `cancel()` clears it. There's one fixed channel and id, and the system info icon.
  You can't set an icon, action, or tap target.
- Declare `android.permission.POST_NOTIFICATIONS` in `lighttool.toml`, which was already
  allow-listed, and request it at runtime before posting. `post` is `@RequiresPermission`.
  LightOS now grants it by default (`LightSdkServer` default grantable set).
- While a notification is active, LightOS shows an asterisk beside the tool in the toolbox and
  on the standby screen.
- **Design ethos still applies:** no notifications meant to pull the user back. Only use this
  for something the user explicitly asked to be told about, like a timer they set or a
  download they started.

### Alerts (new, SDK 0.2.10)
- `lightContext.notifications.schedule(id, triggerAtMillis, title, text)` brings the tool forward at
  a set time, even when it's closed and after a reboot (an alarm, a timer, a medication dose). Same `id`
  replaces; `cancel(id)` drops it; `scheduledAlertIds` is a `StateFlow` of what's pending. Source:
  `sdk/client/.../LightNotifications.kt`, `LightAlertScheduler.kt`.
- Needs `capabilities = ["alerts"]` (`schedule` throws without it); it generates `USE_EXACT_ALARM`,
  `POST_NOTIFICATIONS` and `RECEIVE_BOOT_COMPLETED`. Still request `POST_NOTIFICATIONS` at runtime first,
  or the alert can't bring the tool forward. `canPostNotifications()` / `canScheduleExactAlerts()` check.
- Handle it in `override suspend fun onAlert(alert: LightAlert): Boolean` on your `@EntryPoint`:
  `true` drops it (the default), `false` keeps it so a reboot delivers it again until `cancel(id)`.
- **Always call `alert.dismiss()`** (or `cancel(id)`) when the user is done. Until then LightOS
  reopens the tool every time the screen turns off. The lint warning `LightSdkAlertNeverDismissed`
  catches a tool that never does.
- An alert is silent and doesn't vibrate by itself: play sound or vibrate yourself from `onAlert`.
- Needs a LightOS that supports tool alerts; older ones only show the notification.
- The design ethos applies double: only for a time the user set themselves.
- Worked reference: `examples/ui-demo/.../UiDemoAlertsScreen.kt`.

### Large heap (new, SDK 0.2.4)
- An optional `largeHeap = true` in the `[tool]` table of `lighttool.toml` makes the plugin
  emit `android:largeHeap="true"` on `<application>`. It defaults to false, and a non-boolean
  value fails the build (`LightToolMetadata.validateLargeHeap`, `ManifestGenerator.kt`). Only use
  it if the tool really holds big bitmaps or buffers.

### Files Light's build server requires (SDK 0.2.4 docs)
- `docs/repo/README.md` §Required files: the dashboard builder reads only `gradle.properties`
  (its `sdkVersion` picks the builder image), `tool/lighttool.toml`, `tool/build.gradle.kts` and
  `tool/src/main/`. Everything else is ignored and the tool is built against a pinned SDK, but
  you still need the rest to build locally. Don't delete these when trimming a repo.
- File types are allow-listed too (`builder/lightbuilder/allowlist.py`). Since 0.2.12 `.wav` and `.mp3` are
  allowed in `res/` and `assets/`, so a tool can bundle sounds. Other audio (`.ogg`, `.m4a`) is rejected.

### Images & video (new, SDK 0.2.6)
- `lightContext.media` → `LightMedia` (`sdk/client/.../LightMedia.kt`). Read-only access to the
  phone's photo/video library; no raw `MediaStore`/`ContentResolver` in the tool.
- `loadImages(limit = 100)` / `loadVideos(limit = 100)` → `Library<Item.Image|Item.Video>`
  (`items`, `truncated`). Each item has `id`, `name`, `sizeBytes`. **These two are plain
  (non-`suspend`) blocking queries**, so call them off the main thread (e.g. `withContext(Dispatchers.IO)`).
- `suspend decodeImage(item)` → `ImageBitmap?` (downsampled) for Compose `Image`;
  `@Composable Video(item, modifier, scale)` plays a video in-frame;
  `suspend readItem(item) { input -> … }` gives a raw `InputStream` that's only valid inside the
  block. It returns null if the file has been removed.
- Declare `android.permission.READ_MEDIA_IMAGES` and/or `READ_MEDIA_VIDEO` in `lighttool.toml`
  (newly allow-listed) and request them at runtime. LightOS grants them by default
  (`LightSdkServer` default grantable set). Docs: `sdk/client/README.md` §Images and video.

### Contacts (new, SDK 0.2.7)
- `lightContext.contacts` → `LightContacts` (`sdk/client/.../LightContacts.kt`). Read-only.
- `suspend load(limit = 100)` → `Directory(contacts: List<Contact(id, name)>, truncated)`. A
  negative `limit` returns all of them. `suspend loadDetails(id)` → `Details?` with `phones`,
  `emails`, `addresses`, `websites`, `events` (each `List<LabeledValue(label, value)>`), `organization`, `note`.
  Both run on `Dispatchers.IO` already.
- Declare `android.permission.READ_CONTACTS` (newly allow-listed) and request it at runtime.
  LightOS grants it by default. There's no write access and no way to dial from a tool yet (see Dialer).
  Worked reference: `examples/ui-demo/.../UiDemoContactsScreen.kt`.

### Haptics
- Two pieces: `LightVibrator` does the vibration — get it from the screen as
  `sealedActivity.vibrator` (SDK 0.2.0; it **replaced the deleted `LightHapticFeedback`**).
  `click()` is a 45ms one-shot tuned for the LP3's slow motor; `vibrate(duration)`,
  `vibrate(duration, VibrationAmplitude(0..255))`, and
  `vibrate(LightVibrationWaveform(durations, amplitudes), LightVibrationUsage.Touch|Alarm)`
  for patterns (`Alarm` vibrates with the screen off); `cancel()`. On motors without
  amplitude control it pulse-width-approximates strength. Source: `sdk/ui/.../LightVibrator.kt`.
  `LightHapticsManager` (sdk/client) exposes the user's **global** haptics preference
  (fetched from the LightOS server) via `rememberHapticsEnabled(): StateFlow<Boolean>`.
- Mostly automatic: `LightClickable` vibrates on tap already, gated by
  `enabled && hapticsEnabled(param) && userHapticsEnabled(global)`. So SDK clickables get
  haptics for free and honor the user's system-wide toggle — no wiring needed. Opt a
  specific control out with `hapticsEnabled = false`. Keep it subtle; it is not a
  re-engagement mechanic (see the design ethos above).

### Local storage (all provided via `lightContext`)
- Key/value: `lightContext.dataStore` (`DataStore<Preferences>`, androidx.datastore).
- Structured/relational: Room via `lightContext.buildDatabase(MyDb::class.java, "name")`
  — see `examples/authenticator/` for a working Room example. Since SDK 0.2.3 it takes an optional
  third `configure` lambda on the Room builder, e.g. `{ addMigrations(M1_2) }`.
- Files: `lightContext.filesDir`; share-to-LightOS via `lightContext.fileShare`
  (`sdk/client/.../LightFileShare.kt`, backed by `files/shared`). Binary-safe methods landed in SDK
  0.2.3: `readStream`, `writeBytes`, `writeStream`. Use these, not `write`, for binary data.
  `writeStream` goes through a hidden temp file and an atomic move, so a failed write leaves the
  old file intact and a backup never sees a half-written one.
  **Changed in SDK 0.1.2:** `fileShare.list()` now returns `List<LightFileShare.LightFile>`
  (`name`, `lastModified: Instant`, `isFile`) instead of `List<String>` — add `.map { it.name }`
  if you wanted names. The `getUri()` content authority also moved from
  `<pkg>.lightfiles` to `<pkg>.lightfileprovider`, and `LightFileProvider` itself moved out
  of the SDK into the `com.thelightphone.toolmanager` library.
- Background work: `androidx.work` wrapped as `LightWork` + `@LightJob`.
  **Changed in SDK 0.2.0:** `LightJobResult.Success(outputData, outputFilePath, message)` —
  the last two have no default, so pass `null` — and `LightJobResult.Error(reason, outputData)`
  now requires a `reason` string. Compile error if you used the old constructors.

### Text input & the LP3 keyboard
- **Use `editText(...)` for text entry** (new, SDK 0.2.9; Light asks every tool to use it). Call it
  from any screen, from the tap that starts the edit:
  `editText(title = "Name", text = name) { result -> if (result is LightTextEditResult.Submitted) … }`.
  Other results: `BottomBarItem(text, item)` and `Cancelled`. Options: `singleLine`,
  `autoCapitalize`, `password`, `submitLabel`/`submitIcon`, `leftBottomBarItem`/`rightBottomBarItem`,
  `showBackButton`. Pair it with `LightTextField`, the read-only field you tap. Source:
  `sdk/client/.../LightScreen.kt`, `textentry/LightEditText.kt`; docs: `sdk/client/README.md` §Text
  entry; examples: `examples/ui-demo/.../UiDemoTextInputScreen.kt`, `examples/weather/`.
- **Why:** Light is moving the keyboard into its own app that LightOS updates separately, so new
  languages and features reach every tool without a rebuild
  (https://github.com/orgs/lightphone/discussions/335). `editText` opens that app when LightOS says it
  exists, and otherwise shows the embedded keyboard on a screen of its own. A tool must be built on
  SDK 0.2.9+ to get this; Light asked for 0.2.14 or newer (email, Dec 2026). As of that email the
  keyboard app wasn't on phones yet. To test it on the emulator, install the Lp3Keyboard app from
  `lightphone/light-keyboard` next to your tool.
- **`autoCapitalize` is on by default** and capitalizes each sentence, first letter included. Pass
  `false` for anything where case matters: URLs, usernames, codes, search terms. `password = true`
  shows dots, is single line and never capitalizes.
- Coming back from the editor fires `willShow`/`onScreenShow` again, so a screen that refreshes there
  refreshes after every edit (the weather example skips that one refresh).
- `LightTextInputEditor` still works and also opens the keyboard app when there is one. Use it
  directly only if the editor must live inside your own layout. Then each editor **must** be its own
  `LightScreen` (owning its own ViewModelStore), and give each a distinct `editorKey` if you set one: the
  keyboard view model is cached by it, so a shared key leaves later editors unresponsive. A
  `LightBarButton.Icon` (a painter) in the bottom bar forces the embedded keyboard, in `editText` too;
  use `Text` or `LightIcon`.
- `lightContext.textEntry` (`LightTextEntry`) is the low-level route (own buttons, large text as a
  file). It has no fallback: it throws `ActivityNotFoundException` when there's no keyboard app.
- SDK 0.2.0 UI additions: `LightText(strikethrough = true)` (combines with `underline`), and
  `LightTextField(labelModifier = …, underlineStyleOverrides = LightTextFieldUnderlineStyle(
  widthFraction, thickness, color))` — any `null` falls back to the SDK default.
- SDK 0.2.3 UI: `LightText` gained `lineHeight`. `LightBarButton.Text`/`Icon`/`LightIcon`
  gained `enabled` (default `true`); only `Text` visibly dims when disabled, so an icon button
  stops responding but looks unchanged.
- **`LightText(monospace = true)` no longer switches font** (on SDK main after the `v0.2.3` tag, commit `698a965`): it keeps the normal
  typeface and enables tabular figures (`tnum`), so digits line up but letters are proportional.
- **The dictation (voice) key is now hidden by default** (SDK 0.1.2) — the LP3 keyboard
  didn't support it as of v0.0.19 (still off by default in SDK 0.4.7). `defaultKeyboardOptions()` sets `displayVoice = false`,
  and `rememberKeyboardOptions(allowDictationKey = true)` is the opt-in. Don't offer
  dictation in your UI copy unless you've checked it actually works.

### Build & sideload
- **Java: the build needs JDK 17**, and a bare `./gradlew` may not find one. Two failure
  modes seen on macOS: no `java` on PATH at all ("Unable to locate a Java Runtime"), or a
  JDK that's too new — Android Studio's bundled JBR fails with *"Cannot find a Java
  installation … matching {languageVersion=17}"* because the plugin's toolchain pins 17.
  Fix by pointing `JAVA_HOME` at a real 17, e.g.
  `export JAVA_HOME=/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home`
  (`brew install openjdk@17` if missing). Neither error means the sync or the code is broken.
- Credentials: `gpr.user`/`gpr.key` in `local.properties` (or env `GITHUB_ACTOR`/`GITHUB_TOKEN`)
  are only read by the publishing block in `build.gradle.kts`. As of SDK 0.2.3,
  `settings.gradle.kts` resolves dependencies from Google, Maven Central and **JitPack** (the LP3
  keyboard), with no GitHub Packages repo listed, so a normal build shouldn't need a token.
  Re-check this if a dependency 401s.
- Build APK: `./gradlew :tool:assembleDebug` → `tool/build/outputs/apk/debug/tool-debug.apk`.
  `/create-apk` does this as a phone build and saves a copy named
  `<toolName>-<versionName>-<commit>.apk` (`-dirty-<time>` added for uncommitted work) in `.context/apk/` and/or `~/Downloads`. It asks
  which (one or both, and/or installed on the phone over adb, see "Installing on the phone over
  USB" below) before it builds, and whether to build again after every commit in the session.
- Validate: `./gradlew check` (runs the plugin's dependency/source guardrails). Since
  SDK 0.1.2 any module's `check` also runs the **plugin's own** test suite via the included
  build (`build.gradle.kts` `dependsOn(gradle.includedBuild("plugin").task(":check"))`), so
  a `:tool:check` failure can now come from the plugin's unit tests, not your code.
- Sideload to the emulator: build with `-DlightSdk.allowAltServerPackage=true` and the
  emulator `serverPackage` (see "Where the tool code goes"), then
  `adb install -r tool/build/outputs/apk/debug/tool-debug.apk`.
- **Submitting to Light's Tool Library** (live as of SDK 0.2.0, per upstream README). Run
  `/review-tool` first, which checks everything below. The
  repo must be public on GitHub and follow `TOOL_GUIDELINES.md` (open source, no ads, no
  tracking/analytics, no infinite feeds, Light design). On https://dashboard.thelightphone.com
  enable Settings → Account → Developer Account, then Manage Custom Tools → Submit New Tool,
  then "submit build" with a git ref. Light's builder (`builder/README.md`) compiles it behind a
  per-job Maven proxy, unsigned, with `serverPackage = "com.lightos"` enforced (it never
  passes the emulator opt-in) and `-DlightSdk.abiFilters=arm64-v8a`, then signs it per tool. Each build needs a
  higher `versionCode` than the last. Questions: tools@thelightphone.com. Signing/trust
  design: `docs/tool_signing/`. The signer/trust-bundle code (`signer/`, `sdk/trust`) is
  Light-side infrastructure — nothing for a tool to call.
- **Installing on the phone over USB (adb) works** (found 2026-11-18 on a retail LP3): turn on
  Android developer options and USB debugging on the phone, plug it in, accept the "Allow USB
  debugging?" prompt, and it shows in `adb devices -l` as `model:LightPhoneIII device:TLP301`.
  Then `adb -s <serial> install -r <apk>` with a normal phone build (`serverPackage =
  "com.lightos"`, no emulator flag). `/create-apk` does this when you pick "Phone (USB)".
  - Local debug builds are all signed with the SDK's dev key in the repo (`sdk/keys/lightsdk-dev.jks`,
    `tool/build.gradle.kts` `lightsdkDev`), the same on every Mac. If the phone already has the
    tool signed with another key (a build from Light's dashboard), `install -r` fails with
    `INSTALL_FAILED_UPDATE_INCOMPATIBLE`, and the only way past it is `adb uninstall <id>`, which
    **deletes the tool's data on the phone**. Ask before doing it.
  - A debug build is debuggable, so `adb exec-out run-as <id> cat files/…` reads the tool's
    private files without root, e.g. to copy a tool's own log files off the phone.
  - The emulator also shows in `adb devices` (`emulator-5554`). A phone build doesn't talk to
    the emulator's LightOS, so never send a phone build there; pass `-s <serial>` every time.
- **The Tool Manager route to real LP3 hardware shipped in LightOS 610** (per
  `docs/sideloading/README.md`; not tried here yet). It's a web UI served by the phone that accepts
  an APK upload and installs it. Older LightOS can't do it; adb (above) works either way.
  - On a real phone it runs **over the USB cable**, not WiFi: Settings > Developer > Tool Manager,
    open the `.local` URL it shows in the computer's browser, and type the pairing code (it changes
    every 30 seconds).
  - It also needs developer mode enabled for the phone on
    https://dashboard.thelightphone.com, and the SHA-256 fingerprint of your signing key
    uploaded into the Tool Manager's `Developer Keys` browser. Uploading a key marks
    anything signed with it as trusted on that device — only your own keys.
  - Once set up, `./gradlew :tool:uploadTool -Pdevice.ip=<ip> -Pdevice.token=<hex key>`
    assembles the debug APK, pushes it, and waits for the device to confirm the install
    (`device.port` defaults to 54449, `device.timeoutSeconds` to 60). Requests are
    HMAC-signed, so `device.token` must be a 64-char hex string (`openssl rand -hex 32`)
    that you uploaded to the Tool Manager's `Authentication` browser first — not a password.
    Against the emulator, `adb forward tcp:54449 tcp:54449` first and keep the default IP.
- **Tool trust** (SDK 0.3.0, enforced by LightOS, nothing for a tool to call): the phone's Allowed
  Tools setting decides what may install. Light can approve a tool (every Light-built build with the
  same id and signing key counts, since 0.4.0) or purge one by id, which uninstalls it. An
  installed tool that stays unchanged keeps working if approval lapses, but an *update* is checked
  again. If `callRemoteServiceMethod` returns errors for everything, suspect this setting. In the
  emulator it's off unless you turn on "Enable tool trust". Docs: `docs/tool_signing/install_policy.md`.
- Full-fidelity testing (permissions, service binding) runs on the LightOS emulator set
  up as a system app — see `docs/system_app/`.
- **The emulator is shared, so it has a queue.** Every `lightos-*` workspace drives the same
  emulator (`emulator-5554`), and two sessions at once tap into each other's tests. Two hooks
  in `.claude/settings.json` run `.claude/scripts/emulator-queue` so this sorts itself out:
  - A Bash command that drives the emulator (`adb …` other than `adb devices`/`version`, or
    `gradlew` `install*`/`uploadTool`/`connected*`, abbreviations like `iD` included) takes it if
    it's free. If another workspace has it, the command is refused with your place in the queue.
    Then run `.claude/scripts/emulator-queue wait` with `run_in_background: true`, do other work,
    and retry when it exits. It gives up after 25 minutes (background commands are stopped at 30);
    run it again within 3 minutes to keep your place. Don't get around the queue with another
    route to the emulator. Text in quotes or heredocs (commit messages, PR bodies) doesn't count.
  - The emulator is given back when your turn ends, or once your background emulator commands
    finish if any are still running. To keep it longer, e.g. while the user tests by hand, run
    `emulator-queue hold [minutes]` (default 30) and `emulator-queue release` after.
  - `emulator-queue status` shows who has it and who's waiting. `clear` empties a stuck queue.
    Any tool call keeps your turn alive. A holder with no tool calls for 15 minutes and nothing
    running on the emulator is dropped, so a crashed session can't block the rest.
  - The owner is the workspace the script lives in, so every session in one workspace counts as
    one. State lives in `~/.cache/lightos-emulator-queue/`, shared by every repo that has the script.
  - adb aimed at a real phone (`adb -d`, or `-s`/`ANDROID_SERIAL` with a non-emulator serial) isn't
    queued.
  - Once it's yours, reinstall your build first: another workspace of the same tool installs the
    same package (use `adb install -r -d` if its `versionCode` is higher). Only touch your own
    package, and don't `logcat -c` (filter by `--pid` or `-T` instead).
  - It only sees Claude's tool calls. A person in a terminal, or a Conductor Run script, isn't
    queued; run `emulator-queue hold` first if that matters.

## Staying current with the SDK
- Two independent, self-contained sync commands keep a repo current. Each one adds its
  own git remote if it's missing (remotes live in `.git/config` and are never cloned),
  fetches, then does the safe branch-first merge — neither assumes the other has run:
  - `/sync-sdk` — pulls the Light SDK from `lightphone/light-sdk` (remote:
    `upstream`). Use it in the template *or* straight in a tool repo (sdk → tool).
    Renamed from `/sync-upstream` (Sep 2026) — same command, clearer name. If your repo
    still has `.claude/commands/sync-upstream.md` after a `/sync-template`, delete it so
    only one copy remains.
  - `/sync-template` — pulls this tool template from `elwindewitte/lightos-tool`
    (remote: `template`). Use it in a tool repo to pick up template-level changes,
    including newer versions of the sync skills themselves (template → tool).
- The order is flexible: sdk → template → tool, or sdk → tool directly. Sync whichever
  source you need, whenever; the two commands don't depend on each other.
- Open PRs with `/create-pr` (`.claude/commands/create-pr.md`). It runs `/code-review` first,
  explains what it found in plain words, and lists options as text (recommended first) before
  opening anything. Before the review it checks the version, and moves the branch's changes to the
  next version if the current one already shipped, with `versionName` and `versionCode` raised to
  match. The PR that ships a version starts its title with it (`0.2.0: Departure board`), and
  merging it is the release (see "Our GitHub workflows"), so earlier PRs of a multi-PR milestone go
  without the prefix. If that release was missed, `/create-pr` catches it and offers to run it.
- Before submitting to the Tool Library, run `/review-tool` (`.claude/commands/review-tool.md`).
  It runs Light's builder file rules, `:tool:check`, the `lighttool.toml` rules and
  `TOOL_GUIDELINES.md`, and prints one `✓ Pass` / `✗ Fail` checklist with next steps. It
  changes nothing until you pick an option.
- A sync moves *code*, never GitHub settings — so improving these skills in the template
  propagates via `/sync-template`, but each repo still needs two settings made once: "Switch
  off Light's workflows" and "Merge commits only" (both below).
- `README.md` is intentionally yours, not upstream's; keep your build/setup notes here
  in CLAUDE.md so a sync rarely conflicts. Re-verify every "from SDK source" fact above
  after a sync, since file paths and APIs shift.
- **Known post-sync gotchas** (things that can turn a green build red after a sync):
  - **Icons.** The Aug-2026 SDK deleted all `ic_*_black` drawables and renamed the toggle
    icons (`ic_toggle_on_white` → `ic_toggle_state_off_white`, and the on/off pair
    swapped). A tool referencing a deleted/renamed drawable **by name** breaks — go
    through the `LightIcons` API instead of raw drawable ids.
  - **Semver `versionName`.** Enforcement landed in the same window; a non-semver
    `versionName` (e.g. `"1.0"`) now fails `./gradlew check`. Bump it to `major.minor.patch`.
  - **`fileShare.list()` return type changed** in SDK 0.1.2, from `List<String>` to
    `List<LightFileShare.LightFile>`. This is a *compile* error, so `check` catches it —
    fix with `.map { it.name }` or use the richer object. If you hardcoded the file-share
    content URI authority anywhere, it also moved to `<pkg>.lightfileprovider`.
  - **The dictation key vanished** in SDK 0.1.2 — `displayVoice` now defaults to false
    because the LP3 keyboard can't do dictation. Nothing breaks, but any UI copy promising
    voice input is now a lie. Opt back in with `rememberKeyboardOptions(allowDictationKey = true)`.
  - **`check` now also runs the plugin's tests** (SDK 0.1.2, via the included build). A red
    `:tool:check` is no longer proof that *your* code is wrong — read which task failed.
  - **Silent UI-default changes.** SDK 0.1.1 changed `LightBottomBar`'s default
    `topPadding` from 1 grid unit to `0.dp` (and `LightTextInputEditor` dropped its
    explicit `topPadding = 0.dp` override). This compiles fine and only shows up as a
    shifted layout — so `./gradlew check` will not catch it. After a sync, eyeball any
    screen using SDK chrome on the emulator; pass `topPadding` explicitly to pin spacing.
  - **`gh pr create` picking the wrong base repo.** With an `upstream` remote present, `gh`
    treats this repo as a fork and tries to open the PR against `lightphone/light-sdk`
    ("No commits between lightphone:main and …"). Always pass the repo and branch
    explicitly: `gh pr create --repo <me>/<my-repo> --base main --head <branch>`. Take
    `<me>/<my-repo>` from `git remote get-url origin`, not `gh repo view`: that uses the same
    guess and can answer `lightphone/light-sdk`. `/create-pr`, `/sync-sdk` and
    `/sync-template` all follow this rule, so fix it here first.
  - **`serverPackage` must be `com.lightos`** (SDK 0.2.0). The sync rewrites the template's
    `tool/lighttool.toml` to `com.lightos`, so an emulator build that used to "just work"
    now either fails (if you kept the emulator package) or silently can't reach the
    emulator's LightOS (if you took `com.lightos`). Fix: emulator package +
    `-DlightSdk.allowAltServerPackage=true`.
  - **Dynamic dependency versions are banned** (SDK 0.2.0): `+`, ranges, `latest.*`,
    `-SNAPSHOT` fail `check`. Pin exact versions.
  - **Audio API break** (SDK 0.2.0): `newPlayer(usage, playback)` → `newPlayer(LightPlayerSpec(...))`;
    `skipForward()`/`skipBack()` removed. **Jobs:** `LightJobResult.Success`/`Error` gained
    required params. **Haptics:** `LightHapticFeedback` deleted → `sealedActivity.vibrator`.
    All compile errors, so `check` catches them.
  - **Scanner rename** (Oct 2026): `sdk/ui`'s `LightQrCodeScanner` became `LightCodeScanner`.
    The client-side `LightQrCodeScanner(...)` wrapper kept its name and old signature, so
    tools calling the wrapper are unaffected. Only a direct import of
    `com.thelightphone.sdk.ui.LightQrCodeScanner` breaks (a compile error). If you set
    `formats` to non-QR codes, also pass `onScannedBarcode`. Otherwise those scans are
    dropped without any error.
  - **Monospace text changed** (after the `v0.2.3` tag): `LightText(monospace = true)` no longer uses a
    monospace font, only tabular digits. It compiles fine, so `check` won't catch it. Any layout
    relying on letters lining up (ASCII tables, codes) needs another look on the emulator.
  - **SDK release workflows come along with the sync** (SDK 0.2.4): `.github/workflows/release.yml`
    and `release-preview.yml` (plus `.github/scripts/`) are Light's auto-release machinery. They
    have no repo guard, so in a tool repo `release.yml` runs on pushes to `main` that touch
    `tool/**`, `gradle.properties` and similar paths, then fails for lack of
    `RELEASE_APP_*` secrets. This is a red ❌, not a broken build. Switch them
    off in GitHub's settings rather than deleting them, as a sync brings them back (see "Switch
    off Light's workflows").
  - **Speech lock-screen controls changed** (SDK 0.2.3): a `Speech` player now shows ±15s and
    hides previous/next from external controllers. This is a silent behavior change too.
  - **Parameters inserted mid-list** (SDK 0.2.3): `LightBarButton.Text` gained `enabled` before
    `onClick`, and `LightText` gained `lineHeight` before `color`. Named arguments and trailing
    lambdas are fine; positional calls get a compile error, so `check` catches them.
  - **`initialCaps` is gone** (SDK 0.2.9): `LightTextInputEditor(initialCaps = …)` became
    `autoCapitalize`, a compile error, so `check` catches it. **The silent half:** the default went from
    off to *on*, for every sentence. An editor that never set it now capitalizes, which breaks
    URLs, usernames and codes. Check every text field after this sync, and move it to `editText`.
  - **Headphones unplugged now pauses** `Music` and `Speech` playback (SDK 0.2.14) instead of moving to
    the speaker. `Alarm` and `VoiceCall` don't pause. A silent behavior change.
  - **Rotation, font-size and theme changes no longer restart the tool** (SDK 0.4.6): the generated
    activity handles config changes itself. A tool that relied on being recreated won't be. A
    `remember` or `pointerInput(Unit)` that captured a size needs that size as its key.
  - **SDK modules `:sdk:digest`, `:sdk:trust-apksig`, `:sdk:trust-android-validation` are new** (0.3.0),
    listed in `settings.gradle.kts`. Take upstream's version of that file if it conflicts.
  - **Squash-merged sync PRs make the next sync conflict.** A squash merge copies the SDK
    changes into `main` without the upstream history, so the next `/sync-sdk` replays them and
    conflicts wherever upstream later touched the same lines (`gradle.properties` `sdkVersion`,
    `LightActivity.kt`, `sdk/client/README.md` in the Nov-2026 sync). For SDK files, take
    upstream's side (`git checkout --theirs <file>`) and keep ours for README.md. **Merge sync PRs
    with a merge commit, not "Squash and merge"**, so this doesn't repeat. Better still, set the
    repo to merge commits only so GitHub refuses a squash (see "Merge commits only"). Conductor's
    Merge button squashes.
  - **Reserved tool-id warning** (SDK 0.2.5): the sync renamed the template id to
    `com.example.mytool`. If your tool still uses `com.thelightphone.*` / `*.lightphone.*`, the
    build warns, and the dashboard and build server reject it. Rename before registering.
  - **Template README conflicts every time upstream edits its README.** Keep ours
    (`git checkout --ours README.md`) after reading what they added. `.gitignore` also
    conflicts when both sides append at the end — keep both blocks.
  - After any sync, run `./gradlew :tool:check` before trusting it, then confirm on the
    LightOS emulator — a green `check` proves it builds, not that it runs.

## Our GitHub workflows
Merging a PR whose title starts with `X.Y.Z:` **is** the release of that version. It makes no GitHub
release or APK, and submits nothing to Light. Ours are the `tool-*.yml` files in `.github/workflows/`:
- **`tool-release.yml`** tags the merge commit `<tool>-vX.Y.Z` (e.g.
  `driving-v0.2.0`; the prefix keeps it apart from the SDK's `vX.Y.Z` tags) and commits the date in
  `CHANGELOG.md` to `main`, in one push. If the title, `versionName` and top changelog heading
  disagree, it fails and changes nothing. Missed one:
  `gh workflow run tool-release.yml --repo <owner>/<repo> -f pr=<number>`; running it twice is harmless,
  and it works even if workflow files on `main` have changed since that merge (tested 2026-12-21).
- **`tool-version.yml`** fails a PR that changes the app in a version that already
  shipped (tagged, or dated in `main`'s changelog), has a title that almost starts with a version
  (`v0.2.0: …`, `0.2.0 - …`), lowers the version, doesn't raise `versionCode`, or leaves `serverPackage` on the
  emulator's. It reads the title when it runs, so re-run it after fixing a title. Two parallel PRs
  can still claim one version, as it doesn't rerun when another PR merges; the second merge then
  fails in `tool-release.yml`. While `main` still has the template's id (`com.example.mytool`), a new
  tool may start below the template's 1.0.0.
- **`tool-check.yml`** runs the full `./gradlew check`. In a **private** repo, where Actions minutes
  are limited, only on PRs that touch SDK or build files; other PRs rely on the `:tool:check` that
  `/create-pr` runs. In a **public** repo, where Actions is free, on every PR. It switches over by
  itself when the repo goes public (`tool-check-public.yml` does that part). Each PR therefore shows
  a skipped check, which is normal and costs nothing. By hand:
  `gh workflow run tool-check.yml --repo <owner>/<repo> --ref <branch>`.
- The release and version scripts and their tests are in `.github/tool/` (`bash .github/tool/test.sh`).

### Switch off Light's workflows (one-time setup per repo)
Light's `pr-check.yml`, `release.yml` and `release-preview.yml` come with every SDK sync, so don't edit
or delete them. They check SDK PRs a second time and try to release the SDK. Switch them off in GitHub:
```
for f in pr-check.yml release.yml release-preview.yml; do gh workflow disable "$f" --repo <owner>/<repo>; done
```
- Run it once `tool-check.yml` is on `main`, or the repo has no Gradle check in the meantime. An
  error for a file the repo doesn't have yet is harmless; run it again after the sync that brings it.
- Check with `gh workflow list --all --repo <owner>/<repo>`: those three say `disabled_manually`.
- It's a GitHub setting, not part of git: a sync doesn't undo it, but a new repo starts without it.

## CI / GitHub Actions secrets
- None needed: the workflows a tool uses run on GitHub's built-in token, and dependencies come from
  Google, Maven Central and JitPack. `GH_CI_USER` / `GH_CI_TOKEN` were for an older `pr-check.yml`;
  a repo that still has them can delete them once it has synced past that version.

## Merge commits only (one-time setup per repo)
- Every tool repo syncs from Light's SDK (`/sync-sdk`) and from this template (`/sync-template`).
  Those syncs only work while `main` keeps the SDK's and template's history, and **"Squash and
  merge" throws that history away**, so the next sync conflicts (see "Squash-merged sync PRs" under
  "Known post-sync gotchas"). So every PR into `main` is merged with **"Create a merge commit"**,
  sync PR or not.
- **Make GitHub enforce it**: allow only merge commits in the repo, so a squash can't happen by
  accident: `gh api -X PATCH repos/<owner>/<repo> -F allow_merge_commit=true -F allow_squash_merge=false -F allow_rebase_merge=false`
  (or Settings > General > Pull Requests on GitHub). Check with
  `gh api repos/<owner>/<repo> --jq '{allow_merge_commit, allow_squash_merge, allow_rebase_merge}'`.
- **Like switching off Light's workflows, this is a GitHub setting, not part of git**: it never travels through
  "Use this template", a clone or a sync. Every new repo starts allowing all three and needs it set
  once (step 1 of "Starting a new tool" below).
- **Conductor's Merge button squashes** (its tooltip says "Squash and merge"), and it has no
  setting to change that. In a repo set to merge commits only, GitHub refuses the squash. Merge on
  GitHub with "Create a merge commit" instead. `elwindewitte`'s `lightos-*` repos were all set to
  merge commits only on 2026-11-17.

## Starting a new tool from this template
Every tool starts with a **milestone 0: plan** PR and no code, with its docs in the same
shape as `elwindewitte/lightos-transit`. The blanks are already at their final paths. Fill in
every `<placeholder>` and delete the `<!-- hints -->`:
- `README.md` — what the tool does, features, status, build, license. Delete the template
  note at the top.
- `CHANGELOG.md` — New / Improved / Fixed per version.
- `product/SPEC.md` (screens, for design), `ARCHITECTURE.md` (how it's built, risks),
  `DECISIONS.md` (D-numbered: chosen, why, catch, rejected), `ROADMAP.md` (milestone N ships
  as `0.N.0`; the last milestone is daily use, then 1.0.0).
- The "What this is" section at the top of this file, replaced with the blank below.

These files are the tool's own from then on. `/sync-template` always keeps the tool's
versions of them. When the template changes their *format*, it shows what changed and asks
whether to bring the tool's docs up to date. It never overwrites them.

Then:
1. Create the repo private from this template (`gh repo create <me>/lightos-<tool> --private
   --template elwindewitte/lightos-tool`). Don't clone it into `~/conductor/repos/`; that folder
   is Conductor's. Add the repo to Conductor and work in its workspace. Set it to merge commits
   only straight away (`gh api -X PATCH repos/<me>/lightos-<tool> -F allow_merge_commit=true -F
   allow_squash_merge=false -F allow_rebase_merge=false`, see "Merge commits only"), and switch
   off Light's workflows (`for f in pr-check.yml release.yml release-preview.yml; do gh workflow
   disable "$f" --repo <me>/lightos-<tool>; done`, see "Switch off Light's workflows").
2. Set `id` to `io.github.<username>.<toolname>` (the convention, see "Where the tool code goes"), `label`, and `versionName = "0.0.1"` in
   `tool/lighttool.toml`. Add permissions and capabilities in milestone 1, when the code needs them.
3. In milestone 1, rename `tool/src/main/kotlin/com/thelightphone/sample/` to your own package
   and gut the placeholder screens.
4. Build the dev loop on the emulator (`docs/system_app/`), then check on the phone.

### Blank "What this is" section
Replace the title and "What this is" section at the top of this file with this:

````markdown
## What this is
**<Tool name>** is <what it is, in one sentence> for the Light Phone III. It is built on the
Light SDK (a fork of `lightphone/light-sdk`, via the `elwindewitte/lightos-tool` template).
<Where its data comes from, and what it does *not* need: keys, accounts, a server.>

**Its one job:** <one sentence>.

**In v1:** <everything 1.0 will do, as one comma-separated sentence or two>.

**Explicitly out of v1:** <what it won't do, and where the reason lives, e.g. DECISIONS D1>.
Ask before adding anything beyond this scope.

**Status:** milestone <N> (<name>) (`product/ROADMAP.md`). The tool lives in
`tool/src/main/kotlin/io/github/elwindewitte/<tool>/` (id `io.github.elwindewitte.<tool>`).
<What's built so far, in a sentence or two. Update at the end of every milestone.>

<!-- Optional: **Testing on the emulator** (things that cost time once) — add a bullet for
every emulator trick or trap you hit, so the next session doesn't hit it again. -->

**Read these before building** (they are the source of truth for the product):
- `product/SPEC.md` — screens, flows and the visual language (for design).
- `product/ARCHITECTURE.md` — <data sources, storage, the SDK pieces used>, open risks.
- `product/ROADMAP.md` — milestones.
- `CHANGELOG.md` — what is new, improved and fixed per version. Add a line for every
  user-visible change, under the unreleased version.
- **Versions.** Until 1.0.0, every milestone is its own version: milestone N ships as
  `0.N.0`. When a milestone starts, bump `versionName` to the next minor version and
  `versionCode` by one in `tool/lighttool.toml`, and open a `## 0.N.0 — unreleased` section at
  the top of `CHANGELOG.md`. Date it with the day (UTC) the PR that ships it is merged, and start that PR's title with
  the version (`0.2.0: …`); merging it dates and tags the version (`tool-release.yml`). If that fails,
  `/create-pr` catches it on the next PR. Anything shipped between
  milestones is a `0.N.x` patch. **1.0.0 is the MVP**: the daily-use milestone done, no new
  features in it. From 1.0.0 on, plain semver. `versionCode` must rise with every build, never repeat.
- `product/DECISIONS.md` — what was decided, why, and what was rejected. Don't re-argue
  a decision there without new facts; update the log if one changes.
````
