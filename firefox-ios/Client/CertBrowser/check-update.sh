#!/bin/sh
set -eu
cd "$(git rev-parse --show-toplevel)"
export LC_ALL=C
base="firefox-v$(git show HEAD:version.txt)"
valid_tag() {
    case "$1" in
        *[!0-9a-z.-]*) return 1 ;;
    esac
    printf '%s\n' "$1" | grep -Eq '^firefox-v[0-9]+(\.[0-9]+)+$'
}
valid_tag "$base" && git merge-base --is-ancestor "refs/tags/$base" HEAD || {
    echo "Expected the release tag from version.txt ($base) in HEAD history" >&2
    exit 2
}
if [ "$#" -eq 0 ]; then
    tags=$(git ls-remote --refs --tags --sort=-v:refname upstream 'refs/tags/firefox-v*')
    latest=$(printf '%s\n' "$tags" | awk '$2 ~ /^refs\/tags\/firefox-v[0-9]+(\.[0-9]+)+$/ {print $2; exit}')
    [ -n "$latest" ] || { echo "No Firefox releases on upstream" >&2; exit 2; }
    set -- "${latest#refs/tags/}"
    echo "Base $base, latest upstream release $1"
    if ! git show-ref --verify --quiet "$latest"; then
        git fetch --no-tags --no-write-fetch-head upstream "$latest:$latest"
    fi
    remote_id=$(printf '%s\n' "$tags" | awk -v ref="$latest" '$2 == ref { print $1 }')
    [ "$(git rev-parse "$latest")" = "$remote_id" ] || {
        echo "The local tag $1 differs from upstream. Check its origin." >&2
        exit 2
    }
elif [ "$#" -ne 1 ] || ! valid_tag "$1"; then
    echo "Usage: $0 [firefox-vMAJOR.MINOR[.PATCH]]" >&2
    exit 2
fi
target="refs/tags/$1"
git rev-parse --verify --quiet "$target^{commit}" >/dev/null || {
    echo "Missing local tag. Run git fetch upstream tag $1" >&2
    exit 2
}
[ "$(printf '%s\n' "$base" "$1" | sort -V | head -1)" = "$base" ] || {
    echo "$1 predates $base" >&2
    exit 2
}
release=$(git show "$target:version.txt")
[ "firefox-v$release" = "$1" ] || {
    echo "Tag $1 does not match version.txt ($release)." >&2
    exit 2
}
config=firefox-ios/Client/Configuration/CertBrowserPersonal.xcconfig
personal_version=$(git show "HEAD:$config" | awk '$1 == "APP_VERSION" && $2 == "=" {print $3}')
[ "firefox-v$personal_version" = "$base" ] || {
    echo "Personal APP_VERSION ($personal_version) does not match $base." >&2
    exit 2
}
if [ "$personal_version" != "$release" ]; then
    echo "After merging, set APP_VERSION = $release in $config."
fi
if ! git diff --quiet || ! git diff --cached --quiet; then
    echo "Checking committed HEAD only. Local edits are excluded." >&2
fi
echo "Files modified by both CertBrowser and upstream since $base"
review=$(mktemp -d)
trap 'rm -f "$review/local" "$review/upstream"; rmdir "$review"' EXIT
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
    firefox-ios/Client/Frontend/PasswordManagement BrowserKit/Sources/Common/Utilities/AppInfo.swift \
    ':(glob)firefox-ios/Client/**/BrowserViewController+WebViewDelegates.swift' \
    ':(glob)**/Package.resolved' package-lock.json
echo "Feature flags added or removed"
git diff --unified=0 "refs/tags/$base" "$target" -- firefox-ios/Client/FeatureFlags/FeatureFlagID.swift |
    awk '/^[+-]    case /'
echo "New service lookups and registrations to review against CertBrowserFeaturePolicy"
git diff --unified=0 "refs/tags/$base" "$target" -- 'firefox-ios/Client/*.swift' 'BrowserKit/Sources/*.swift' |
    awk '/^\+\+\+ b\// { file = substr($0, 7); next }
         /^\+.*(\.resolve\(|\.register\(service:|VPNRunnable|VPNManager\(|Glean\.initialize|Nimbus\.create)/ {
             print file ": " substr($0, 2)
         }'
echo "Trial merge of $1 into HEAD"
git merge-tree --write-tree --name-only HEAD "$target"
