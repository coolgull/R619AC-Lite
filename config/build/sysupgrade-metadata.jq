# fwtool_check_image uses the legacy list for 1.0 and the versioned list
# for other compatibility versions. Never treat the warning as a device ID.
.compat_version == $compat
and (if .compat_version == "1.0" then .supported_devices else .new_supported_devices end) == [$board]
and .version.board == $profile
and .version.target == $target
and .version.version == $release
