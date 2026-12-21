---
description: Review the branch with /code-review, explain the findings in plain words, let me pick what to fix, then open the PR
---

Open a pull request for the current branch, but **always review it first**. I want to
understand what the review found before anything goes up, so explain it like I'm five
and keep it short. Follow these steps in order.

1. **Check where we are.** Run `git status` and `git branch --show-current`.
   - If the branch name is empty (detached HEAD), STOP. Tell me to check out a branch first.
   - If I'm on `main`, STOP. Tell me to make a branch first; open nothing.
   - If there are uncommitted changes, list them in one short line each.
     - Changes to files git already tracks: commit them with a clear message so the
       review sees everything.
     - **Untracked files: don't add them on your own.** Stage files by name, never
       `git add -A` / `git add .`. If any untracked file looks like it belongs to the change,
       ask me in this message whether to include it, then stop and wait. Never include
       anything that looks like a secret or local junk (`.env`, keystores, `*.jks`,
       `local.properties`, logs, scratch files). Mention that you left those out.
   - Run `git fetch origin` and `git diff --stat origin/main...HEAD`. If there's no
     difference, tell me there's nothing to open a PR for and stop.
   - **Merge `main` first if the branch is behind it** (`git log --oneline HEAD..origin/main`), so the
     checks below see the versions already taken. If it conflicts in a way that isn't obvious,
     stop and tell me.
   - **Check the version.** Merging a PR titled `X.Y.Z: …` releases it:
     `.github/workflows/tool-release.yml` tags the merge commit and dates the changelog on
     `main`. If that run was missed or failed, the version stays marked "unreleased" and the
     next change lands in a version that already shipped. Catch that here, before the review,
     so the review sees the fix. Skip this check if
     there's no `CHANGELOG.md`, or if it still has the template's `<Tool name>` placeholder.
     - **How a version is marked shipped.** The PR that ships a version starts its title with
       it: `0.2.0: Departure board` (step 6). A milestone can take several PRs, so only the PR
       that *finishes* the version gets the prefix; earlier ones don't. A version tag
       `<tool>-vX.Y.Z` also counts. `<tool>` is the last part of `id` in `tool/lighttool.toml`
       (`io.github.elwindewitte.driving` → `driving-v0.2.0`); the prefix keeps it apart from
       the SDK's release tags (`v0.2.0` …), which a tool repo also carries from `upstream`.
       Never go by a bare `vX.Y.Z` tag.
     - **Let the release workflow do it first.** If a Tool Release run is still going
       (`gh run list --repo <owner>/<repo> --workflow tool-release.yml --limit 5`), wait for it
       (`gh run watch <id> --repo <owner>/<repo>`), then fetch and merge `main` again. If a
       shipped version is still undated or untagged, say so and offer, in step 4,
       `gh workflow run tool-release.yml --repo <owner>/<repo> -f pr=<number>`. It pushes to
       `main`, so only run it on my yes, before step 5's check; then fetch and merge `main` and
       check the branch's version again. Dating and tagging by hand (the next three bullets) is
       the fallback for when that workflow can't do it, e.g. it isn't in this repo.
     - **Clear leftovers first.** Delete any local `<tool>-v*` tag that isn't on origin
       (compare `git tag --list '<tool>-v*'` with `git ls-remote --tags origin`). Those are
       from an earlier run that stopped before step 5; this run makes them again if they're
       still right.
     - **Date shipped versions.** Read the top `## X.Y.Z — …` heading in `origin/main`'s
       `CHANGELOG.md` (`git show origin/main:CHANGELOG.md`). Skip the example inside the
       `<!-- -->` comment. If it says "unreleased", look for the tag on origin, then for the PR:
       `gh pr list --repo <owner>/<repo> --state merged --search "X.Y.Z in:title" --json number,title,mergedAt,mergeCommit`
       (`<owner>/<repo>` from `git remote get-url origin`, as in step 6). Only a title that
       *starts* with `X.Y.Z:` counts, so `0.2.1` doesn't match `0.2.10` and a title that merely
       mentions a version doesn't ship it. If it shipped, replace "unreleased" with the day it
       shipped, as `YYYY-MM-DD` in **UTC**: the first ten characters of `mergedAt`, or for a tag
       with no PR, the tagged commit's date
       (`TZ=UTC git log -1 --format=%cd --date=format-local:%F <tag>^{commit}`). Do the same
       for any older "unreleased" headings that shipped too.
     - **Tag shipped versions.** For every dated version in the changelog without a tag on
       origin, find its shipping PR as above and tag that PR's merge commit
       (`mergeCommit.oid`) locally: `git tag -a <tool>-vX.Y.Z <oid> -m "<Tool label> X.Y.Z"`.
       A version with no shipping PR to be found gets no tag; say so. **Don't push tags yet**:
       that's public and hard to take back, so it waits for my answer in step 4.
     - **Put this branch under an unshipped version.** Work out the target: the top heading if
       it's still unreleased and hasn't shipped; otherwise the next one, a patch (`X.Y.Z+1`) by
       default, or the next minor version if this branch starts a milestone (per
       `product/ROADMAP.md`). Then check the three pieces separately and fix only what's off:
       - `CHANGELOG.md` has a `## <target> — unreleased` heading at the top, with the branch's
         own changelog lines under it (move them there if they sit under a shipped version).
       - `versionName` in `tool/lighttool.toml` is the target.
       - `versionCode` is higher than `origin/main`'s. Raise it by exactly one only if it
         isn't; never raise it twice.
     - Commit any of this on its own ("Date X.Y.Z, open X.Y.Z+1"). In step 3, before the
       findings, say in one line what you dated, which version this branch is under, which
       tags you made on which commits, and whether this PR **ships** that version (gets the
       `X.Y.Z:` title prefix in step 6). Decide that from `product/ROADMAP.md`: a patch PR
       always ships its version; a milestone PR ships it only if it finishes the milestone.
       That way I can say "make it a minor version", "no tags" or "this one doesn't ship it"
       in my reply.

