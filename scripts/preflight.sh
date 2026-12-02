#!/usr/bin/env bash
source "$(dirname -- "$0")/common.sh"
need curl gpg jq sha256sum tar zstd
[[ $(uname -s)/$(uname -m) == Linux/x86_64 ]] || die "Official tools require Linux x86_64"

release_dir="$EVIDENCE/release"
mkdir -p "$release_dir" "$CACHE/$IW_VERSION"
release_cache="$CACHE/$IW_VERSION"
key_root="https://raw.githubusercontent.com/immortalwrt/keyring/$KEYRING_COMMIT"
cached "$key_root/gpg/5C862176.asc" "$release_cache/release.asc" "$PGP_SHA256"
cached "$key_root/apk/immortalwrt-25.12.pem" "$release_cache/immortalwrt-25.12.pem" "$APK_KEY_SHA256"

gpgdir=$(mktemp -d "$WORK/gpg.XXXXXX")
trap 'rm -rf -- "$gpgdir"' EXIT
gpg --homedir "$gpgdir" --batch --import "$release_cache/release.asc"
fpr=$(gpg --homedir "$gpgdir" --batch --with-colons --fingerprint |
    awk -F: '$1=="pub"{pub++} $1=="fpr"&&pub==1&&!found{print $10; found=1} END{if(pub!=1)exit 1}')
[[ $fpr == "$PGP_FPR" ]] || die "Unexpected OpenPGP release key fingerprint"

# Fetch the authoritative manifest anew; cached artifacts are rehashed before use.
download "$TARGET_URL/sha256sums" "$release_dir/sha256sums"
download "$TARGET_URL/sha256sums.asc" "$release_dir/sha256sums.asc"
gpg --homedir "$gpgdir" --batch --no-auto-key-retrieve --verify "$release_dir/sha256sums.asc" "$release_dir/sha256sums"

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
    and (.linux_kernel.version | test("^6\\.12\\."))
    and (.linux_kernel.vermagic | test("^[0-9a-f]{32}$"))
' "$release_dir/profiles.json" >/dev/null || die "Official profiles do not match locked target or kernel"
[[ $(<"$release_dir/version.buildinfo") == "$IW_VERSION_CODE" ]] ||
    die "Release version.buildinfo differs from lock"
for feed in packages luci routing telephony video; do
    locked=$(awk -v feed="$feed" '$2 == feed {sub(/^.*\^/, "", $3); print $3}' "$ROOT/config/build/feeds.conf")
    [[ $locked =~ ^[0-9a-f]{40}$ ]] && grep -Fq "$locked" "$release_dir/feeds.buildinfo" ||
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
ib_name=$(select_archive '^immortalwrt-imagebuilder-(25\.12\.2-)?ipq40xx-generic\.Linux-x86_64\.tar\.zst$')
sdk_name=$(select_archive '^immortalwrt-sdk-(25\.12\.2-)?ipq40xx-generic_gcc-[0-9.]+_musl_eabi\.Linux-x86_64\.tar\.zst$')
printf 'IB_ARCHIVE=%s\nSDK_ARCHIVE=%s\n' "$ib_name" "$sdk_name" > "$WORK/release.env"

# Official recovery images remain separate from project-generated images.
jq -r --arg p "$PROFILE" '.profiles[$p].images[] | [.type,.name,.sha256] | @tsv' \
    "$release_dir/profiles.json" > "$release_dir/official-images.tsv"
for file in "$ib_name" "$sdk_name"; do
    hash=$(sum_for "$release_dir/sha256sums" "$file")
    cached "$TARGET_URL/$file" "$release_cache/$file" "$hash"
done
