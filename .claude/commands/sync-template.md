---
description: Sync the latest tool-template changes from the template repo on a branch, verify, then merge into main — pausing if anything conflicts
---

Sync this repo with the **tool template** it was created from
(`https://github.com/elwindewitte/lightos-tool`). The template carries the shared
scaffolding — the SDK modules, the build guardrail plugin, CLAUDE.md, and these
`.claude/commands` skills themselves — so pulling from it keeps my tool current
with template-level improvements (including newer versions of these very sync
skills). The workflow is the same as `/sync-sdk`: bring the template's
changes onto a **branch** first, verify everything still builds, and only then
merge into `main`. Never merge the template straight onto `main` — the branch is
what keeps `main` safe and gives us a place to test before trusting the sync.

This is a **self-contained** sync — it does not depend on any other sync having
run, and it does not assume the template is itself up to date with the SDK. It's a
sibling of `/sync-sdk`, not a step after it. Depending on how I work, the
order may be sdk → template → tool, or I may sync the SDK straight into this tool
with `/sync-sdk` (sdk → tool) and use this command only when I want the
template's own changes. Run whichever you need, in any order.

I am new to git and cannot resolve conflicts myself, so your job is to keep me
safe and explain things in plain language, not to make merge decisions for me.
Follow these steps in order and do not skip the safety checks.

1. **Check for unsaved work.** Run `git status`. If there are any uncommitted
   changes, STOP immediately. Tell me to commit or stash first, and run nothing
   else — merging on top of unsaved work is how work gets lost.

2. **Pick the branch to sync on.** Tell me which branch I'm on, then make sure we
   sync on a branch — never directly on `main`:
   - If I'm already on a feature branch I'm working on, we can sync on it; the
     template changes will ride along with that branch's PR into `main`.
   - If I'm on `main`, do NOT merge here. Create a dedicated sync branch first
     named with today's date, `git switch -c sync-template-YYYY-MM-DD` (e.g.
     `sync-template-2026-10-19`; if that name already exists, add `-2`, `-3`, …),
     and tell me you've done so and why. Always use a fresh, dated branch for
     every sync — never reuse an old sync branch, even if it's still around:
     once its PR is merged it carries stale history, and a dated branch per sync
     gives one clear PR per sync in the history.
   - Either way, state the branch we'll sync on before going further.

3. **Make sure the `template` remote exists, then download it.** Run
   `git remote get-url template`. If that errors (no such remote), add it before
   fetching: `git remote add template https://github.com/elwindewitte/lightos-tool.git`,
   and tell me you did so and why — git remotes live in `.git/config` and are never
   committed or cloned, so a fresh checkout of this repo won't have `template` even
   though this command expects it. If the remote already exists but points somewhere
   unexpected, STOP and show me before changing it. Then run `git fetch template` —
   this downloads the latest template code without touching my files yet.

4. **Show me what's incoming.** Run `git log --oneline HEAD..template/main` and
   `git diff --stat HEAD...template/main`, and summarize in plain English.
   Specifically call out anything that affects how I build or what the SDK allows:
   build files (build.gradle, build.gradle.kts, libs.versions.toml,
   consumer-rules.pro), the build guardrail plugin under `plugin/`, the SDK's
   public API or UI components under `sdk/`, the `.claude/commands` skills (these
   sync commands may update themselves), the emulator queue (`.claude/scripts/`,
   `.claude/settings.json` hooks), and setup/docs. Also note whether any file
   I've changed overlaps with the template's changes — that's what predicts a
   conflict.

   **Tool docs.** `README.md`, `CHANGELOG.md`, everything in `product/`, and the "What
   this is" section of `CLAUDE.md` are blanks in the template and filled-in docs in a tool
   repo. Don't list their changes line by line. Say in one line whether the template
   changed the *format* of those docs (a new or renamed section, a new file in `product/`,
   a changed convention such as how versions or changelog entries work) or only reworded
   the blanks. See what changed since the last sync with
   `git diff $(git merge-base HEAD template/main) template/main -- README.md CHANGELOG.md product/`
   (plus the blank "What this is" section at the end of `CLAUDE.md`). If this repo has
   never synced since the blanks existed, describe their layout briefly instead.

