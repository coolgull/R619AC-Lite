#!/usr/bin/env bash
source "$(dirname -- "$0")/common.sh"
need curl jq sort git
report="$OUT/update-report.md"
tmp=$(mktemp -d "$WORK/update.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
{
    printf '# 上游版本检查\n\n'
    printf '检查日期（UTC）：%s\n\n' "$(date -u +%F)"
    printf '| 组件 | 当前锁定 | 最新稳定来源 |\n| --- | --- | --- |\n'
    download 'https://api.github.com/repos/immortalwrt/immortalwrt/tags?per_page=100' "$tmp/iw.json"
    latest=$(jq -r '.[].name | select(test("^v[0-9]+\\.[0-9]+\\.[0-9]+$"))' "$tmp/iw.json" | sort -V | tail -n 1)
    [[ -n $latest ]] || die "Cannot determine stable ImmortalWrt tags"
    printf '| ImmortalWrt | v%s | %s |\n' "$IW_VERSION" "$latest"
    for row in \
        "Openwrt-Passwall/openwrt-passwall2 $PW2_TAG" \
        "SagerNet/sing-box v${SING_BOX_VERSION%-r*}" \
        "XTLS/Xray-core v${XRAY_VERSION%-r*}" \
        "zerotier/ZeroTierOne ${ZEROTIER_VERSION%-r*}"; do
        read -r repo pinned <<<"$row"
        download "https://api.github.com/repos/$repo/releases/latest" "$tmp/release.json"
        tag=$(jq -er '.tag_name | select(test("^[a-zA-Z0-9._-]+$"))' "$tmp/release.json")
        printf '| %s | %s | %s |\n' "$repo" "$pinned" "$tag"
    done
    printf '\n测试构建使用已审查的锁定版本。表内的更新需要单独审查依赖、协议和 ABI。\n'
} > "$tmp/update-report.md"
mv "$tmp/update-report.md" "$report"
cat "$report"
