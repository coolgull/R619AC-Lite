#!/usr/bin/env bash
source "$(dirname -- "$0")/common.sh"
need python3 jq fdtget dumpimage unsquashfs qemu-arm-static sudo
[[ -n ${IB_DIR:-} && -n ${SIGNING_DIR:-} ]] || die "Run scripts/build.sh"
report="$OUT/verification"
mkdir -p "$report"
mapfile -t manifests < <(find "$OUT/firmware" -maxdepth 1 -type f -name "*$PROFILE.manifest")
[[ ${#manifests[@]} == 1 ]] || die "Expected one candidate manifest"
cp -- "${manifests[0]}" "$EVIDENCE/candidate.manifest"
python3 "$ROOT/scripts/check-images.py" "$OUT/firmware" "$report" "$ROOT/config/build/packages.txt" \
    --profile "$PROFILE" --board "$BOARD" --version "$IW_VERSION" --revision "$IW_VERSION_CODE" \
    --target "$TARGET" --arch "$TARGET_ARCH" --nand "$NAND_BYTES" --leb "$LEB_BYTES" \
    --old-lebs "$OLD_ALLOCATABLE_LEBS" --size-goal "$SIZE_GOAL_BYTES" \
    --pin "sing-box=$SING_BOX_VERSION" --pin "xray-core=$XRAY_VERSION" \
    --pin "zerotier=$ZEROTIER_VERSION" \
    --pin "luci-app-passwall2=${PW2_TAG%-*}-r${PW2_TAG##*-}" \
    | tee "$report/size-and-abi.json"

kernel="$report/kernel.itb"
fwtool="$IB_DIR/staging_dir/host/bin/fwtool"
mapfile -t upgrades < <(find "$OUT/firmware" -maxdepth 1 -type f -name "*$PROFILE-squashfs-sysupgrade.bin")
[[ ${#upgrades[@]} == 1 ]] || die "Expected one candidate sysupgrade file"
"$fwtool" -i "$report/fwtool.json" "${upgrades[0]}"
cp "$report/fwtool.json" "$EVIDENCE/candidate-fwtool.json"
if ! jq -e --arg board "$BOARD" --arg profile "$PROFILE" \
    --arg target "$TARGET" --arg release "$IW_VERSION" --arg compat "$IMAGE_COMPAT_VERSION" \
    -f "$ROOT/config/build/sysupgrade-metadata.jq" "$report/fwtool.json" >/dev/null; then
    jq -c . "$report/fwtool.json" >&2
    die "Unexpected sysupgrade release or compatibility metadata"
fi
fit_config=$(fdtget "$kernel" /configurations default)
[[ $fit_config == config@10 ]] || die "Unexpected FIT configuration: $fit_config"
fit_kernel=$(fdtget "$kernel" "/configurations/$fit_config" kernel)
[[ $(fdtget "$kernel" "/images/$fit_kernel" compression) == none ]] || die "Unexpected FIT compression"
dumpimage -l "$kernel" > "$report/kernel-fit.txt"

# The selected ImageBuilder recipe places the kernel first and FDT second.
dumpimage -T flat_dt -p 1 -o "$report/device.dtb" "$kernel"
compatible=$(fdtget "$report/device.dtb" / compatible)
[[ $compatible == "$BOARD" ]] || die "Wrong FIT device tree: $compatible"
bootargs=$(fdtget "$report/device.dtb" /chosen bootargs-append)
[[ $bootargs == *'ubi.mtd=ubi root=/dev/ubiblock0_1'* ]] || die "Unexpected UBI boot parameters"
printf '%s\n' "$bootargs" > "$report/device-bootargs.txt"
nand_node='/soc/nand-controller@79b0000/nand@0/partitions/partition@0'
nand_label=$(fdtget "$report/device.dtb" "$nand_node" label)
nand_reg=$(fdtget -t x "$report/device.dtb" "$nand_node" reg)
[[ $nand_label == ubi && $nand_reg == "0 $(printf '%x' "$NAND_BYTES")" ]] ||
    die "Unexpected NAND write target in candidate DTB: $nand_label $nand_reg"
printf '%s: %s %s\n' "$nand_node" "$nand_label" "$nand_reg" > "$report/device-nand.txt"

rescue_dir="$OUT/official-recovery"
if [[ -d $rescue_dir ]]; then
    for rescue in "$rescue_dir/"*.itb; do
        [[ $(fdtget "$rescue" /configurations default) == config@10 ]] ||
            die "Unexpected recovery FIT configuration"
        dumpimage -l "$rescue" > "$report/official-recovery-fit.txt"
    done
fi

apk="$IB_DIR/staging_dir/host/bin/apk"
"$apk" verify --keys-dir "$SIGNING_DIR/public" "$OUT/apks/"*.apk | tee "$report/sdk-apk-verification.txt"

guest_dir=$(mktemp -d "$WORK/guest.XXXXXX")
trap 'sudo -n rm -rf -- "$guest_dir"' EXIT
sudo -n unsquashfs -no-progress -d "$guest_dir/root" "$report/root.squashfs" |
    tee "$report/unsquashfs.txt"
guest="$guest_dir/root"
# The independently runnable upstream init services must all remain disabled.
for service in sing-box xray passwall2_server; do
    if find "$guest/etc/rc.d" -maxdepth 1 -name "S*$service" | grep -q .; then
        die "Standalone service enabled automatically: $service"
    fi
done
test -x "$guest/etc/uci-defaults/zz-r619ac-lite" || die "Missing first-boot defaults"

sudo -n install -m0755 "$(command -v qemu-arm-static)" "$guest/qemu-arm-static"
sudo -n install -m0644 "$ROOT/tests/protocol-outbounds.lua" "$guest/tmp/protocol-outbounds.lua"
sudo -n tee "$guest/tmp/generate-configs" >/dev/null <<'SH'
#!/bin/sh
set -eu
cd /tmp
exec /qemu-arm-static -cpu cortex-a7 /usr/bin/lua /tmp/protocol-outbounds.lua /usr/lib/lua/luci/passwall2 "$1" "$2"
SH
sudo -n chroot "$guest" /qemu-arm-static -cpu cortex-a7 /bin/sh /tmp/generate-configs "${SING_BOX_VERSION%-r*}" "${XRAY_VERSION%-r*}"
for core in sing-box xray; do
    runner="$guest_dir/$core"
    cat > "$runner" <<RUNNER
#!/usr/bin/env bash
exec sudo -n chroot --userspec=0:0 "$guest" /qemu-arm-static -cpu cortex-a7 /bin/sh -c 'cd /tmp; exec /qemu-arm-static -cpu cortex-a7 /usr/bin/$core "\$@"' "$core" "\$@"
RUNNER
    chmod +x "$runner"
done
# The fixture files exist only inside the extracted guest. Pass their basenames.
"$ROOT/scripts/validate-protocols.sh" "$guest_dir" "$guest_dir/sing-box" "$guest_dir/xray" "$report/protocol-config-checks.txt"
rm -f -- "$report/kernel.itb" "$report/root.squashfs" "$report/device.dtb"