5. **Merge.** Run `git merge --no-commit template/main`, so the merge can be finished
   in step 6.

   **Always keep my versions of the tool docs.** This is a standing decision I've made, so
   it isn't one of the merge decisions step 6b reserves for me. Before committing the
   merge, run `git checkout HEAD -- README.md CHANGELOG.md product/` for each of those
   paths that exists in my `HEAD`. That restores my files even where git merged the
   template's blanks in cleanly, and settles any conflict in them. A file the template
   *added* to `product/` that I don't have: take it out (`git rm -q <file>`) and raise it
   in the format question below. For `CLAUDE.md`, keep my "What this is" section; the rest
   of the file merges as usual. Tell me you did this. Skip it only when the repo *is* the
   template (`elwindewitte/lightos-tool`). A repo that has no `product/` or `CHANGELOG.md`
   yet (made before the blanks existed) gets them as new files; say so, and ask whether to
   keep them as blanks to fill in or drop them.

   **Then, if step 4 found a format change, ask me before touching my docs.** My real
   docs (`README.md`, `CHANGELOG.md`, `product/*.md`, the "What this is" section of
   `CLAUDE.md`) are mine, and the template's new format may not have reached them yet.
   Show me, file by file, what the new format adds or changes. Next to it, show whether my
   version already has it. Give me three choices:
   (a) update my docs to the new format now, on this branch, keeping all my content;
   (b) leave my docs as they are;
   (c) note it as a to-do in the PR body for later.
   Wait for my answer. If I pick (a), make the change as its own commit after the merge
   commit, so it's easy to review. A reworded hint or a fixed typo in the blanks doesn't
   need asking; just mention it in one line.

   Once that's done, commit the merge if git hasn't already (`git commit --no-edit`, or
   with a message naming the template commit), and carry on with step 6.

6a. **If it merges cleanly** (after keeping my tool docs): tell me it worked and list the
    files that changed.

6b. **If there are conflicts:** STOP. Do NOT resolve them yourself — this is the
    most important rule in this command. List exactly which files conflict. For
    each, show me the conflicting section and explain, in plain language, what the
    template changed versus what I have. Then give me two clear choices: (a) walk
    me through resolving a specific file, or (b) run `git merge --abort`, which
    safely undoes the entire merge and puts me back exactly where I started. Wait
    for my decision. Do not choose for me.

    Note on files I've made my own: once I've started a real tool, some files are
    deliberately *mine* and will predictably conflict with the template — most of
    all `tool/lighttool.toml`
    (my id/label/permissions), and my renamed tool package under `tool/src`. For
    those, the likely answer is to keep my version (`git checkout --ours <file>`),
    but still show me the template's change first so I can copy over by hand
    anything real I'd want (e.g. an updated "from SDK source" fact in CLAUDE.md).
    Conversely, for shared scaffolding I have *not* customized (the guardrail
    `plugin/`, `sdk/`, the `.claude/commands` skills, `.claude/scripts/`), the template's version is
    usually the one to take — but confirm with me, don't assume.
    If my repo has its own `.claude/settings.json`, keep both sides' hooks and settings.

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
     `gh pr create --repo <me>/<my-repo> --base main --head <branch> --title "Sync tool template (YYYY-MM-DD)"`
     (today's date — every sync PR title carries the date, even when the branch
     name doesn't, e.g. a Conductor workspace branch or a feature branch).
     Left to itself, `gh` can spot a `template` or `upstream` remote, decide this repo
     is a fork of it, and try to open the PR against *that* repo — which fails with
     "No commits between …". That error is the wrong-repo guess, not a problem with my
     branch.
     Take `<me>/<my-repo>` from `git remote get-url origin`, not `gh repo view` — that
     makes the same wrong guess. (Shared rule: "`gh pr create` picking the wrong base
     repo" in CLAUDE.md.)
   - Put the technical summary from step 4 in the PR body, so the PR explains itself
     later. Include the exact commit the sync reached — "Merges `template/main` up to
     `<short sha>`" (`git rev-parse --short template/main`) — so "what version is on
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
   the SDK can do" and "how this repo builds" — a sync is the moment it goes stale.
   The template usually brings its own CLAUDE.md updates, so start by checking what
   landed; then, on the same branch, fill in what's still missing and offer the change
   as part of the PR:
   - Correct any "from SDK source" fact the diff contradicts — a renamed API, a
     changed default, a moved file, a new build rule. A wrong fact in CLAUDE.md is
     worse than a missing one, because it gets trusted.
   - Keep my own sections (the "What this is" scope, my build notes) — merge the
     template's *facts* into them rather than overwriting.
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
   - One short bullet per meaningful change. Say **what is now different for me**,
     not which files moved. "The instructions Claude reads about your project got
     updated, so it gives better answers" beats "modified CLAUDE.md".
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
     reassuring and takes one line. Also flag it plainly if these sync commands
     themselves changed, since that changes how future syncs will behave.
   - Be honest about what I *can't* use yet. If something arrived only as internal
     plumbing, say "the groundwork is there but there's no button for your tool to
     press yet — don't plan around it".
   - Don't dress up a change as more than it is. A default spacing tweak is "the row
     of buttons sits a hair higher, take a look" — not a feature.
   - End by telling me what, if anything, is left for me to do: click merge, look at a
     screen on the emulator, set a secret. If the answer is nothing, say that.
   - If nothing came in, say so plainly: "nothing new since last time".
