#!/bin/bash
# Suspend without crashing Hyprland.
#
# A screen recording left running keeps the RX 570's video encoder (VCE) busy. amdgpu
# can't suspend it, so on wake the encoder hangs, the GPU resets, VRAM is lost and
# Hyprland aborts; start-hyprland then brings it back in safe mode (2026-11-12).
# So: stop gpu-screen-recorder (SIGINT makes it finish the file), wait until it's gone,
# and only then suspend.
#
#   safe-suspend.sh          stop any recording, then suspend   (hypridle, hyprlock, control menu)
#   safe-suspend.sh --stop   only stop recording                (hypridle before_sleep_cmd: catches
#                                                                 any other way of suspending)

pat='^gpu-screen-recorder'

if pgrep -f "$pat" >/dev/null; then
	pkill -INT -f "$pat"
	# up to 3s to write the file and exit
	for _ in $(seq 30); do
		pgrep -f "$pat" >/dev/null || break
		sleep 0.1
	done
	# still there: kill it rather than suspend with the encoder busy
	pkill -KILL -f "$pat" && sleep 0.3
	notify-send -a REC "Recording stopped before sleep" "Saved in ~/Videos/Recordings"
fi

[ "$1" = --stop ] && exit 0
exec systemctl suspend
