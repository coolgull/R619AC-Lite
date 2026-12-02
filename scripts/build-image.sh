#!/usr/bin/env bash
source "$(dirname -- "$0")/common.sh"
need make
[[ -n ${IB_DIR:-} && -n ${SIGNING_DIR:-} ]] || die "Run scripts/build.sh"
apk="$IB_DIR/staging_dir/host/bin/apk"
[[ -x $apk ]] || die "ImageBuilder has no host APK tool"
cd "$IB_DIR" || die "Cannot enter ImageBuilder directory"
for cfg in CONFIG_USE_APK=y CONFIG_SIGNATURE_CHECK=y; do
    grep -Fxq "$cfg" .config || die "Signed APK use is required: $cfg"
done
verify_hash keys/immortalwrt-25.12.pem "$APK_KEY_SHA256"
verify_hash "$CACHE/$IW_VERSION/immortalwrt-25.12.pem" "$APK_KEY_SHA256"
mkdir -p "$OUT/firmware" "$WORK/repo-indexes"
cp "$SIGNING_DIR/public/r619ac-lite.pem" keys/

# APK repository URLs originate in the signed ImageBuilder. Keep them inside
# the locked ImmortalWrt release and retain the exact signed indexes used.
mapfile -t repos < <(awk 'NF && $1 !~ /^#/ {if(NF!=1)exit 1;print $1}' repositories)
[[ ${#repos[@]} -gt 0 ]] || die "ImageBuilder contains no release repositories"
index_log="$EVIDENCE/release/repositories.sha256"
: > "$index_log"
for idx in "${!repos[@]}"; do
    url=${repos[$idx]}
    [[ $url == "$RELEASE/"*'/packages.adb' ]] || die "Unexpected repository: $url"
    index="$WORK/repo-indexes/$idx.adb"
    download "$url" "$index"
    "$apk" verify --keys-dir "$IB_DIR/keys" "$index"
    printf '%s  %s\n' "$(sha256sum "$index" | cut -d' ' -f1)" "$url" >> "$index_log"
done

# The archive-authenticated base APKs may be unsigned as standalone files.
# Sign that local copy and the local index before the solver accesses them.
for file in packages/*.apk; do
    [[ -f $file ]] || die "ImageBuilder does not contain its base APKs"
    "$apk" adbsign --allow-untrusted --sign-key "$SIGNING_DIR/private.pem" "$file"
done
cp "$OUT/apks/"*.apk packages/
"$apk" verify --keys-dir "$IB_DIR/keys" packages/*.apk
"$apk" mkndx --keys-dir "$IB_DIR/keys" --sign-key "$SIGNING_DIR/private.pem" \
    --output packages/packages.adb packages/*.apk
"$apk" verify --keys-dir "$IB_DIR/keys" packages/packages.adb

make info > "$EVIDENCE/imagebuilder-info.txt"
grep -Eq "^[[:space:]]*$PROFILE:" "$EVIDENCE/imagebuilder-info.txt" ||
    die "ImageBuilder does not define $PROFILE"

mapfile -t packages < <(awk 'NF && $1 !~ /^#/ {print $1}' "$ROOT/config/build/packages.txt")
# The signed package solver resolves dependencies. verify.sh enforces the versions.
make -j"$JOBS" V=s image PROFILE="$PROFILE" PACKAGES="${packages[*]}" \
    FILES="$ROOT/config/files" BIN_DIR="$OUT/firmware" \
    DISABLED_SERVICES="sing-box xray passwall2_server" \
    BUILD_KEY_APK_SEC="$SIGNING_DIR/private.pem" BUILD_KEY_APK_PUB="$SIGNING_DIR/public/r619ac-lite.pem"

# Fail if the signed release repository changed during image assembly.
for idx in "${!repos[@]}"; do
    download "${repos[$idx]}" "$WORK/repo-indexes/check.adb"
    cmp -s "$WORK/repo-indexes/$idx.adb" "$WORK/repo-indexes/check.adb" ||
        die "Release repository changed during the build: ${repos[$idx]}"
done

# Offer an official rescue image only when the signed profile lists it.
official="$EVIDENCE/release"
while IFS=$'\t' read -r type name digest; do
    [[ $type == kernel && $name == *"$PROFILE"-initramfs-* ]] || continue
    [[ $name =~ ^[A-Za-z0-9._-]+$ ]] || die "Unsafe signed image name"
    [[ $(sum_for "$official/sha256sums" "$name") == "$digest" ]] || die "Recovery checksum disagreement"
    cached "$TARGET_URL/$name" "$CACHE/$IW_VERSION/$name" "$digest"
    mkdir -p "$OUT/official-recovery"
    cp "$CACHE/$IW_VERSION/$name" "$OUT/official-recovery/"
done < "$official/official-images.tsv"
