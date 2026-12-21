#!/usr/bin/env bash
# Does this PR's version still fit main? Env: TITLE, HEAD_SHA, BASE (default origin/main).
set -euo pipefail
. "$(dirname "$0")/lib.sh"
BASE="${BASE:-origin/main}"

server="$(toml_value "$HEAD_SHA" serverPackage)"
[[ -z "$server" || "$server" == com.lightos ]] || fail "serverPackage is $server; set it back to com.lightos"

title="$(title_version "$TITLE")"
version="$(toml_value "$HEAD_SHA" versionName)"
code="$(toml_value "$HEAD_SHA" versionCode)"
base_version="$(toml_value "$BASE" versionName)"
base_code="$(toml_value "$BASE" versionCode)"

# What the branch itself changed is measured from where it left main, not from main's tip.
fork="$(git merge-base "$BASE" "$HEAD_SHA")"
if [[ -z "$title" && "$version" == "$(toml_value "$fork" versionName)" && "$code" == "$(toml_value "$fork" versionCode)" ]]; then
  if git diff --quiet "$fork" "$HEAD_SHA" -- tool/src/main tool/lighttool.toml tool/build.gradle.kts; then
    echo "The app and its version don't change; nothing to check."
    exit 0
  fi
  # Merging keeps main's version, so that's the one this change would land in.
  tag="$(tag_name "$BASE" "$base_version")"
  tagged="$(remote_tag_commit "$tag")"
  [[ -z "$tagged" ]] || fail "this changes the app, but $base_version already shipped ($tag); open the next version"
  ! is_dated "$BASE" "$base_version" || fail "this changes the app, but $base_version already shipped (dated in CHANGELOG.md); open the next version"
  echo "OK: joins $base_version, which hasn't shipped."
  exit 0
fi

[[ -z "$title" ]] || require_version "$HEAD_SHA" "$title"
tag="$(tag_name "$HEAD_SHA" "$version")"
tagged="$(remote_tag_commit "$tag")"
[[ -z "$tagged" ]] || fail "$version already shipped ($tag); take the next version"
! is_dated "$BASE" "$version" || fail "$version already shipped (dated in CHANGELOG.md); take the next version"
# A new tool still has the template's id and version on main, and starts its own count below it.
if [[ "$(toml_value "$BASE" id)" == com.example.mytool ]]; then
  echo "OK: $version ($code) is a new tool's; main still has the template's version."
  exit 0
fi
lowest="$(printf '%s\n' "$version" "$base_version" | sort -V | head -n 1)"
[[ "$lowest" == "$base_version" ]] || fail "$version is lower than main's $base_version"
(( code > base_code )) || fail "versionCode $code must be higher than main's $base_code"
echo "OK: $version ($code) fits main's $base_version ($base_code)."
