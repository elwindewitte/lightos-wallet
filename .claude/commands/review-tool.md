---
description: Check whether this tool is ready for the Light Tool Library — one clean ✓ Pass / ✗ Fail list, then what to do next
---

Check whether this tool would get through a Light Tool Library submission: Light's build
server, the SDK rules, and `TOOL_GUIDELINES.md`. I want **one clean checklist** I can scan in
seconds, then plain-words next steps. Keep it short. Follow these steps in order.

**This is read-only until I pick an option in step 4.** Don't edit, commit or push anything
before that.

1. **Check where we are.** Run `git status`, `git branch --show-current`, `git fetch origin`
   and `git remote get-url origin`. Take `<owner>/<repo>` from that URL, **not** from
   `gh repo view` (it can wrongly answer `lightphone/light-sdk`; see "`gh pr create` picking
   the wrong base repo" in CLAUDE.md).
   - Read `tool/lighttool.toml`. If `id` is still `com.example.mytool`, say in one line at the
     top: "This looks like the template, not a tool yet." Then run the list anyway.
   - Light builds a **pushed commit**, not my working tree. Review the working tree, but check
     15 says whether the two differ.

2. **Run every check below.** Each one gets exactly one line in the report with one marker:
   - `✓ Pass` — checked, fine.
   - `✗ Fail` — checked, needs fixing.
   - `– Skipped` — couldn't run (say why: no Java 17, `gh` not logged in, …). A check that
     didn't run has **not** passed; never mark it Pass.
   - Checks 16–21 need judgement. Still give Pass or Fail, end the line with `(judgement)`,
     and base it on what you found in the code (keep the `file:line` for step 3).
   - Check 2 is your own convention, not a Light rule. End its line with `(house rule)`, so
     a Fail there never reads as "Light will reject this".

   **Metadata** — `tool/lighttool.toml` (rules: `plugin/.../LightToolMetadata.kt`,
   schema in `builder/README.md`)
   1. **Tool id is valid for Light.** A lowercase dotted Java package id with at least two
      parts (`LightToolPolicy.TOOL_ID_PATTERN`), not the template's `com.example.mytool`, and the
      second part isn't `lightphone`/`thelightphone` (`LightToolPolicy.isReservedToolId`). A Fail
      here means Light will reject the tool. Light also needs the id to be unique across the
      Tool Library, which only the dashboard can check, so say that in the line.
   2. **Tool id follows your convention (house rule).** Tools from this template use
      `io.github.<username>.<toolname>`: `<username>` is the GitHub owner from the origin URL,
      lowercased; `<toolname>` is the repo name with a leading `lightos-` removed, lowercased, and
      everything except `a-z0-9` dropped (`lightos-transit` → `transit`, `lightos-bus-times` →
      `bustimes`, so `io.github.elwindewitte.transit`). If the repo name doesn't start with
      `lightos-`, use the whole name the same way. The Kotlin package under
      `tool/src/main/kotlin/` matches it (`io/github/<username>/<toolname>/`). This is *not* a
      Light rule, so end the line with `(house rule)`. **Never suggest renaming an id that may
      already be published** (a tool tag exists, per check 5, or `CHANGELOG.md` dates a release): a new id
      is a different tool to Light, and users lose the old one. Then the fix is "keep the id",
      and only the Kotlin package may move. Before the first release, suggest the right id.
   3. **Label is set.** 1–50 printable characters, no `<` or `>`, and not the template's
      `Light SDK Tool`.
   4. **Version is valid.** `versionName` is `major.minor.patch`; `versionCode` is a positive
      integer.
   5. **versionCode went up.** Every build Light makes needs a higher `versionCode` than the
      last. **Ignore the SDK's own tags**: tool repos also carry Light's release tags (`v0.2.7`
      …) from the `upstream` remote. Use only this tool's tags, which `/create-pr` makes as
      `<tool>-vX.Y.Z` (`<tool>` = the last part of `id`), newest *version* first:
      `git tag --list '<tool>-v*' --merged HEAD --sort=-v:refname`. Don't sort by date: tags
      can be added later, out of order. If there are none, fall back to any older tool tag
      not in the SDK's history: `git tag --merged HEAD --no-merged upstream/main
      --sort=-creatordate` (no `upstream` remote: plain `git tag --merged HEAD
      --sort=-creatordate`), and drop anything shaped like an SDK tag (`vX.Y.Z`). Take the newest one that has a
      `tool/lighttool.toml` (`git show <tag>:tool/lighttool.toml`) and compare. With no tool
      tag, compare with `origin/main`. If HEAD *is* that commit or there's nothing to compare
      to, Pass with "(first release)" or "(same as main — bump before the next build)". Say in
      the line that only the dashboard knows the last versionCode Light actually built.
   6. **serverPackage is `com.lightos`.** The emulator package fails on Light's builder,
      which never passes the opt-in flag.
   7. **Every permission and capability is used.** For each entry in `permissions` and
      `capabilities`, find the code in `tool/src/main` that needs it (e.g. `INTERNET` →
      okhttp/ktor/URL calls; `NFC` → `DefaultLightNfc`; `RECORD_AUDIO` → `newRecorder`/
      `newCapture`; `ACCESS_FINE_LOCATION` → `GetCurrentLocation`/`RequestLocationUpdates`;
      `POST_NOTIFICATIONS` → `lightContext.notifications`; `detached-audio` →
      `LightAudioPlayback.Detached`). Anything declared but unused is a Fail: ask for only what
      the tool uses.

   **Build server** (`docs/repo/README.md` §Required files, `builder/lightbuilder/`)
   8. **Required files exist:** `gradle.properties` with an `sdkVersion` line,
      `tool/lighttool.toml`, `tool/build.gradle.kts`, `tool/src/main/`.
   9. **Builder's file rules pass.** Run Light's own extractor into a throwaway folder
      **outside the repo** (it copies files there; nothing in the repo changes, so check 15
      still sees a clean tree):
      ```sh
      out="$(mktemp -d)"
      (cd builder && python3 -I -c "
      import sys; sys.path.insert(0, '.')
      from pathlib import Path
      from lightbuilder.extract import extract, ExtractionError
      try:
          r = extract(Path('..'), Path(sys.argv[1]) / 'tool', tool_subpath='tool')
          print('OK', len(r.files_copied), 'files', r.bytes_copied, 'bytes')
      except ExtractionError as e:
          print('FAIL', e)
      " "$out")
      rm -rf "$out"
      ```
      `OK` = Pass. `FAIL <reason>` = Fail with that reason. It enforces file extensions,
      symlinks, `META-INF`, size and file-count caps, and the banned patterns in
      `tool/build.gradle.kts`. If the script itself errors (an import or Python problem), check
      the same rules by hand from `builder/lightbuilder/allowlist.py` and say you did. Also
      list the folders in `tool/src/main/`: the builder only copies `kotlin/`, `java/`, `res/`
      and `assets/`, and **silently leaves out** anything else (`resources/`, `proto/`, …).
      Any other folder there is a Fail, named in the line, because Light would build without it.
   10. **No hand-made manifest or ids.** No `AndroidManifest.xml` under `tool/src/`, and
      `tool/build.gradle.kts` doesn't set `applicationId`, `versionCode`, `versionName` or
      `namespace`. The plugin generates all of that from `lighttool.toml`.
   11. **Template placeholder is gone.** No `tool/src/main/kotlin/com/thelightphone/sample/`
       and no template `HomeScreen`/`DetailScreen` left.
   12. **`./gradlew :tool:check` passes.** This is the SDK-compliance check: dependency
       allow-list, exact versions, banned Android APIs. If it can't find Java 17, see the JDK
       note under "Build & sideload" in CLAUDE.md, then Skip if still stuck. If it fails, read
       which task failed: a failure in the included `plugin` build is the plugin's own tests,
       not the tool (see CLAUDE.md gotchas). Say which.

   **Repo** (`TOOL_GUIDELINES.md` "Open Source", `builder/README.md`)
   13. **GitHub repo is public.** `gh repo view <owner>/<repo> --json visibility -q .visibility`
       must be `PUBLIC`. Light requires an open-source, public repo to build from.
   14. **Open-source license, with your name on it.** A `LICENSE` (or `LICENSE.md`) at the
       root with a recognised open-source license; name it in the line. The template inherits
       the SDK's MIT license, "Copyright (c) 2026 The Light Phone". If that's still the only
       copyright line, Fail: add your own line (e.g. `Copyright (c) 2026 <your name>`) and keep
       Light's, since the SDK code in the repo is still theirs under MIT.
   15. **What you'd submit is pushed.** Clean working tree, and `HEAD` is on **your** GitHub repo:
       `git branch -r --contains HEAD --list 'origin/*'` lists something. A commit that's only
       on `upstream/*` or `template/*` doesn't count; Light builds from your repo. Put the full SHA in the line —
       that's the git ref to paste into the dashboard. If not pushed, say what's missing.

   **Guidelines** (`TOOL_GUIDELINES.md` + the design rules in CLAUDE.md) — 16–21 are `(judgement)`; 22 is a plain check
   16. **Privacy: no tracking.** No analytics, crash reporting, telemetry or ad SDKs, and no
       code that sends user data anywhere it doesn't need to. List every remote host the tool
       talks to (grep `http://`, `https://`, base URLs).
   17. **Data leaving the phone is disclosed.** Every host from 16 is named in `README.md`
       with what gets sent. No hosts at all = Pass ("works fully offline").
   18. **No advertising.**
   19. **Made for intentional use.** No infinite or "load more" feeds, no badges or streaks,
       and `lightContext.notifications` only for something the user asked to be told about
       (a timer, a download). Nothing designed to pull the user back.
   20. **Light design.** Black and white: no meaning carried by color (look for non-grey
       `Color(0x…)` values and color-only states). Uses `sdk/ui` components (`LightText`,
       `LightScaffold`, `LightClickable`, …) rather than raw Material styling.
   21. **Built to last.** External services are well-known and resilient; the tool shows
       something sensible offline instead of crashing or spinning forever.
   22. **CHANGELOG is up to date.** `CHANGELOG.md` has a real `## <versionName>` section with at
       least one entry. Ignore anything inside `<!-- … -->` comments (the blank changelog has an
       example heading there), and Fail if the file still has template placeholders such as
       `<Tool name>`.

3. **Report — always in exactly this shape.** Align the markers, one line per check, number
   the checks so I can refer to them:
   ```
   Tool Library review — <label> <versionName> (versionCode <n>) @ <short sha>

   Metadata
     ✓ Pass     1  Tool id is valid for Light (uniqueness is checked by the dashboard)
     ✓ Pass     2  Tool id follows your convention: io.github.elwindewitte.transit (house rule)
     ✗ Fail     5  versionCode didn't go up (still 3, same as v0.3.0)
     ...
   Build server
     ...
   Repo
     ...
   Guidelines
     ✓ Pass    18  No advertising (judgement)

   19 passed · 2 failed · 1 skipped
   ```
   Then a **"What's wrong"** list with one entry per Fail (and per Skip), most serious first
   (anything that makes Light's builder refuse the build first, then judgement calls, then house rules). At
   most two short lines each, in plain everyday words: what's wrong, and what to do about it.
   Put the `file:line` at the end as a reference only. No Fails = skip this list.

4. **Ask me what to do — as plain text in this message, then stop.**
   **Do NOT use the AskUserQuestion tool (or any popup/prompt tool) here.** A popup covers the
   checklist, and I need to read it while I choose. Write the options as a numbered list right
   under the report, then end your turn and wait for my reply.
   - Put your **recommended option first** and mark it `(recommended)`. One line each.
     Typical set (adapt it):
     ```
     What should I do?
     1. Fix #5 and #7, then re-run the review (recommended)
     2. Fix everything I can fix, then re-run the review
     3. Nothing for now — I'll handle it
     ```
   - Only offer fixes you can actually make. Making the repo public, the dashboard steps and
     anything about my account are mine; list them as "You need to: …" instead.
   - **Everything passed:** say "Ready to submit." and give the steps: push if needed; on
     https://dashboard.thelightphone.com enable Settings → Account → Developer Account, then
     Manage Custom Tools → Submit New Tool (first time) → submit build with git ref `<full
     sha>`. Add one line that approval is at Light's discretion, and that any Skipped check
     wasn't verified.
   - I may answer with a number or in my own words ("fix 5 and 22") — both are fine.

5. **Do what I picked.**
   - Apply the chosen fixes. Keep a list of every file you change, move, delete or create.
   - If they touch anything the build reads (Kotlin, `*.gradle.kts`, `gradle.properties`,
     `tool/lighttool.toml`, anything under `tool/`), run `./gradlew :tool:check`. If it fails,
     tell me plainly what broke and put everything back the way it was: `git restore --staged
     --worktree` on the tracked files you changed, moved or deleted, and delete the new files
     you created (by name from your list; never `git clean`). Moving a package creates new
     files, so restoring alone would leave two copies behind. Check `git status` matches how it
     was before, then stop.
   - Commit the fixes with a clear message, staging files by name (never `git add -A`). Don't
     push or open a PR unless I ask — `/create-pr` does that.
   - Then re-run the checks and print the report again in the same shape, so I see the new list.
