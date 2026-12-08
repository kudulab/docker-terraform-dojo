#!/bin/sh
# Downloads a release zip together with its SHA256SUMS file and the detached
# GPG signature of that SHA256SUMS file, verifies the signature against a
# pinned public key (committed in this repo, see image/gpg/) and then verifies
# the zip's sha256 against the signed SHA256SUMS. Fails (non-zero) on any
# mismatch.
#
# Usage: fetch-verified.sh <keyring.gpg> <url_prefix> <zip_name> <out_dir> [sig_suffix]
#   url_prefix + "SHA256SUMS"      -> checksum file
#   url_prefix + sig_suffix        -> its detached signature
#                                     (default sig_suffix: "SHA256SUMS.sig")
#   dirname(url_prefix) + zip_name -> the artifact
# Used only in the build stage of image/Dockerfile.
set -eu

keyring="$1"
url_prefix="$2"
zip_name="$3"
out_dir="$4"
sig_suffix="${5:-SHA256SUMS.sig}"

base_url="${url_prefix%/*}"
mkdir -p "${out_dir}"
cd "${out_dir}"

curl -fsSL --retry 3 -o SHA256SUMS "${url_prefix}SHA256SUMS"
curl -fsSL --retry 3 -o SHA256SUMS.sig "${url_prefix}${sig_suffix}"
curl -fsSL --retry 3 -o "${zip_name}" "${base_url}/${zip_name}"

gpgv --keyring "${keyring}" SHA256SUMS.sig SHA256SUMS

expected="$(grep -E "^[0-9a-f]{64}  ${zip_name}\$" SHA256SUMS || true)"
if [ -z "${expected}" ]; then
  echo "ERROR: ${zip_name} not listed in signed SHA256SUMS" >&2
  exit 1
fi
echo "${expected}" | sha256sum -c -
rm -f SHA256SUMS SHA256SUMS.sig
