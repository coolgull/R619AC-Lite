#!/usr/bin/env bash
source "$(dirname -- "$0")/common.sh"
need curl cc gpg jq sha256sum tar zstd
[[ $(uname -s)/$(uname -m) == Linux/x86_64 ]] || die "Official tools require Linux x86_64"

release_dir="$EVIDENCE/release"
mkdir -p "$release_dir" "$CACHE/$IW_VERSION"
release_cache="$CACHE/$IW_VERSION"
key_root="https://raw.githubusercontent.com/immortalwrt/keyring/$KEYRING_COMMIT"
cached "$key_root/gpg/5C862176.asc" "$release_cache/release.asc" "$PGP_SHA256"
cached "$key_root/apk/immortalwrt-25.12.pem" "$release_cache/immortalwrt-25.12.pem" "$APK_KEY_SHA256"

verify_dir=$(mktemp -d "$WORK/release-verify.XXXXXX")
trap 'rm -rf -- "$verify_dir"' EXIT
# Fetch the authoritative manifest anew; cached artifacts are rehashed before use.
download "$TARGET_URL/sha256sums" "$release_dir/sha256sums"
signature_status=$(curl --silent --show-error --location --proto '=https' --proto-redir '=https' \
    --connect-timeout 15 --max-time 60 --retry 2 -o "$verify_dir/sha256sums.asc" \
    -w '%{http_code}' "$TARGET_URL/sha256sums.asc")

case "$signature_status" in
    200)
        gpg --homedir "$verify_dir" --batch --import "$release_cache/release.asc"
        fpr=$(gpg --homedir "$verify_dir" --batch --with-colons --fingerprint |
            awk -F: '$1=="pub"{pub++} $1=="fpr"&&pub==1&&!found{print $10; found=1} END{if(pub!=1)exit 1}')
        [[ $fpr == "$PGP_FPR" ]] || die "Unexpected OpenPGP release key fingerprint"
        gpg --homedir "$verify_dir" --batch --no-auto-key-retrieve --verify \
            "$verify_dir/sha256sums.asc" "$release_dir/sha256sums"
        cp "$verify_dir/sha256sums.asc" "$release_dir/"
        ;;
    404)
        log "OpenPGP signature not published. Checking the official usign signature."
        download "$TARGET_URL/sha256sums.sig" "$release_dir/sha256sums.sig"
        usign="$release_cache/usign-$USIGN_COMMIT.tar.gz"
        usign_key="$release_cache/$USIGN_KEY_ID"
        cached "$key_root/usign/$USIGN_KEY_ID" "$usign_key" "$USIGN_KEY_SHA256"
        cached "https://codeload.github.com/openwrt/usign/tar.gz/$USIGN_COMMIT" "$usign" "$USIGN_SHA256"
        mkdir "$verify_dir/usign"
        tar -xzf "$usign" --no-same-owner --strip-components=1 -C "$verify_dir/usign"
        (
            cd "$verify_dir/usign" || exit 1
            cc -O2 -std=gnu99 -Wall -Werror -o usign \
                ed25519.c edsign.c f25519.c fprime.c sha512.c main.c base64.c
        )
        "$verify_dir/usign/usign" -V -p "$usign_key" -m "$release_dir/sha256sums" \
            -x "$release_dir/sha256sums.sig"
        ;;
    *) die "Cannot determine release signature (HTTP $signature_status)" ;;
esac

for file in profiles.json config.buildinfo feeds.buildinfo version.buildinfo; do
    hash=$(sum_for "$release_dir/sha256sums" "$file")
    download "$TARGET_URL/$file" "$release_dir/$file"
    verify_hash "$release_dir/$file" "$hash"
done
jq -e --arg version "$IW_VERSION" --arg revision "$IW_VERSION_CODE" \
    --arg target "$TARGET" --arg arch "$TARGET_ARCH" --arg p "$PROFILE" --arg b "$BOARD" '
    .version_number == $version and .version_code == $revision
    and .target == $target and .arch_packages == $arch
    and (.profiles[$p].supported_devices | index($b) != null)
    and (.linux_kernel.version | test("^6[.]12[.]"))
    and (.linux_kernel.vermagic | test("^[0-9a-f]{32}$"))
' "$release_dir/profiles.json" >/dev/null || die "Official profiles do not match locked target or kernel"
[[ $(<"$release_dir/version.buildinfo") == "$IW_VERSION_CODE" ]] ||
    die "Release version.buildinfo differs from lock"
# The SDK uses the packages and LuCI feeds; optional upstream feeds may be
# absent from the buildbot manifest. Record the published file for comparison.
log "Verified official feeds.buildinfo:"
cat "$release_dir/feeds.buildinfo" >&2
for feed in packages luci; do
    locked=$(awk -v feed="$feed" '$2 == feed {sub(/^.*\^/, "", $3); print $3}' "$ROOT/config/build/feeds.conf")
    grep -Fxq "$locked" <(awk -v feed="$feed" '$2 == feed {sub(/^.*\^/, "", $3); print $3}' "$release_dir/feeds.buildinfo") ||
        die "Official feeds.buildinfo differs from lock for $feed"
done

select_archive() {
    local pattern=$1
    awk -v pattern="$pattern" 'NF==2 {
        name=$2; sub(/^\*/, "", name)
        if (name ~ pattern) {print name; n++}
    } END{if(n!=1)exit 1}' "$release_dir/sha256sums" ||
        die "Cannot select a unique signed Linux x86_64 archive: $pattern"
}
ib_name=$(select_archive '^immortalwrt-imagebuilder-(25[.]12[.]2-)?ipq40xx-generic[.]Linux-x86_64[.]tar[.]zst$')
sdk_name=$(select_archive '^immortalwrt-sdk-(25[.]12[.]2-)?ipq40xx-generic_gcc-[0-9.]+_musl_eabi[.]Linux-x86_64[.]tar[.]zst$')
printf 'IB_ARCHIVE=%s\nSDK_ARCHIVE=%s\n' "$ib_name" "$sdk_name" > "$WORK/release.env"
log "Verified release selections: $ib_name, $sdk_name"

# Official recovery images remain separate from project-generated images.
jq -r --arg p "$PROFILE" '.profiles[$p].images[] | [.type,.name,.sha256] | @tsv' \
    "$release_dir/profiles.json" > "$release_dir/official-images.tsv"
: > "$release_dir/toolchains.tsv"
for file in "$ib_name" "$sdk_name"; do
    hash=$(sum_for "$release_dir/sha256sums" "$file")
    cached "$TARGET_URL/$file" "$release_cache/$file" "$hash"
    printf '%s\t%s\n' "$hash" "$TARGET_URL/$file" >> "$release_dir/toolchains.tsv"
done
touch "$WORK/release.verified"
