#!/usr/bin/env bash
# Tests for release.sh and check-version.sh, against throwaway repos.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null RETRY_SECONDS=0
for who in AUTHOR COMMITTER; do export "GIT_${who}_NAME=t" "GIT_${who}_EMAIL=t@example.com"; done

write() { # <version> <code>
  mkdir -p tool
  printf '[tool]\nid = "io.github.me.demo" # id\nlabel = "Demo Tool"\nversionCode = %s\nversionName = "%s"\n' "$2" "$1" > tool/lighttool.toml
}
commit() { git add -A; git commit -qm "$1"; }
fresh() {
  rm -rf "$tmp/o" "$tmp/w"
  git init -q --bare -b main "$tmp/o"
  git init -q -b main "$tmp/w"; cd "$tmp/w"; git remote add origin "$tmp/o"
  write 0.1.0 1; printf '# Changelog\n\n## 0.1.0 — 2026-01-01\n' > CHANGELOG.md; commit one
  write 0.1.1 2; printf '# Changelog\n\n## 0.1.1 — unreleased\n\n- x\n\n## 0.1.0 — 2026-01-01\n\n<!-- e.g.\n## 0.1.1 — unreleased\n-->\n' > CHANGELOG.md; commit two
  SHA="$(git rev-parse HEAD)"; git push -q origin main
}
release() { TITLE="$1" SHA="$SHA" MERGED_AT=2026-01-02T23:59:59Z bash "$here/release.sh" > "$tmp/out" 2>&1; }
check() { TITLE="$1" HEAD_SHA=HEAD BASE="$2" bash "$here/check-version.sh" > "$tmp/out" 2>&1; }
ok() { if "$@"; then echo "ok   $label"; else echo "FAIL $label"; cat "$tmp/out"; exit 1; fi; }
no() { if "$@"; then echo "FAIL $label (expected an error)"; exit 1; else echo "ok   $label"; fi; }
main_has() { git --git-dir="$tmp/o" show main:CHANGELOG.md | grep -q "$1"; }
tag_at() { [[ "$(git --git-dir="$tmp/o" rev-parse "demo-v0.1.1^{commit}")" == "$SHA" ]]; }

fresh
label="no version in title does nothing"; ok release "Fix 0.1.1: thing"; no main_has "0.1.1 — 2026"
for t in "v0.1.1: Thing" "0.1.1 - Thing" "0.1.1"; do label="near miss '$t' fails"; no release "$t"; done
label="and says why"; ok grep -q "starts with a version" "$tmp/out"; no tag_at 2> /dev/null
label="releases without a space after the colon"; ok release "0.1.1:Thing"; ok tag_at

fresh
label="releases"; ok release '0.1.1: Thing $(touch pwned) `x`'
label="dates main"; ok main_has "## 0.1.1 — 2026-01-02"
label="leaves the example alone"; ok main_has "0.1.1 — unreleased"
label="leaves older headings"; ok main_has "## 0.1.0 — 2026-01-01"
label="tags the merge commit"; ok tag_at
label="title is never run"; no test -e pwned
label="running again is harmless"; before="$(git --git-dir="$tmp/o" rev-parse main)"; ok release "0.1.1: Thing"
label="and adds no commit"; ok test "$before" = "$(git --git-dir="$tmp/o" rev-parse main)"
git checkout -q main; git pull -q origin main
git commit -q --allow-empty -m other; SHA="$(git rev-parse HEAD)"; git push -q origin main
label="the same version twice fails"; no release "0.1.1: Again"

fresh
label="title and versionName differ"; no release "0.1.2: Thing"
label="pushes nothing then"; ok main_has "0.1.1 — unreleased"

fresh; git commit -q --allow-empty -m later; git push -q origin main
label="releases when main moved on"; ok release "0.1.1: Thing"; ok tag_at

fresh # main moves between fetch and push: the first push is refused, the next works
cat > .git/hooks/pre-push <<'H'
#!/bin/sh
[ -e .git/moved ] && exit 0
touch .git/moved
git push -q --no-verify origin "$(git commit-tree -p origin/main -m race 'origin/main^{tree}')":refs/heads/main
H
chmod +x .git/hooks/pre-push
label="retries when main moves"; ok release "0.1.1: Thing"; ok main_has "0.1.1 — 2026-01-02"
label="and it really raced"; ok grep -q "Push 1 lost a race" "$tmp/out"
label="and tags the same commit"; ok tag_at

