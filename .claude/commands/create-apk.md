---
description: Build the tool's APK (finished or work in progress) as [toolName]-[version]-[commit].apk in .context/apk or ~/Downloads, optionally install it on the phone over adb, optionally after every commit in this session
---

Build an APK of this tool and give it a clear name. It may be a finished milestone or work in
progress. Either way it gets the same name format and the same steps. If I ask for it, also
install it on a Light Phone III plugged in over USB, with Android developer mode on.

## 0. Arguments

The argument passed to this command is: `$ARGUMENTS`

- If it's `off`: turn auto-build off for this session (see "Auto-build after each commit"),
  confirm it in one line, and stop. Don't ask anything and don't build.
- Anything else, or nothing: carry on with step 1.

## 1. Ask first, before anything else

If auto-build is already on in this session, skip the questions, reuse the places I picked
then, and build right away. Otherwise, before reading files, running git or starting Gradle, ask
me with **one** `AskUserQuestion` call holding two questions:

1. "Where should the APK go?" (`multiSelect: true`, so I can pick more than one)
   - `.context/apk`: "In this worktree's .context/apk folder (kept out of git)"
   - `~/Downloads`: "In my Downloads folder"
   - `Phone (USB)`: "Install it on the Light Phone over adb. Needs it plugged in, with developer mode and USB debugging on"
2. "Build a new APK after every commit in this session?"
   - `No, just this once`
   - `Yes, after every commit`

Wait for the answer. Don't ask anything else here. The rest runs without stopping, except for
the few questions step 5 lists (which phone, and before an uninstall or a downgrade). Those
always get asked, because skipping them could delete data on the phone.

