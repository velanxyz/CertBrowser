#!/bin/sh
set -eu
root=${1:-"$(dirname "$0")/../Assets/RussianTrustedRootCA.der"}
expected=d26d2d0231b7c39f92cc738512ba54103519e4405d68b5bd703e9788ca8ecf31
actual=$(/usr/bin/shasum -a 256 < "$root")
if [ "${actual%% *}" != "$expected" ]; then
    echo "error: Unexpected Russian Trusted Root CA. Verify its source before updating the fingerprint." >&2
    exit 1
fi
check_expiry() {
    /usr/bin/openssl x509 -in "$root" -inform DER -noout -checkend "$1"
}
if ! check_expiry 0; then
    echo "error: The bundled Russian Trusted Root CA has expired or cannot be read." >&2
    exit 1
elif ! check_expiry 7776000; then
    echo "warning: The bundled Russian Trusted Root CA expires within 90 days." >&2
fi