fresh
sed 's/0.1.1 — unreleased/0.1.1 - Unreleased /' CHANGELOG.md > c; mv c CHANGELOG.md; commit odd; SHA="$(git rev-parse HEAD)"; git push -q origin main
label="dates an odd heading"; ok release "0.1.1: Thing"; ok main_has "^## 0.1.1 — 2026-01-02$"

fresh
awk '/^## 0.1.1/ && !n++ { $0 = "## 0.1.1 — soon" } { print }' CHANGELOG.md > c; mv c CHANGELOG.md; commit soon; SHA="$(git rev-parse HEAD)"; git push -q origin main
label="heading without date or unreleased fails"; no release "0.1.1: Thing"; no tag_at 2> /dev/null

fresh
printf '#!/bin/sh\necho denied; exit 1\n' > "$tmp/o/hooks/pre-receive"; chmod +x "$tmp/o/hooks/pre-receive"
label="a refused push fails at once"; no release "0.1.1: Thing"; ok grep -q "nothing had moved" "$tmp/out"
label="without retrying"; no grep -q "lost a race" "$tmp/out"

fresh
label="version fits"; ok check "0.1.1: Thing" HEAD~1
label="unprefixed bump is fine"; ok check "Thing" HEAD~1
label="near miss title fails"; no check "v0.1.1: Thing" HEAD~1
label="no space after the colon still counts"; no check "0.1.2:Thing" HEAD~1
label="no bump, no prefix is fine"; ok check "Docs" HEAD
label="prefix without a bump fails"; no check "0.1.1: Thing" HEAD
label="prefix differs from versionName"; no check "0.1.2: Thing" HEAD~1
git checkout -q -b behind HEAD; echo x > docs; commit docs
git checkout -q main; write 0.1.2 3; commit bump; git tag demo-v0.1.1; git push -q origin main demo-v0.1.1
label="a docs branch behind main is fine"; git checkout -q behind; ok check "Docs" main
mkdir -p tool/src/main; echo x > tool/src/main/a.kt; commit app
label="app change joins main's unshipped version"; ok check "Fix" main
git tag demo-v0.1.2 main; git push -q origin demo-v0.1.2
label="app change in a shipped version fails"; no check "Fix" main
label="lower version fails"; write 0.0.9 9; commit low; git push -q origin :demo-v0.1.0 2> /dev/null || true; no check "Fix" main
label="for being lower"; ok grep -q "is lower than" "$tmp/out"
write 0.1.3 9; echo 'serverPackage = "com.thelightphone.sdk.emulator"' >> tool/lighttool.toml; commit emu
label="emulator serverPackage fails"; no check "Fix" main; ok grep -q serverPackage "$tmp/out"

fresh
git tag demo-v0.1.1; git push -q origin demo-v0.1.1
label="version already shipped"; no check "0.1.1: Thing" HEAD~1

fresh # dated on main, never tagged
sed '3s/unreleased/2026-01-02/' CHANGELOG.md > c; mv c CHANGELOG.md; commit dated; git push -q origin main
git checkout -q -b more; mkdir -p tool/src/main; echo x > tool/src/main/a.kt; commit app
label="app change in a dated, untagged version fails"; no check "Fix" main; ok grep -q "dated in" "$tmp/out"
write 0.1.1 3; commit code
label="taking a dated, untagged version fails"; no check "0.1.1: Thing" main; ok grep -q "dated in" "$tmp/out"
write 0.1.2 3; commit next
label="the next version is fine"; ok check "Fix" main

fresh # a new tool: main still has the template's id and 1.0.0
sed 's/io.github.me.demo/com.example.mytool/; s/0.1.1/1.0.0/; s/= 2/= 1/' tool/lighttool.toml > c; mv c tool/lighttool.toml
commit template; git push -q origin main; git checkout -q -b plan; write 0.0.1 1; commit plan
label="a new tool may start below the template's version"; ok check "Milestone 0: plan" main
git checkout -q main; git merge -q plan; git push -q origin main; git checkout -q -b low; write 0.0.0 2; commit low
label="but not below its own"; no check "Fix" main; ok grep -q "is lower than" "$tmp/out"

fresh
git remote set-url origin "$tmp/gone"
label="unreadable origin isn't 'no tag'"; no check "0.1.1: Thing" HEAD~1
echo "All passed."
