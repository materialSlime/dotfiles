#!/bin/bash
# Keybind cheat sheet (SUPER + /): lists every Hyprland bind that has a description
# (bind(..., "desc") in ~/.config/hypr/bindings.lua), read live from `hyprctl binds -j`.
# Type to filter; Enter or Esc closes it. Pressing SUPER + / again also closes it.

pkill -x worf && exit 0

# modmask bits: SHIFT 1, CTRL 4, ALT 8, SUPER 64
list=$(hyprctl binds -j | jq -r '
	def mods: [
		(if (.modmask / 64 | floor) % 2 == 1 then "SUPER" else empty end),
		(if (.modmask / 1  | floor) % 2 == 1 then "SHIFT" else empty end),
		(if (.modmask / 4  | floor) % 2 == 1 then "CTRL"  else empty end),
		(if (.modmask / 8  | floor) % 2 == 1 then "ALT"   else empty end)
	];
	def keyname: {
		"mouse:272": "Left drag", "mouse:273": "Right drag",
		"mouse_down": "Scroll down", "mouse_up": "Scroll up",
		"slash": "/", "grave": "`", "period": ".", "comma": ",",
		"RETURN": "Enter", "ESCAPE": "Esc", "SPACE": "Space", "TAB": "Tab",
		"semicolon": ";", "BACKSPACE": "Backspace", "backslash": "\\"
	}[.key] // .key;
	def mode: {
		"": "", "leader": "SUPER + ;  →  ", "move": "SUPER + M  →  ", "resize": "SUPER + R  →  "
	}[.submap];
	.[] | select(.has_description and mode != null)
	| "\(.description)   ·   \(mode)\(mods + [keyname] | join(" + "))"')

printf '%s\n' "$list" | ~/.local/bin/worf --show dmenu --prompt "Keybinds" >/dev/null
