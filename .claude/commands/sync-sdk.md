---
description: Sync the latest Light SDK changes from the SDK repo on a branch, verify, then merge into main — pausing if anything conflicts
---

Sync this repo with the Light SDK (`lightphone/light-sdk`). The workflow is: bring
the SDK's changes onto a **branch** first, verify everything still builds there, and
only then merge into `main`. Never merge the SDK straight onto `main` — the branch is
what keeps `main` safe and gives us a place to test before trusting the sync.

(The git remote for the SDK is still called `upstream`, the usual git name for
"the repo this one was forked from" — only this command's name changed.)

This is a **self-contained** sync — it does not depend on any other sync having
run. Use it to pull the SDK straight into whatever repo I'm in (sdk → tool
directly), whether or not a template sits in between. (If I keep a separate
template repo up to date, `/sync-template` is the companion for template → tool;
the two are independent and can run in any order.)

I am new to git and cannot resolve conflicts myself, so your job is to keep me
safe and explain things in plain language, not to make merge decisions for me.
Follow these steps in order and do not skip the safety checks.

1. **Check for unsaved work.** Run `git status`. If there are any uncommitted
   changes, STOP immediately. Tell me to commit or stash first, and run nothing
   else — merging on top of unsaved work is how work gets lost.

2. **Pick the branch to sync on.** Tell me which branch I'm on, then make sure we
   sync on a branch — never directly on `main`:
   - If I'm already on a feature branch I'm working on, we can sync on it; the
     SDK changes will ride along with that branch's PR into `main`.
   - If I'm on `main`, do NOT merge here. Create a dedicated sync branch first
     named with today's date, `git switch -c sync-sdk-YYYY-MM-DD` (e.g.
     `sync-sdk-2026-10-19`; if that name already exists, add `-2`, `-3`, …),
     and tell me you've done so and why. Always use a fresh, dated branch for
     every sync — never reuse an old sync branch, even if it's still around:
     once its PR is merged it carries stale history, and a dated branch per sync
     gives one clear PR per sync in the history.
   - Either way, state the branch we'll sync on before going further.

3. **Make sure the `upstream` remote exists, then download it.** Run
   `git remote get-url upstream`. If that errors (no such remote), add it before
   fetching: `git remote add upstream https://github.com/lightphone/light-sdk.git`,
   and tell me you did so and why — git remotes live in `.git/config` and are never
   committed or cloned, so a fresh checkout of this repo won't have `upstream` even
   though this command expects it. If the remote already exists but points somewhere
   unexpected, STOP and show me before changing it. Then run `git fetch upstream` —
   this downloads the latest SDK code without touching my files yet.

4. **Show me what's incoming.** Run `git log --oneline HEAD..upstream/main` and
   `git diff --stat HEAD...upstream/main`, and summarize in plain English.
   Specifically call out anything that affects how I build or what the SDK allows:
   build files (build.gradle, build.gradle.kts, libs.versions.toml,
   consumer-rules.pro), the build guardrail plugin under `plugin/`, the SDK's
   public API or UI components under `sdk/` (especially any my tool uses), and
   setup/docs. Also note whether any file I've changed overlaps with upstream's
   changes — that's what predicts a conflict.

5. **Merge.** Run `git merge upstream/main`.

6a. **If it merges cleanly:** tell me it worked and list the files that changed.

6b. **If there are conflicts:** STOP. Do NOT resolve them yourself — this is the
    most important rule in this command. List exactly which files conflict. For
    each, show me the conflicting section and explain, in plain language, what
    upstream changed versus what I have. Then give me two clear choices: (a) walk
    me through resolving a specific file, or (b) run `git merge --abort`, which
    safely undoes the entire merge and puts me back exactly where I started. Wait
    for my decision. Do not choose for me.

    Note on README.md: it is intentionally mine, not upstream's, and my
    build/setup instructions live in CLAUDE.md, not the README. So if README.md is
    the only conflict, the likely answer is to keep my version
    (`git checkout --ours README.md`) — but still show me upstream's change first
    so I can check whether they added anything real I'd want to copy over by hand.

