#!/bin/bash
# Decides what the Release workflow (.github/workflows/release.yml) does for this commit, and which version it gets.
#   MODE=push|build|release bash tools/ci_plan.sh
# Prints key=value lines (appended to $GITHUB_OUTPUT in CI):
#   last     the newest release tag (v1.0.1), empty when there is none
#   build    true when the APK and the Windows zip are built
#   publish  true when they are published as a new release
#   version  the next version (1.0.2) and code its Android versionCode (1000002)
#
# A push publishes only when the game (game/) changed since the last release: a docs or CI change makes no new
# version, because two players must have the SAME version to play together (scripts/net/lan_rules.gd).
#
# The next version is the higher of "last release + 1 patch" and game/project.godot's version, so a manual bump
# there (1.1.0) is kept. versionCode = major*1000000 + minor*1000 + patch always grows with the version, which
# Android needs to install an update over the old one (1.0.0 was code 1, 1.0.1 code 2).
set -euo pipefail
cd "$(dirname "$0")/.."

mode="${MODE:-push}"
case "$mode" in push|build|release) ;; *) echo "unknown MODE: $mode" >&2; exit 1 ;; esac

last="$(git tag -l 'v[0-9]*.[0-9]*.[0-9]*' --sort=-v:refname | head -1)"
proj="$(sed -n 's/^config\/version="\([0-9]*\.[0-9]*\.[0-9]*\)".*/\1/p' game/project.godot)"
[ -n "$proj" ] || { echo "no x.y.z config/version in game/project.godot" >&2; exit 1; }

changed=true
if [ -n "$last" ] && git diff --quiet "$last" HEAD -- game/; then
	changed=false
fi

next="$proj"
if [ -n "$last" ]; then
	IFS=. read -r lmaj lmin lpat <<< "${last#v}"
	bumped="$lmaj.$lmin.$((lpat + 1))"
	next="$(printf '%s\n%s\n' "$bumped" "$proj" | sort -V | tail -1)"
fi
IFS=. read -r maj min pat <<< "$next"
if [ "$min" -ge 1000 ] || [ "$pat" -ge 1000 ]; then
	echo "version $next: minor and patch must stay below 1000 (bump game/project.godot)" >&2
	exit 1
fi

build=false
publish=false
if [ "$mode" = release ] || { [ "$mode" = push ] && [ "$changed" = true ]; }; then
	build=true
	publish=true
elif [ "$mode" = build ]; then
	build=true
fi

echo "last=$last"
echo "build=$build"
echo "publish=$publish"
echo "version=$next"
echo "code=$((maj * 1000000 + min * 1000 + pat))"
