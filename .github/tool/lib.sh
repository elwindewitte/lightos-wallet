# Shared by tool-version.yml and tool-release.yml. Reads only git, so it works on any commit.

fail() { echo "::error::$*" >&2; exit 1; }

# The X.Y.Z a PR title ships ("0.4.18: Something"), or nothing. A near miss ("v0.4.18: …",
# "0.4.18 - …") fails: passing it over would quietly skip the release.
title_version() {
  if [[ "$1" =~ ^([0-9]+\.[0-9]+\.[0-9]+): ]]; then
    printf '%s\n' "${BASH_REMATCH[1]}"
  elif [[ "$1" =~ ^[[:space:]]*[vV]?[0-9]+\.[0-9]+\.[0-9]+([^0-9.]|$) ]]; then
    fail "the title starts with a version but not as 'X.Y.Z: …'; fix it, or don't start with a version"
  fi
}

# toml_value <ref> <key>: a value from tool/lighttool.toml, without its quotes.
toml_value() {
  git show "$1:tool/lighttool.toml" |
    sed -nE "s/^[[:space:]]*$2[[:space:]]*=[[:space:]]*\"?([^\"#]*[^\"# ])\"?.*/\1/p" | head -n 1
}

# The last part of the tool's id: io.github.someone.driving -> driving.
tool_name() { local id; id="$(toml_value "$1" id)"; printf '%s\n' "${id##*.}"; }

# The newest "## X.Y.Z — …" heading's version, skipping the example in the <!-- --> comment.
top_version() {
  git show "$1:CHANGELOG.md" |
    awk '/<!--/ { c = 1 } /-->/ { c = 0 } !c && /^## [0-9]+\.[0-9]+\.[0-9]+( |$)/ && !found { print $2; found = 1 }'
}

# Whether <ref>'s changelog has a date on <version>'s heading, again skipping the example.
is_dated() {
  git show "$1:CHANGELOG.md" 2> /dev/null |
    awk -v version="$2" '/<!--/ { c = 1 } /-->/ { c = 0 }
      !c && $1 == "##" && $2 == version && /[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9][ \t\r]*$/ { dated = 1 }
      END { exit !dated }'
}

# The commit a tag on origin points at, or nothing when the tag isn't there.
remote_tag_commit() {
  local refs
  refs="$(git ls-remote origin "refs/tags/$1" "refs/tags/$1^{}")" || fail "couldn't read origin's tags"
  printf '%s\n' "$refs" | awk 'NF { sha = $1 } END { print sha }'
}

# Fails unless <ref>'s versionName and top changelog heading are both <version>.
require_version() {
  local name top
  name="$(toml_value "$1" versionName)"
  [[ "$name" == "$2" ]] || fail "the title ships $2, but versionName is ${name:-missing}"
  top="$(top_version "$1")"
  [[ "$top" == "$2" ]] || fail "the title ships $2, but CHANGELOG.md's top heading is ${top:-missing}"
}

tag_name() { printf '%s-v%s\n' "$(tool_name "$1")" "$2"; }