If I picked `Phone (USB)` without a folder, still keep a copy in `.context/apk`: the install
needs a file, and a failed install should leave the APK somewhere I can find it. If I picked
nothing at all (or only typed something that isn't a place), use `.context/apk` and say so in
the report.

## 2. Work out the name

The file name is `<toolName>-<versionName>-<commit>.apk`:

- **toolName**: the `id` in `tool/lighttool.toml`, text after the last `.`
  (`io.github.elwindewitte.transit` → `transit`).
- **versionName**: `versionName` in `tool/lighttool.toml` (e.g. `0.2.0`).
- **commit**: `git rev-parse --short HEAD`. If `git status --porcelain --untracked-files=no`
  shows any changes to tracked files, add `-dirty-<YYYYMMDD-HHMM>` (local time, e.g.
  `a1b2c3d-dirty-20261117-0918`). A WIP build is then never taken for that exact commit, and two
  WIP builds at the same commit don't overwrite each other. Untracked files don't count.

Read values only from active lines, not comments: match `^id *=`, `^versionName *=` and
`^serverPackage *=` (the toml has a commented-out `# serverPackage = …` emulator line, so ignore
lines starting with `#`). `serverPackage` should be `com.lightos`, the phone build. If it isn't,
still build, but remember the actual value for the report. In that case also drop `Phone (USB)`
for this run, because that APK can't reach LightOS on the phone. If the phone was the only
place I picked, don't build at all: say why and stop.

## 3. Build

Run from the repo root:

```bash
./gradlew :tool:assembleDebug
```

Don't add the `-DlightSdk.allowAltServerPackage` flag.

If it fails because Java can't be found, or with *"Cannot find a Java installation … matching
{languageVersion=17}"*, retry once with JDK 17. Find it in this order and use the first that
exists:

1. `/usr/libexec/java_home -v 17` (finds any installed JDK 17 on macOS)
2. `/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home` (Homebrew, Apple Silicon)
3. `/usr/local/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home` (Homebrew, Intel)

```bash
JAVA_HOME="<that path>" ./gradlew :tool:assembleDebug
```

If none exists, tell me to run `brew install openjdk@17`. If the build still fails, stop and
explain the relevant error lines in plain language. Don't edit any code or config to make it build.

## 4. Copy and rename

Source: `tool/build/outputs/apk/debug/tool-debug.apk`.

Destination folder:
- `.context/apk`: `$(git rev-parse --show-toplevel)/.context/apk`, created with `mkdir -p`.
  After copying, check `git check-ignore -q <the new apk>`. If it isn't ignored, warn me that the
  APK could get committed, and suggest adding `.context/` to `.gitignore`. Don't change `.gitignore`
  yourself.
- `~/Downloads`: `$HOME/Downloads`.

Copy (don't move) the APK to each folder I picked, under the new name. If a file with that name is already there
(a clean rebuild of the same commit), overwrite it and tell me you did.

## 5. Install on the phone (only if I picked `Phone (USB)`)

Skip this step entirely otherwise. A failed install never undoes the build: the APK stays in
the folder from step 4, and the report says why it wasn't installed.

**Find adb.** Use `adb` if it's on `PATH`, else `$ANDROID_HOME/platform-tools/adb`, else
`~/Library/Android/sdk/platform-tools/adb`. If none exists, say that the Android SDK
platform-tools are missing (`brew install android-platform-tools` or Android Studio's SDK
Manager) and skip the install.

**Find the phone.** Run `adb devices -l`:
- The phone is a `device` line with `model:LightPhoneIII` or `device:TLP301`. The emulator is
  `emulator-<port>`; skip it. A plain phone build talks to `com.lightos`, which the emulator
  doesn't run, so this step never installs on the emulator (that build is in CLAUDE.md, "Sideload
  to the emulator"). Other Android devices that aren't a Light Phone: skip them too.
- A line that says `unauthorized` or `offline` has no `model:` yet, so it can't be told apart
  from other devices. If there's no ready phone but such a line exists (and it isn't
  `emulator-…`), assume it's the phone:
  - `unauthorized`: tell me to unlock the phone and accept the "Allow USB debugging?" prompt
    (ticking "Always allow from this computer"), then run `/create-apk` again. Skip the install.
  - `offline`: tell me to unplug and replug the cable. Skip the install.
- No phone at all: say "Phone not on adb", and that I should plug it in and check that both
  Android developer mode and USB debugging are on. Skip the install.
- More than one ready phone: ask me which serial with `AskUserQuestion`, and remember the answer
  for the rest of the session. Next time, use that serial without asking if it's still listed.

**Install:**

```bash
adb -s <serial> install -r <the copied APK from step 4>
```

`-r` replaces the installed build and keeps the tool's data. Then read the output:
- `Success`: confirm it with `adb -s <serial> shell pm list packages <id>` (the full `id` from
  `tool/lighttool.toml`). That matches any name containing `<id>`, so look for the exact line
  `package:<id>`. Then note the installed `versionName` from
  `adb -s <serial> shell dumpsys package <id> | grep -m1 versionName`.
- `INSTALL_FAILED_UPDATE_INCOMPATIBLE` (signatures don't match): the build on the phone was
  signed with another key. Local debug builds are all signed with the SDK's dev key that's in the
  repo (`sdk/keys/lightsdk-dev.jks`, set in `tool/build.gradle.kts`), so another Mac or worktree
  isn't the cause. It's usually a build from Light's dashboard, which Light signs with the tool's
  own key. Replacing it means uninstalling first, and **that deletes the tool's
  data on the phone** (anything not in a backup). Explain that in plain words and ask me with
  `AskUserQuestion`: `Keep the old build` (recommended, do nothing) or
  `Uninstall it, then install this one`. Only on the second: `adb -s <serial> uninstall <id>`,
  then the install again. Never uninstall without asking.
- `INSTALL_FAILED_VERSION_DOWNGRADE`: the phone has a higher `versionCode`. Say which one is
  installed, and ask: `Keep the newer build` (recommended) or `Install this older one anyway`.
  Only on the second, retry with `adb -s <serial> install -r -d …` (works because this is a
  debug build). If that still fails, treat it like the signature case above.
- `INSTALL_FAILED_INSUFFICIENT_STORAGE`, or anything else: quote the error line, explain it in
  plain language, and stop there. Don't try other flags.

Don't launch the tool, tap anything or change any setting on the phone. I open it myself from
the toolbox. Install is the only thing this step changes.

## 6. Report

Tell me, briefly:
- the full path of each copy of the APK, and its size;
- that it's a **debug** build, and who it's for: the **phone** if `serverPackage = com.lightos`.
  Otherwise give the actual value and warn that this APK won't talk to LightOS on a real phone.
  Don't claim it's a phone build in that case;
- if the name has `-dirty`: that it includes uncommitted changes;
- any "not ignored by git" warning from step 4;
- if I asked to install: whether it's on the phone (serial, `versionName`), or why it isn't;
- whether auto-build is on for this session.

## Auto-build after each commit

If I answered `Yes, after every commit`, auto-build is on for the rest of this session (this
conversation in this worktree). From then on:

- Every time **you** create a normal commit, run steps 2–6 straight after it without asking,
  to the places I picked (folders, and the phone if I picked it). Keep the report to one
  line: the path and "installed on the phone" (or why not), or the error if the build failed.
- In auto-build, a phone that isn't on adb (unplugged, `unauthorized`) is just "not installed"
  in that line, not a question. A signature or version mismatch still asks first, as in step 5.
- **Skip it** for merge commits, and for any commit made while `/sync-sdk`, `/sync-template` or
  another multi-commit flow is running. Instead, build once when that flow has finished, and only
  if it finished successfully. Never build on a half-merged tree.
- A failed auto-build doesn't undo or block the commit. Report it and carry on.
- It only follows commits you make. Commits I make myself in a terminal aren't seen. Running
  `/create-apk` again builds right away to the same places.
- If I say "stop installing" (or similar), keep building but stop installing. If I say
  "stop building APKs" (or similar), or run `/create-apk off`, turn it off and confirm.
  It also ends when the session ends. A new session asks again.
