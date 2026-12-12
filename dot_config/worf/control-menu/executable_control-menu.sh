#!/bin/bash
# Control menu: the everyday keybind actions, reachable with a mouse or touch.
# Made for streaming to Moonlight on a phone, where Super/Alt/F-keys don't exist.
#
#   control-menu.sh              open the menu (waybar 󰍜 button, SUPER+X)
#   control-menu.sh <action>     run one action directly, e.g. "close", "ws 3", "movews 2"
#
# Window actions apply to the focused window: tap a window first, then open the menu.

# Navigation:
#   tap an item                  run it, or open its submenu (items ending in ›)
#   right-click / long-press     in a submenu: back to the main menu; in the main menu: close
#   Esc                          same as right-click
#   tap the 󰍜 button again       close everything, from any level
#
# Right-click and the button both close Worf, so the script sees an empty choice either
# way. The button leaves a marker file first; an empty choice WITH the marker means
# "close everything", WITHOUT it means "go back".
MARK=${XDG_RUNTIME_DIR:-/tmp}/control-menu.closing
if pgrep -x worf >/dev/null; then
	touch "$MARK"
	pkill -x worf
	exit 0
fi
rm -f "$MARK"

STYLE=~/.config/worf/style.css
SHOTS=~/Pictures/Screenshots
RECORD=~/.config/swaync/scripts/record.sh
RECORD_SETTINGS=${XDG_STATE_HOME:-$HOME/.local/state}/screen-recording

d() { hyprctl dispatch "$1" >/dev/null; }

# menu PROMPT ITEM... -> prints the chosen item (empty if dismissed)
menu() {
	local prompt=$1
	shift
	printf '%s\n' "$@" | menu_stdin "$prompt"
}

# menu_stdin PROMPT -> same, items read one per line from stdin
# While Worf is open, Hyprland is switched to the "menu" submap (bindings.lua), where a
# right-click anywhere closes the menu: phones have no Esc key, and Worf keeps the
# keyboard while open. The trap switches back even if the script is killed.
menu_stdin() {
	d 'hl.dsp.submap("menu")'
	~/.local/bin/worf --show dmenu --style "$STYLE" --prompt "$1"
	d 'hl.dsp.submap("reset")'
}
trap 'd "hl.dsp.submap(\"reset\")"' EXIT

# A submenu came back empty: go back to the main menu (return 1), unless the 󰍜 button
# was tapped, in which case close everything.
back() {
	[ -e "$MARK" ] && exit 0
	return 1
}

# App launcher uses the same back/close behavior and launches through UWSM.
apps_menu() {
	local status
	d 'hl.dsp.submap("menu")'
	~/.local/bin/worf-apps --style "$STYLE" --prompt "Open app"
	status=$?
	d 'hl.dsp.submap("reset")'
	return "$status"
}

# Power submenu; Shutdown and Reboot ask for confirmation. Dismissing the confirmation
# returns to this menu; dismissing this menu returns 1 (back to the main menu).
power_menu() {
	local p
	while true; do
		p=$(menu "Power" "󰐥  Shutdown" "󰜉  Reboot" "󰌾  Lock" "󰗽  Logout" "󰤄  Suspend")
		[ -z "$p" ] && return 1
		case "$p" in
		*Shutdown | *Reboot)
			if [ "$(menu "Confirm ${p##* }?" "Yes" "No")" != "Yes" ]; then
				[ -e "$MARK" ] && exit 0 # 󰍜/⏻ tapped: close everything
				continue                  # No / back: show the power menu again
			fi
			if [ "${p##* }" = Shutdown ]; then systemctl poweroff; else systemctl reboot; fi
			;;
		*Lock) hyprlock ;;
		*Logout) uwsm stop ;;
		*Suspend) ~/.config/hypr/Scripts/safe-suspend.sh ;;
		esac
		return 0
	done
}

