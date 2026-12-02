#!/usr/bin/env bash
source "$(dirname -- "$0")/common.sh"
need awk git openssl jq tee flock make python3
case ${1:-build} in
    build|--preflight) ;;
    *) die "Usage: scripts/build.sh [--preflight]" ;;
esac
exec 9>"$WORK/build.lock"
flock -n 9 || die "A build is already running in this checkout"
[[ $ROOT != *[[:space:]]* ]] || die "The upstream SDK requires a path without whitespace"
JOBS="${JOBS:-$(nproc)}"
[[ $JOBS =~ ^[1-9][0-9]{0,2}$ ]] || die "JOBS must be an integer from 1 to 999"
export JOBS
mkdir -p "$OUT/logs"
run_dir=$(mktemp -d "$WORK/run.XXXXXX")
SIGNING_DIR=$(mktemp -d "${TMPDIR:-/tmp}/r619ac-sign.XXXXXX")
trap 'rm -rf -- "$SIGNING_DIR" "$run_dir"' EXIT
exec > >(tee "$OUT/logs/build.log") 2>&1

# Ensure results from an earlier run cannot appear as this run's outputs.
rm -rf -- "$OUT/apks" "$OUT/firmware" "$OUT/official-recovery" "$OUT/verification" "$EVIDENCE"
rm -f -- "$WORK/release.verified" "$OUT/SHA256SUMS" "$OUT/provenance.txt"
mkdir -p "$EVIDENCE"
{
    printf 'status=test-candidate-unverified\nrevision=%s\n' "$(git -C "$ROOT" rev-parse HEAD)"
    printf 'source_date_utc=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    cat "$ROOT/config/build/upstream.env" "$ROOT/config/build/device.env" "$ROOT/config/build/feeds.conf"
} > "$OUT/provenance.txt"
"$ROOT/scripts/preflight.sh"
[[ ${1:-build} == build ]] || exit 0
# shellcheck source=/dev/null
source "$WORK/release.env"
for name in "$SDK_ARCHIVE" "$IB_ARCHIVE"; do
    tar --zstd -xf "$CACHE/$IW_VERSION/$name" --no-same-owner -C "$run_dir"
done
SDK_DIR="$run_dir/${SDK_ARCHIVE%.tar.zst}"
IB_DIR="$run_dir/${IB_ARCHIVE%.tar.zst}"
[[ -d $SDK_DIR && -d $IB_DIR ]] || die "Archive top-level names did not match the signed filenames"
export SDK_DIR IB_DIR SIGNING_DIR
umask 077
mkdir "$SIGNING_DIR/public"
openssl ecparam -name prime256v1 -genkey -noout -out "$SIGNING_DIR/private.pem"
openssl pkey -in "$SIGNING_DIR/private.pem" -pubout -out "$SIGNING_DIR/public/r619ac-lite.pem"
umask 022

log "Building SDK application APKs"
"$ROOT/scripts/build-sdk.sh"
log "Assembling the R619AC 128M image"
"$ROOT/scripts/build-image.sh"
log "Checking image, UBI, ABI and ARM protocol fixtures"
"$ROOT/scripts/verify.sh"
sed -i '1s/^status=.*/status=static-test-candidate/' "$OUT/provenance.txt"
cd "$OUT" || die "Cannot enter output directory"
find firmware apks verification evidence -type f -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS
if [[ -d official-recovery ]]; then
    find official-recovery -type f -print0 | sort -z | xargs -0 sha256sum >> SHA256SUMS
fi
sha256sum provenance.txt >> SHA256SUMS
sha256sum --check --quiet SHA256SUMS
log "Static test candidate verified in $OUT"
