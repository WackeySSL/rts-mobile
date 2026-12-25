#!/usr/bin/env bash
# Sign a Play bundle with the upload key (row 288, ADR 0040). Godot and Gradle would take the key's password on a command
# line, where every program of the machine can read it; jarsigner reads it from a pipe here.
# Usage: bash scripts/release/sign-bundle.sh BUNDLE.aab KEYSTORE ALIAS CERT_SHA256 3< <(command that prints the password)
#   CERT_SHA256 is the fingerprint of the upload certificate, 64 hex digits with or without colons (it is public: Play
#   Console shows it). The bundle must be signed by exactly that certificate afterwards, or it is deleted.
#   The password is read from file descriptor 3 and is never printed, stored or put into the environment.
# Env:   JAVA_HOME (else jarsigner and keytool on PATH).
# Exit:  0 signed, 1 not signed (no signed file is left), 2 usage error, 3 tool missing.
set -euo pipefail
{ set +x; } 2>/dev/null

die() {
  local code="$1"
  shift
  echo "sign-bundle: $*" >&2
  exit "$code"
}
fingerprint() { tr -d ':[:space:]' <<<"$1" | tr '[:upper:]' '[:lower:]'; }

[ $# -eq 4 ] || die 2 "usage: bash scripts/release/sign-bundle.sh BUNDLE.aab KEYSTORE ALIAS CERT_SHA256 3< <(password)"
bundle="$1"
keystore="$2"
alias="$3"
wanted="$(fingerprint "$4")"
[[ "$wanted" =~ ^[0-9a-f]{64}$ ]] || die 2 "CERT_SHA256 is not a SHA-256 fingerprint"
{ : <&3; } 2>/dev/null || die 2 "the password must come on file descriptor 3"
bin_dir="${JAVA_HOME:+$JAVA_HOME/bin/}"
for tool in "${bin_dir}jarsigner" "${bin_dir}keytool" unzip; do
  command -v "$tool" >/dev/null 2>&1 || die 3 "$(basename "$tool") is missing (JAVA_HOME='${JAVA_HOME:-}')"
done
[ -s "$bundle" ] || die 1 "the bundle is missing or empty"
[ -s "$keystore" ] || die 1 "the upload key file is missing or empty"
# A second signature beside the first would be one Google Play refuses.
listing="$(unzip -Z1 "$bundle" 2>/dev/null)" || die 1 "the bundle is not a zip file"
! grep -q -i -E '^META-INF/[^/]+\.(SF|RSA|DSA|EC)$' <<<"$listing" || die 1 "the bundle is already signed"

signed="$bundle.signing"
trap 'rm -f "$signed"' EXIT
rm -f "$signed"
# jarsigner's own words are kept: they name a wrong password or a missing alias, never a password.
said="$("${bin_dir}jarsigner" -keystore "$keystore" -storepass:file /dev/fd/3 -digestalg SHA-256 \
  -signedjar "$signed" "$bundle" "$alias" 2>&1 </dev/null)" || die 1 "jarsigner failed: $(tail -n 3 <<<"$said" | tr '\n' ' ')"
said="$("${bin_dir}jarsigner" -verify "$signed" 2>&1)" || true
grep -q 'jar verified' <<<"$said" || die 1 "jarsigner does not verify the signed bundle"
found="$(LC_ALL=C "${bin_dir}keytool" -J-Duser.language=en -printcert -jarfile "$signed" | sed -n 's/^[[:space:]]*SHA256: *//p')"
[ "$(fingerprint "$found")" = "$wanted" ] || die 1 "the bundle is not signed by the upload certificate alone"
mv "$signed" "$bundle"
echo "sign-bundle: OK $bundle, signed by the certificate with SHA-256 $found"