# Settings apply to the next recording. Store each value as data, never shell code.
recording_settings() {
	local choice value current monitors monitor fps audio quality
	while true; do
		monitor=$(cat "$RECORD_SETTINGS/monitor" 2>/dev/null); monitor=${monitor:-focused}
		fps=$(cat "$RECORD_SETTINGS/fps" 2>/dev/null); fps=${fps:-60}
		audio=$(cat "$RECORD_SETTINGS/audio" 2>/dev/null); audio=${audio:-output}
		quality=$(cat "$RECORD_SETTINGS/quality" 2>/dev/null); quality=${quality:-very_high}
		choice=$(menu "Recording settings" "Monitor: $monitor ›" "Frame rate: $fps FPS ›" "Audio: $audio ›" "Quality: $quality ›")
		[ -z "$choice" ] && { [ -e "$MARK" ] && return 1; return 0; }
		case "$choice" in
		"Monitor:"*)
			monitors=$(hyprctl monitors -j | jq -r '.[].name')
			value=$( { printf '%s\n' "Focused monitor"; printf '%s\n' "$monitors" | sed '/^$/d'; } | menu_stdin "Recording monitor")
			[ -z "$value" ] && { [ -e "$MARK" ] && return 1; continue; }
			if [ "$value" = "Focused monitor" ]; then value=focused
			elif ! printf '%s\n' "$monitors" | grep -Fxq -- "$value"; then continue; fi
			current=monitor ;;
		"Frame rate:"*)
			value=$(menu "Frame rate" 30 60 120)
			[ -z "$value" ] && { [ -e "$MARK" ] && return 1; continue; }
			case "$value" in 30|60|120) ;; *) continue ;; esac
			current=fps ;;
		"Audio:"*)
			value=$(menu "Audio" "Desktop audio" "Microphone" "Desktop and microphone" "No audio")
			[ -z "$value" ] && { [ -e "$MARK" ] && return 1; continue; }
			case "$value" in
			"Desktop audio") value=output ;; "Microphone") value=input ;;
			"Desktop and microphone") value=both ;; "No audio") value=none ;; *) continue ;;
			esac
			current=audio ;;
		"Quality:"*)
			value=$(menu "Quality" "Medium" "High" "Very high (default)" "Ultra")
			[ -z "$value" ] && { [ -e "$MARK" ] && return 1; continue; }
			case "$value" in
			Medium) value=medium ;; High) value=high ;; "Very high (default)") value=very_high ;;
			Ultra) value=ultra ;; *) continue ;;
			esac
			current=quality ;;
		*) continue ;;
		esac
		mkdir -p "$RECORD_SETTINGS" && printf '%s\n' "$value" > "$RECORD_SETTINGS/$current"
	done
}

recording_menu() {
	local choice toggle
	while true; do
		if [ "$("$RECORD" status)" = true ]; then toggle="Stop and save"; else toggle="Start recording"; fi
		choice=$(menu "Screen recording" "$toggle" "Open recordings folder" "Recording settings ›")
		[ -z "$choice" ] && return 1
		case "$choice" in
		"Start recording"|"Stop and save") "$RECORD"; return ;;
		"Open recordings folder") mkdir -p "$HOME/Videos/Recordings" && xdg-open "$HOME/Videos/Recordings"; return ;;
		"Recording settings ›") recording_settings || return 1 ;;
		esac
	done
}

pick_workspace() {
	menu "$1" 1 2 3 4 5 6 7 8 9 10 | tr -dc '0-9'
}

# List open windows as "workspace │ class │ title", focus the chosen one.
# Returns 1 if the list was dismissed (so the caller can go back).
switch_window() {
	local list choice addr
	# one line per window; the address is kept at the end and hidden from the menu
	list=$(hyprctl clients -j | jq -r '
		sort_by(.workspace.id)[] | select(.mapped)
		| "\(.workspace.name) │ \(.class) │ \(.title[0:60]) │\(.address)"')
	[ -z "$list" ] && return 0
	choice=$(printf '%s\n' "$list" | sed 's/ │0x[0-9a-f]*$//' | menu_stdin "Switch to window")
	[ -z "$choice" ] && return 1
	# match the chosen visible text back to its address
	addr=$(printf '%s\n' "$list" | grep -F -- "$choice │0x" | head -1 | grep -o '0x[0-9a-f]*$')
	[ -n "$addr" ] && d "hl.dsp.focus({ window = \"address:$addr\" })"
}

run() {
	case "$1" in
	apps) apps_menu ;;
	windows) switch_window ;;
	close) d 'hl.dsp.window.close()' ;;
	maximize) d 'hl.dsp.window.fullscreen({ mode = 1 })' ;;
	fullscreen) d 'hl.dsp.window.fullscreen({ mode = 0 })' ;;
	float) d 'hl.dsp.window.float({ action = "toggle" })' ;;
	pin) d 'hl.dsp.window.pin()' ;;
	next) d 'hl.dsp.window.cycle_next()' ;;
	ws\ *) d "hl.dsp.focus({ workspace = ${1#ws } })" ;;
	movews\ *) d "hl.dsp.window.move({ workspace = ${1#movews } })" ;;
	move\ *) d "hl.dsp.window.move({ direction = \"${1#move }\" })" ;;
	scratchpad) d 'hl.dsp.workspace.toggle_special()' ;;
	to-scratchpad) d 'hl.dsp.window.move({ workspace = "special" })' ;;
	clipboard) ~/.config/worf/clipboard/clipboard.sh ;;
	kokoro) ~/.local/bin/kokoro-reader menu --return-on-dismiss ;;
	shot-screen) hyprshot -m output -m active -o "$SHOTS" ;;
	shot-window) hyprshot -m window -m active -o "$SHOTS" ;;
	shot-region) hyprshot -m region -o "$SHOTS" ;;
	notifications) swaync-client -t -sw ;;
	bar) pkill -x waybar || setsid -f waybar ;;
	power | power-menu) power_menu ;; # power-menu.sh is a wrapper for this
	*) return 1 ;;
	esac
}

