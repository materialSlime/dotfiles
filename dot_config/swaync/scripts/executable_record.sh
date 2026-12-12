#!/usr/bin/env bash
# Screen recording toggle for the swaync panel (gpu-screen-recorder).
#   record.sh         start: focused monitor + desktop audio -> ~/Videos/Recordings
#                     (running again stops it; SIGINT makes gpu-screen-recorder finish the file)
#   record.sh status  prints true/false for the toggle button's update-command
# An idle inhibitor follows the recorder's lifetime, so hypridle does not start the
# screensaver, lock or suspend until recording finishes. Explicit sleep still works.

dir="$HOME/Videos/Recordings"
settings="${XDG_STATE_HOME:-$HOME/.local/state}/screen-recording"
running() { pgrep -f '^gpu-screen-recorder' >/dev/null; }

if [[ ${1:-} == status ]]; then
  running && echo true || echo false
  exit 0
fi

if running; then
  pkill -INT -f '^gpu-screen-recorder'
  notify-send -a "REC" "Recording saved" "$dir"
  exit 0
fi

mkdir -p "$dir"
monitor=$(cat "$settings/monitor" 2>/dev/null)
fps=$(cat "$settings/fps" 2>/dev/null)
audio=$(cat "$settings/audio" 2>/dev/null)
quality=$(cat "$settings/quality" 2>/dev/null)
case "$fps" in 30|60|120) ;; *) fps=60 ;; esac
case "$audio" in output|input|both|none) ;; *) audio=output ;; esac
case "$quality" in medium|high|very_high|ultra) ;; *) quality=very_high ;; esac
if [[ -z $monitor || $monitor == focused ]]; then
  mon=$(hyprctl activeworkspace -j | jq -r '.monitor // empty')
else
  mon=$monitor
  if ! hyprctl monitors -j | jq -e --arg name "$mon" 'any(.[]; .name == $name)' >/dev/null; then
    notify-send -a REC "Recording not started" "Selected monitor $mon is not connected"
    exit 1
  fi
fi
if [[ -z $mon ]]; then
  notify-send -a REC "Recording not started" "Could not find the focused monitor"
  exit 1
fi
audio_args=()
case "$audio" in
  output) audio_args=(-a default_output) ;;
  input) audio_args=(-a default_input) ;;
  both) audio_args=(-a 'default_output|default_input') ;;
esac
swaync-client -cp >/dev/null
sleep 0.4
setsid -f systemd-inhibit --what=idle --who="Screen recording" \
  --why="Recording in progress" --mode=block \
  gpu-screen-recorder -w "$mon" -f "$fps" -q "$quality" "${audio_args[@]}" \
  -o "$dir/rec-$(date +%F_%H-%M-%S).mp4" >/dev/null 2>&1
notify-send -a "REC" "Recording $mon" "Open the panel and press record again to stop"
