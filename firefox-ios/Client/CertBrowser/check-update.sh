#!/bin/sh
set -eu
cd "$(git rev-parse --show-toplevel)"
base=firefox-v162.0
if [ "$#" -ne 1 ] || ! printf '%s\n' "$1" | grep -Eq '^firefox-v[0-9]+(\.[0-9]+)+$'; then
    echo "Usage: $0 firefox-vMAJOR.MINOR[.PATCH]" >&2
    exit 2
fi
target="refs/tags/$1"
git rev-parse --verify --quiet "$target^{commit}" >/dev/null || {
    echo "Missing local tag. Run git fetch upstream tag $1" >&2
    exit 2
}
git merge-base --is-ancestor "refs/tags/$base" HEAD || {
    echo "$base is outside the current branch history" >&2
    exit 2
}
if ! git diff --quiet || ! git diff --cached --quiet; then
    echo "Checking committed HEAD only. Local edits are excluded." >&2
fi
echo "Files modified by both CertBrowser and upstream since $base"
review=$(mktemp -d)
trap 'rm -f "$review/local" "$review/upstream"; rmdir "$review"' EXIT
export LC_ALL=C
git diff --no-renames --name-only "refs/tags/$base" HEAD > "$review/local"
git diff --no-renames --name-only "refs/tags/$base" "$target" > "$review/upstream"
sort -o "$review/local" "$review/local"
sort -o "$review/upstream" "$review/upstream"
comm -12 "$review/local" "$review/upstream"
echo "Upstream changes to review since $base"
git diff --stat "refs/tags/$base" "$target" -- \
    firefox-ios/Client.xcodeproj/project.pbxproj firefox-ios/Client/Configuration \
    firefox-ios/Client/FeatureFlags firefox-ios/Client/Application firefox-ios/Client/Telemetry \
    firefox-ios/Client/Experiments firefox-ios/Providers/Profile.swift \
    ':(glob)firefox-ios/Client/**/BrowserViewController+WebViewDelegates.swift' \
    ':(glob)**/Package.resolved' package-lock.json
echo "Feature flags added or removed"
git diff --unified=0 "refs/tags/$base" "$target" -- firefox-ios/Client/FeatureFlags/FeatureFlagID.swift |
    awk '/^[+-]    case /'
echo "Trial merge of $1 into HEAD"
git merge-tree --write-tree --name-only HEAD "$target"