7. **Verify before trusting it.** Once the merge is committed (clean or resolved),
   rebuild and run the guardrail checks: `./gradlew :tool:check`. If it fails —
   especially because the guardrail plugin was tightened or an SDK component my
   tool uses changed — tell me plainly and stop; do not push a broken sync.
   Remind me that full confidence still needs a test on the phone or the LightOS
   emulator before I rely on it.

   Two failures here are **environment, not the sync** — fix them and re-run rather
   than reporting the sync as broken. Say plainly that that's what happened:
   - `Unable to locate a Java Runtime` — no Java on PATH.
   - `Cannot find a Java installation … matching {languageVersion=17}` — the Java
     found is too new (Android Studio's bundled one does this); the build pins 17.

   Either way, set `JAVA_HOME` to a real JDK 17 and re-run, e.g.
   `export JAVA_HOME=/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home`.

   Note too that `check` only proves the code *compiles*. It cannot catch a changed
   visual default (spacing, padding, icon size) in an SDK component my screens use.
   If the diff touched anything under `sdk/ui`, say so and tell me to eyeball those
   screens on the emulator.

8. **Merge the branch into main.** Only after it builds:
   - Push the branch with `git push -u origin HEAD`.
   - If a PR for this branch already exists, it's now updated — point me to it.
     Otherwise open one into main (or fold the sync into the feature branch's
     existing PR). **Always name my repo and branch explicitly:**
     `gh pr create --repo <me>/<my-repo> --base main --head <branch> --title "Sync Light SDK (YYYY-MM-DD)"`
     (today's date — every sync PR title carries the date, even when the branch
     name doesn't, e.g. a Conductor workspace branch or a feature branch).
     Left to itself, `gh` sees the `upstream` remote, decides this is a fork of the
     SDK, and tries to open the PR against `lightphone/light-sdk` — which fails with
     "No commits between lightphone:main and …". That error is the wrong-repo guess,
     not a problem with my branch. Take `<me>/<my-repo>` from
     `git remote get-url origin`, not `gh repo view` — that makes the same wrong guess.
     (Shared rule: "`gh pr create` picking the wrong base repo" in CLAUDE.md.)
   - Put the technical summary from step 4 in the PR body, so the PR explains itself
     later. Include the exact commit the sync reached — "Merges `upstream/main` up to
     `<short sha>`" (`git rev-parse --short upstream/main`) — so "what version is on
     `main`?" always has a precise answer.
   - If the PR already exists but its title lacks the date, add it with
     `gh pr edit <number> --repo <me>/<my-repo> --title "..."`.
   - Pushing my own verified branch and opening/updating its PR is routine, so you
     can do that without asking. But summarize what will land on `main` and let me
     click the final merge myself, unless I explicitly tell you to merge it for me.
   - **Tell me to merge it with "Create a merge commit"**, never "Squash and merge": squashing
     drops the history this sync just brought in, and the next sync conflicts. Conductor's Merge
     button squashes, so merge on GitHub. Check the repo enforces it with
     `gh api repos/<me>/<my-repo> --jq '{allow_merge_commit, allow_squash_merge, allow_rebase_merge}'`;
     if squash or rebase is still allowed, offer the command that turns them off (see "Merge
     commits only" in CLAUDE.md), and don't run it without my yes.
   - Heads-up on CI: a sync moves *code*, never GitHub settings. If `tool-check.yml` is in the
     repo, check that Light's own workflows are off: `gh workflow list --all --repo <me>/<my-repo>`.
     If "PR Check", "Release" or "Release Preview" is still `active`, say so in one line and
     offer the command that switches them off (see "Our GitHub workflows" in CLAUDE.md). It
     changes a GitHub setting, so don't run it without my yes. No CI secrets are needed.

9. **Write down what the sync taught you.** CLAUDE.md is the durable record of "what
   the SDK can do" — a sync is the moment it goes stale. On the same branch, update it
   and offer the change as part of the PR:
   - Add a short section for each genuinely new capability, in the style of the
     existing ones (what it is, the entry point, the source file, any permission or
     `lighttool.toml` requirement).
   - Correct any existing "from SDK source" fact the diff contradicts — a renamed
     API, a changed default, a moved file, a new build rule. A wrong fact in CLAUDE.md
     is worse than a missing one, because it gets trusted.
   - Add anything that would have tripped you up to the "Known post-sync gotchas"
     list, so the next sync is easier than this one.
   - Mark a capability that is only half-landed as such. If the SDK added internal or
     OS-side plumbing with no tool-facing API yet, say so explicitly and say not to
     design around it — otherwise it reads as usable.
   - Note the SDK version number if it changed.

10. **Explain it like I'm 5.** Always finish with a short section titled
   **"What changed, in plain words"** covering everything new since my last sync.
   This is not optional and not a replacement for the technical summary above — it
   comes *after* it, for the same changes.
   - Write it for someone who does not know Android, Gradle, or Kotlin. No jargon.
     If a technical term is unavoidable, define it in the same sentence in everyday
     language.
   - One short bullet per meaningful change. Say **what the SDK can now do that it
     couldn't before**, not which files moved. "Your tool can now read those little
     tap-to-pay chips in cards and stickers" beats "added `LightNfcReader` in
     `sdk/client/.../nfc/`".
   - Lead with *why I'd care*, then the mechanism. Where it helps, name the moment it
     matters: "a user who paused a podcast, wandered off, and came back can still hit
     play" lands better than "the idle timeout went from 1 to 15 minutes".
   - For each bullet, add whether it affects me: "you don't need to do anything",
     "this is only relevant if you want X", or "⚠️ this could break your tool —
     here's what to check".
   - Order the bullets by how much they could hurt me: anything that could break my
     tool or that I must act on first, pure additions after, cosmetic last.
   - Call out anything that is now *forbidden* or *required* where it wasn't before
     (a stricter build rule, a new field I must add), because those are what turn a
     working build red later. If nothing changed there, say so — "nothing new is
     banned, so this sync can't turn a working build red on you" is genuinely
     reassuring and takes one line.
   - Be honest about what I *can't* use yet. If something arrived only as internal
     plumbing, say "the groundwork is there but there's no button for your tool to
     press yet — don't plan around it".
   - Don't dress up a change as more than it is. A default spacing tweak is "the row
     of buttons sits a hair higher, take a look" — not a feature.
   - End by telling me what, if anything, is left for me to do: click merge, look at a
     screen on the emulator, set a secret. If the answer is nothing, say that.
   - If nothing came in, say so plainly: "nothing new since last time".
