#!/usr/bin/env bash
source "$(dirname -- "$0")/common.sh"
need git make openssl timeout
[[ -n ${SDK_DIR:-} && -n ${SIGNING_DIR:-} ]] || die "Run scripts/build.sh"
[[ -x $SDK_DIR/staging_dir/host/bin/apk ]] || die "SDK has no host APK tool"
apk="$SDK_DIR/staging_dir/host/bin/apk"
pw2="$CACHE/passwall2-$PW2_COMMIT.tar.gz"
cached "https://codeload.github.com/Openwrt-Passwall/openwrt-passwall2/tar.gz/$PW2_COMMIT" "$pw2" "$PW2_SHA256"
mkdir "$SDK_DIR/local-passwall2"
tar -xzf "$pw2" --strip-components=1 --no-same-owner -C "$SDK_DIR/local-passwall2"
app="$SDK_DIR/local-passwall2/luci-app-passwall2"

# The upstream tree uses legacy directory names; pinned LuCI matches BCP 47.
for pair in "zh-cn zh_Hans" "zh-tw zh_Hant"; do
    read -r legacy bcp47 <<<"$pair"
    if [[ ! -d $app/po/$bcp47 ]]; then
        mkdir "$app/po/$bcp47"
        cp -- "$app/po/$legacy/"*.po "$app/po/$bcp47/"
    fi
    [[ -s $app/po/$bcp47/passwall2.po ]] || die "Missing PassWall2 catalog: $bcp47"
done
cp "$ROOT/config/build/feeds.conf" "$SDK_DIR/feeds.conf"

cd "$SDK_DIR" || die "Cannot enter SDK directory"
# Fetch each pinned commit directly. Avoid fetching and indexing moving
# default branches, and install recipes only for this SDK package.
export GIT_TERMINAL_PROMPT=0
mkdir -p feeds
while read -r _ name source; do
    if [[ $name == --root=package ]]; then
        read -r name source <<<"$source"
    fi
    case "$name" in base|packages|luci) ;; *) continue ;; esac
    repo="feeds/$name"
    revision="${source##*^}"
    log "Fetching SDK feed $name at $revision"
    git init -q "$repo"
    git -C "$repo" remote add origin "${source%%^*}"
    timeout --kill-after=30s 3m git -C "$repo" fetch --depth=1 origin "$revision"
    git -C "$repo" -c advice.detachedHead=false checkout --detach FETCH_HEAD
    [[ $(git -C "$repo" rev-parse HEAD) == "$revision" ]] ||
        die "Feed checkout differs from lock: $name"
    timeout --kill-after=30s 2m git -C "$repo" submodule update --init --recursive --depth 1
done < feeds.conf
log "Indexing pinned SDK feeds"
timeout --kill-after=30s 7m ./scripts/feeds update -i base packages luci
log "Installing recipes required for the PassWall2 SDK package"
timeout --kill-after=30s 5m ./scripts/feeds install \
    lua luci-base luci-compat luci-lib-jsonc luci-lua-runtime libuci-lua lyaml \
    coreutils coreutils-base64 coreutils-nohup coreutils-timeout curl ip-full \
    resolveip tcping geoview v2ray-geodata unzip \
    firewall4 dnsmasq-full chinadns-ng nftables-json \
    sing-box xray-core
cp -a "$app" package/luci-app-passwall2

# Keep the SDK's ABI configuration. Override only these package symbols.
python3 - "$ROOT/config/build/sdk.config" <<'PY'
from pathlib import Path
import re
import sys

fragment = Path(sys.argv[1]).read_text()
symbols = set(re.findall(r"(?:^|^# )(CONFIG_[\w-]+)(?:=| is not set)", fragment, re.M))
config = Path(".config")
base = config.read_text() if config.exists() else ""
lines = [line for line in base.splitlines()
         if not any(line.startswith((symbol + "=", "# " + symbol + " is not set"))
                    for symbol in symbols)]
config.write_text("\n".join(lines) + "\n" + fragment)
PY
make defconfig
grep -qx 'CONFIG_USE_APK=y' .config || die "SDK did not select APK"
for cfg in 'CONFIG_PACKAGE_luci-app-passwall2=m' 'CONFIG_PACKAGE_luci-i18n-passwall2-zh-cn=m'; do
    grep -Fxq "$cfg" .config || die "SDK Kconfig did not retain $cfg"
done
# The source tree adds target runtime dependencies to package/compile as
# well. Build the two host tools explicitly, then package only this Lua app.
# ImageBuilder still resolves and verifies every declared runtime dependency.
host_target() {
    awk -v name="$1" '$1 ~ ("^buildtypes-.*/" name "$") && $0 ~ /(^| )host( |$)/ {
        sub(/^buildtypes-/, "", $1); print "package/" $1 "/host/compile"; n++
    } END { if(n != 1) exit 1 }' tmp/.packagedeps ||
        die "Cannot identify a unique SDK host build for $1"
}
lua_target=$(host_target lua)
luci_target=$(host_target luci-base)
log "Compiling host tooling: $lua_target, $luci_target"
make -j"$JOBS" V=s "$lua_target" "$luci_target"
log "Packaging PassWall2 without rebuilding the signed release runtime packages"
make -j"$JOBS" V=s NO_DEPS=1 package/luci-app-passwall2/compile

mkdir -p "$OUT/apks"
apps=(luci-app-passwall2 luci-i18n-passwall2-zh-cn)
for name in "${apps[@]}"; do
    mapfile -t candidates < <(find bin -type f -name "$name-${PW2_TAG%-*}*.apk")
    [[ ${#candidates[@]} == 1 ]] || die "Expected one APK for $name, found ${#candidates[@]}"
    file="$OUT/apks/${candidates[0]##*/}"
    cp -- "${candidates[0]}" "$file"
    # SDK mkpkg outputs a local unsigned file. Sign exactly this fresh output
    # and require its signature before indexing or installing it.
    "$apk" adbsign --allow-untrusted --reset-signatures --sign-key "$SIGNING_DIR/private.pem" "$file"
    "$apk" verify --keys-dir "$SIGNING_DIR/public" "$file"
    "$apk" adbdump "$file" | awk '/^paths:/ {done=1} !done' > "$OUT/evidence/$name.apk-info.txt"
    grep -Fxq '  arch: noarch' "$OUT/evidence/$name.apk-info.txt" ||
        die "Wrong architecture for $name"
done
cp "$SIGNING_DIR/public/r619ac-lite.pem" "$OUT/apks/"
