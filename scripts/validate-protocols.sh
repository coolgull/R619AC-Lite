#!/usr/bin/env bash
set -Eeuo pipefail
if [[ $# != 4 ]]; then
    echo "Usage: $0 <fixture-directory> <sing-box runner> <xray runner> <report>" >&2
    exit 2
fi
fixtures=$1
sing=$2
xray=$3
report=$4
cd "$fixtures"
{
    "$sing" version
    "$xray" version
    for name in anytls hysteria2 tuic; do
        "$sing" check -c "$name.json"
        echo "PASS: $name"
    done
    for name in reality-vision xhttp shadowsocks trojan vmess; do
        "$xray" run -test -config "$name.json"
        echo "PASS: $name"
    done
} 2>&1 | tee "$report"
