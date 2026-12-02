# OpenWrt's ipv4.sh provides validated numeric addresses and masks.
r619ac_subnets_overlap() {
    local lhs="$1" rhs="$2" a b amask bmask mask
    str2ip a "${lhs%/*}" && str2ip b "${rhs%/*}" || return 1
    prefix2netmask amask "${lhs#*/}" && prefix2netmask bmask "${rhs#*/}" || return 1
    mask=$((amask & bmask))
    [ "$((a & mask))" -eq "$((b & mask))" ]
}
