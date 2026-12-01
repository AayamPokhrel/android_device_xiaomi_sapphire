#! /vendor/bin/sh
#=============================================================================
# Copyright (c) 2019-2022 Qualcomm Technologies, Inc.
# All Rights Reserved.
# Confidential and Proprietary - Qualcomm Technologies, Inc.
#=============================================================================

dir=/vendor_dlkm/lib/modules
[ -r "$dir/modules.load" ] || dir=/vendor/lib/modules
[ -r "$dir/modules.load" ] || exit 1

audio=legacy
[ "$(/vendor/bin/getprop ro.boot.audio)" != audioreach ] || audio=ar
blocklist="$dir/modules.audio.$audio.blocklist"

blocked=" "
if [ -f "$blocklist" ]; then
	while read -r directive module rest; do
		[ "$directive" != blocklist ] || blocked="$blocked${module//-/_} "
	done < "$blocklist" || exit 1
fi

set --
while read -r module rest; do
	case "$module" in ''|'#'*) continue ;; esac
	name=${module%.ko}
	case "$blocked" in *" ${name//-/_} "*) continue ;; esac
	set -- "$@" "$module"
done < "$dir/modules.load" || exit 1

if [ "$#" -gt 0 ] && ! /vendor/bin/modprobe -b -d "$dir" "$@"; then
	/vendor/bin/setprop vendor.all.modules.ready 0
	exit 1
fi
exec /vendor/bin/setprop vendor.all.modules.ready 1