# Direct action from the command line
if [ -n "$1" ]; then
	run "$*"
	exit
fi

# Each submenu returns 1 on dismissal, so its caller can show the parent again.
window_menu() {
 local choice dir
 while true; do
  choice=$(menu "Windows" "󰅖  Close window" "󰊓  Maximize (toggle)" "󰍉  Fullscreen (toggle)" "󰉧  Float / tile (toggle)" "󰐃  Pin on all workspaces" "󰒮  Focus next window" "󰆾  Move window ›")
  [ -z "$choice" ] && return 1
  case "$choice" in
   *"Close window") run close ;; *"Maximize"*) run maximize ;; *"Fullscreen"*) run fullscreen ;;
   *"Float / tile"*) run float ;; *"Pin on all"*) run pin ;; *"Focus next"*) run next ;;
   *"Move window"*)
    dir=$(menu "Move window" "󰁍  left" "󰁔  right" "󰁝  up" "󰁅  down" | awk '{print $NF}')
    [ -z "$dir" ] && { [ -e "$MARK" ] && return 1; continue; }
    run "move $dir" ;;
   *) continue ;;
  esac
  return 0
 done
}

workspace_menu() {
 local choice n
 while true; do
  choice=$(menu "Workspaces" "󰕰  Go to workspace ›" "󰁔  Move window to workspace ›" "󰘔  Scratchpad (toggle)" "󰆓  Send window to scratchpad")
  [ -z "$choice" ] && return 1
  case "$choice" in
   *"Go to workspace"*)
    n=$(pick_workspace "Go to workspace")
    [ -z "$n" ] && { [ -e "$MARK" ] && return 1; continue; }
    run "ws $n" ;;
   *"Move window to workspace"*)
    n=$(pick_workspace "Move window to workspace")
    [ -z "$n" ] && { [ -e "$MARK" ] && return 1; continue; }
    run "movews $n" ;;
   *"Scratchpad (toggle)") run scratchpad ;;
   *"Send window to scratchpad") run to-scratchpad ;;
   *) continue ;;
  esac
  return 0
 done
}

capture_menu() {
 local choice shot
 while true; do
  choice=$(menu "Capture" "󰄀  Screenshot ›" "󰻃  Screen recording ›")
  [ -z "$choice" ] && return 1
  case "$choice" in
   *"Screenshot"*)
    shot=$(menu "Screenshot" "󰍹  Whole screen" "󰖯  Focused window" "󰩭  Select region")
    case "$shot" in
     *screen) run shot-screen ;; *window) run shot-window ;; *region) run shot-region ;;
     *) [ -e "$MARK" ] && return 1; continue ;;
    esac ;;
   *"Screen recording"*) recording_menu || { [ -e "$MARK" ] && return 1; continue; } ;;
   *) continue ;;
  esac
  return 0
 done
}

desktop_menu() {
 local choice
 while true; do
  choice=$(menu "Desktop" "󰅌  Clipboard history" "󰓃  Kokoro reader ›" "󰂚  Notifications" "󰍜  Show / hide bar")
  [ -z "$choice" ] && return 1
  case "$choice" in
   *"Clipboard history") run clipboard ;;
   *"Kokoro reader"*) run kokoro || { [ -e "$MARK" ] && return 1; continue; } ;;
   *"Notifications") run notifications ;; *"Show / hide bar") run bar ;;
   *) continue ;;
  esac
  return 0
 done
}

main_menu() {
 menu "Control" \
  "󰀻  Open app" \
  "󰖯  Switch to window" \
  "󰖯  Windows ›" \
  "󰕰  Workspaces ›" \
  "󰄀  Capture ›" \
  "󰍜  Desktop ›" \
  "󰐥  Power ›"
}

while true; do
 choice=$(main_menu)
 [ -z "$choice" ] && exit 0
 case "$choice" in
  *"Open app") apps_menu || { back; continue; } ;;
  *"Switch to window") switch_window || { back; continue; } ;;
  *"Windows ›") window_menu || { back; continue; } ;;
  *"Workspaces ›") workspace_menu || { back; continue; } ;;
  *"Capture ›") capture_menu || { back; continue; } ;;
  *"Desktop ›") desktop_menu || { back; continue; } ;;
  *"Power ›") power_menu || { back; continue; } ;;
  *) continue ;;
 esac
 exit 0
done
