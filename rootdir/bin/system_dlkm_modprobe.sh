#! /vendor/bin/sh
#=============================================================================
# Copyright (c) 2022 Qualcomm Technologies, Inc.
# All Rights Reserved.
# Confidential and Proprietary - Qualcomm Technologies, Inc.
#=============================================================================

# The system module directory is named for the Android and kernel release.
for load_file in /system_dlkm/lib/modules/*/modules.load; do
	[ -r "$load_file" ] || exit 1
	dir=${load_file%/modules.load}
	blocklist=/vendor_dlkm/lib/modules/system_dlkm.modules.blocklist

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

	[ "$#" -eq 0 ] || /vendor/bin/modprobe -b -d "$dir" "$@" || exit 1
done
