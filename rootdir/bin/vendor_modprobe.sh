#! /vendor/bin/sh
#=============================================================================
# Copyright (c) 2019-2022 Qualcomm Technologies, Inc.
# All Rights Reserved.
# Confidential and Proprietary - Qualcomm Technologies, Inc.
#=============================================================================

dir=/vendor_dlkm/lib/modules
[ -d "$dir" ] || dir=/vendor/lib/modules
[ -d "$dir" ] || exit 1

audio=legacy
[ "$(/vendor/bin/getprop ro.boot.audio)" != audioreach ] || audio=ar

blocked=" "
for bf in "$dir/modules.blocklist" "$dir/modules.audio.$audio.blocklist"; do
	[ -f "$bf" ] || continue
	while read -r directive module rest; do
		[ "$directive" != blocklist ] || blocked="$blocked${module//-/_} "
	done < "$bf" || exit 1
done

set --
if [ -s "$dir/modules.load" ]; then
	while read -r module rest; do
		case "$module" in ''|'#'*) continue ;; esac
		name=${module%.ko}
		case "$blocked" in *" ${name//-/_} "*) continue ;; esac
		set -- "$@" "$module"
	done < "$dir/modules.load" || exit 1
else
	for f in "$dir"/*.ko; do
		[ -e "$f" ] || continue
		module=${f##*/}
		name=${module%.ko}
		case "$blocked" in *" ${name//-/_} "*) continue ;; esac
		set -- "$@" "$module"
	done
fi

if [ "$#" -gt 0 ] && ! /vendor/bin/modprobe -b -d "$dir" "$@"; then
	/vendor/bin/setprop vendor.all.modules.ready 0
	exit 1
fi
exec /vendor/bin/setprop vendor.all.modules.ready 1