2. **Review the changes.** Invoke the `code-review` skill with the explicit target
   `origin/main...HEAD`. Don't rely on its default scope: once the branch is pushed, the
   default compares against the branch's own remote copy and can review nothing.
   - Level: don't pass one if I've typed one before (it reuses my last one). If I never
     have, pass `medium`. Never pick `max` or `ultra` yourself.
   - Don't pass `--comment` or `--fix`. Nothing gets posted or changed yet. You read the
     results yourself, and the next step is how I get them.

3. **Explain the findings — ELI5, short.** Write a numbered list, most serious first.
   For each finding, at most two short lines:
   - **What's wrong**, in plain everyday words (no jargon, no code).
   - **What could happen** if we leave it.
   Add the `file:line` at the end as a reference only. If there are no findings, say
   "The review found nothing to fix." and skip to step 4 with fewer options.

4. **Ask me what to do — as plain text in this message, then stop.**
   **Do NOT use the AskUserQuestion tool (or any popup/prompt tool) here.** A popup
   covers the findings, and I need to read them while I choose. Write the options as a
   numbered list right under the findings, then end your turn and wait for my reply.
   - Put your **recommended option first** and mark it `(recommended)`.
   - Keep each option to one line. Typical set (adapt to the findings):
     ```
     What should I do?
     1. Fix #1 and #2, then open the PR (recommended)
     2. Fix everything, then open the PR
     3. Open the PR as-is
     4. Stop — don't open a PR
     ```
   - If I pick Stop, delete the local tags from step 1 (`git tag -d`) before ending.
   - With no findings, offer just "Open the PR (recommended)" and "Stop".
   - If step 1 made tags, name them in the options that open the PR ("…, then open the PR
     and push tag driving-v0.2.0"), and add one option that opens the PR without pushing them.
   - I may answer with a number or in my own words ("fix 1 and 3") — both are fine.

5. **Do what I picked.**
   - If I corrected the version (another version, or ships / doesn't ship): fix
     `CHANGELOG.md` and `versionName` in a new commit ("Open X.Y.Z instead"). Leave
     `versionCode` alone if it's already higher than `origin/main`'s. If I said "no tags",
     delete the local tags now. Don't rewrite the earlier commit; it may already be pushed.
   - Apply the chosen fixes.
   - **Commit the fixes first**, with a clear message. Confirm `git status --porcelain
     --untracked-files=all` is empty, or lists only files I chose to leave out. If one of those
     is under `tool/` or could affect the build, say so: the check would pass on my Mac and
     fail elsewhere.
   - Run `./gradlew :tool:check` on that commit if the branch or the fixes touch anything the build reads:
     Kotlin, `*.gradle.kts`, `gradle.properties`, `tool/lighttool.toml`, or anything under
     `tool/`, `sdk/` or `plugin/`. Skip it only for docs-only changes. **CI doesn't repeat
     this** for ordinary PRs in a private repo (`tool-check.yml` only runs for SDK and build
     files there), so never skip it to save time. If it can't find
     Java 17, see the JDK note under "Build & sideload" in CLAUDE.md.
   - **If check fails:** tell me plainly what broke. Then `git revert --no-edit` your fix
     commits (earlier commits stay), so a broken half-fix is never left lying around. Delete the local tags from step 1
     (`git tag -d`), and stop.
   - If this branch already has an open PR, fix its title now, before pushing (step 6, "already
     exists"), so the version check that the push starts reads the right one.
   - `git push -u origin HEAD`.
   - If I chose to push the tags, push each by name (`git push origin <tool>-vX.Y.Z`), never
     `--tags`, which would also push the SDK's tags. If I didn't, delete them locally
     (`git tag -d`), so a later run asks again.

6. **Open the PR.** Follow the "`gh pr create` picking the wrong base repo" rule in
   CLAUDE.md (under "Known post-sync gotchas"). In short: take `<owner>/<repo>` from
   `git remote get-url origin`, **not** from `gh repo view`, which can wrongly answer with
   `lightphone/light-sdk`. Then run
   `gh pr create --repo <owner>/<repo> --base main --head <branch>`.
   - Title: short, what the change does. If this PR ships its version (step 1), start the
     title with it: `0.2.0: Departure board`. That prefix makes merging it the release
     (tag and date, no further question), so leave it off a PR that doesn't finish the version.
   - Body: a few bullets on what changed, then "Review": which findings were fixed and
     which were left, each with a one-line reason. Then "Check": `:tool:check` passed on
     `<short commit>`, or skipped because the PR is docs-only.
   - If a PR for this branch already exists, don't open another. Its title decides whether merging
     releases, so make it match step 1, keeping the rest: add `X.Y.Z: ` if this PR now ships its
     version, correct a prefix with another version, or remove it if it doesn't ship
     (`gh pr edit <number> --repo <owner>/<repo> --title "…"`). Then push (step 5's check
     included), update the "Check" line in its body, and tell me its URL. If you changed the title
     but had nothing to push, re-run the check: `gh run list --repo <owner>/<repo> --workflow
     tool-version.yml --branch <branch> --limit 1`, then `gh run rerun <id> --repo <owner>/<repo>`. Commits pushed later in the session
     without this command need the same: run the check first, then update that line.
   - **Say how to merge it: always "Create a merge commit"**, never "Squash and merge".
     Squashing throws away the SDK/template history that `/sync-sdk` and `/sync-template` rely
     on, and the next sync then conflicts (see "Merge commits only" and "Squash-merged sync PRs"
     in CLAUDE.md). Conductor's Merge button squashes, so tell me to merge on GitHub instead.
     Put this as a one-line "How to merge" at the end of the PR body, too.
   - **Check the repo enforces it.** Run
     `gh api repos/<owner>/<repo> --jq '{allow_merge_commit, allow_squash_merge, allow_rebase_merge}'`.
     If squash or rebase is still allowed, say so in one line and offer the command that turns
     them off (see "Merge commits only" in CLAUDE.md). It changes a GitHub setting, so don't run
     it without my yes.
   - Finish with one short message: the PR URL, one line on what was fixed or left, and
     the merge button to use ("Create a merge commit", on GitHub).
