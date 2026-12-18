#!/bin/sh
set -eu
[ "$#" -eq 1 ] || { echo "Usage: $0 path/to/Client.app" >&2; exit 2; }
app=$1
here=$(cd "$(dirname "$0")" && pwd)
info=$app/Info.plist
check_value() {
    actual=$(/usr/bin/plutil -extract "$1" raw -o - "$info")
    if [ "$actual" != "$2" ]; then
        echo "error: $1 expected $2, got $actual" >&2
        exit 1
    fi
}
version=$(awk '$1 == "CERTBROWSER_VERSION" && $2 == "=" {print $3}' "$here/../Configuration/CertBrowserPersonal.xcconfig")
base=$(cat "$here/../../../version.txt")
check_value CertBrowserPersonalBuild YES
check_value CFBundleDisplayName CertBrowser
check_value CFBundleShortVersionString "$version"
check_value FirefoxBaseVersion "$base"
check_value CFBundleIcons.CFBundlePrimaryIcon.CFBundleIconName CertBrowser
check_value UILaunchStoryboardName CertBrowserLaunch
if [ -e "$app/BrowserKit_OnboardingKit.bundle/IntroVideo.mp4" ]; then
    echo "error: Unexpected Firefox intro video in CertBrowser" >&2
    exit 1
fi
"$here/check-root.sh" "$app/RussianTrustedRootCA.der"
echo "Verified CertBrowser $version (Firefox $base), app icon, launch screen and bundled root."
