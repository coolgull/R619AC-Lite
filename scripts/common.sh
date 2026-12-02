#!/usr/bin/env bash
# shellcheck shell=bash
set -Eeuo pipefail

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
# shellcheck source=../config/build/upstream.env
source "$ROOT/config/build/upstream.env"
# shellcheck source=../config/build/device.env
source "$ROOT/config/build/device.env"
CACHE="$ROOT/.cache"
WORK="$ROOT/.work"
OUT="$ROOT/out"
RELEASE="$IW_DOWNLOADS/$IW_VERSION"
TARGET_URL="$RELEASE/targets/$TARGET"
EVIDENCE="$OUT/evidence"
mkdir -p "$CACHE" "$WORK" "$EVIDENCE"
export LC_ALL=C

log() { printf '%s\n' "$*" >&2; }
die() { log "ERROR: $*"; exit 1; }
trap 'log "ERROR: ${BASH_SOURCE[0]}:${LINENO} (status $?)"' ERR

need() {
    local tool
    for tool in "$@"; do command -v "$tool" >/dev/null || die "Missing host tool: $tool"; done
}

download() {
    local url=$1 dest=$2
    log "GET $url"
    if ! curl --fail --silent --show-error --location --proto '=https' \
        --proto-redir '=https' --connect-timeout 15 --max-time 600 \
        --retry 2 --retry-max-time 120 "$url" -o "$dest.part"; then
        rm -f -- "$dest.part"
        die "Cannot download $url. Check HTTPS reachability and access policy."
    fi
    mv -- "$dest.part" "$dest"
}

verify_hash() {
    local path=$1 hash=$2
    [[ $hash =~ ^[a-f0-9]{64}$ ]] || die "Invalid SHA256 for $path"
    printf '%s  %s\n' "$hash" "$path" | sha256sum --check --status - ||
        die "SHA256 mismatch: $path"
}

cached() {
    local url=$1 path=$2 hash=$3
    [[ -f $path ]] || download "$url" "$path"
    verify_hash "$path" "$hash"
}

sum_for() {
    local manifest=$1 filename=$2
    awk -v filename="$filename" '
        NF==2 {name=$2; sub(/^\*/, "", name); if (name==filename) {digest=$1; n++}}
        END {if (n==1 && length(digest)==64) print digest; else exit 1}
    ' "$manifest" || die "Expected exactly one checksum for $filename in $manifest"
}
