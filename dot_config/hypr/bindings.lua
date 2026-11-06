-- Keybindings (Hyprland Lua API, reference: /usr/share/hypr/hyprland.lua + stubs/hl.meta.lua)
--
-- Made for a 60% keyboard: CapsLock is SUPER (keyd, /etc/keyd/default.conf), and no bind
-- needs more than SUPER + one key. Everything rarer lives in a mode:
--
--   SUPER + key       the everyday things (apps, focus, workspaces, close, float…)
--   SUPER + ;         LEADER: then one key (tools, screenshots, wallpaper, lock…); 4s timeout
--   SUPER + M         MOVE mode: hjkl move the window, 1…0 send it to a workspace
--   SUPER + R         RESIZE mode: hjkl resize, Esc / Enter to finish
--
-- In every mode a hint with the keys pops up top-left, and the keys work whether or not
-- Caps is still held. Media keys: hold Tab (keyd) + u/i volume, h/l track, p play, m mute.
--
-- Every bind made with a description shows up in the cheat sheet (SUPER + /),
-- which reads `hyprctl binds -j`. Binds without one are hidden from it.

local mainMod = "SUPER"
local terminal = "xdg-terminal-exec"
local browser = "zen-browser"
local fileManager = "nemo"
local topBar = "waybar"
local shots = "~/Pictures/Screenshots"
local launcherStyle = "~/.config/worf/launcher.css"

-------------------------------------------------------------------------------
-- Helpers
-------------------------------------------------------------------------------

-- bind("Q", dispatcher, "description", { opts }) ; keys get SUPER in front unless they
-- start with "!" (e.g. "!Print" = Print alone).
local function bind(keys, dispatcher, desc, opts)
	opts = opts or {}
	opts.description = desc
	if keys:sub(1, 1) == "!" then
		keys = keys:sub(2)
	else
		keys = mainMod .. " + " .. keys
	end
	hl.bind(keys, dispatcher, opts)
end

local function exec(cmd)
	return hl.dsp.exec_cmd(cmd)
end

-- open a TUI in a floating terminal, or close it if it's already open
local function tui(cmd)
	return exec("pkill -f '^" .. cmd .. "$' || uwsm app -- xdg-terminal-exec --title=floating-tui " .. cmd)
end

-- Modes (submaps) with an on-screen hint and an idle timeout -------------------
local hint -- the hint notification currently shown
local session = 0 -- bumped on every key in a mode; stale timers check it and do nothing

local function leave()
	session = session + 1
	if hint then
		hint:dismiss()
		hint = nil
	end
	hl.dispatch(hl.dsp.submap("reset"))
end

-- (re)start the idle timer: leave the mode after `ms` without a key press
local function arm(name, ms)
	session = session + 1
	local mine = session
	hl.timer(function()
		if session == mine and hl.get_current_submap() == name then
			leave()
		end
	end, { timeout = ms, type = "oneshot" })
end

local modes = {} -- name -> { hint = text, idle = ms }

local function enter(name)
	if hint then
		hint:dismiss()
	end
	hl.dispatch(hl.dsp.submap(name))
	hint = hl.notification.create({ text = modes[name].hint, timeout = 600000, font_size = 13 })
	arm(name, modes[name].idle)
end

-- run a dispatcher, leave the mode first (one-shot keys)
local function once(dispatcher)
	return function()
		leave()
		hl.dispatch(dispatcher)
	end
end

-- run a dispatcher and stay in the mode (repeatable keys); restarts the idle timer
local function stay(name, dispatcher)
	return function()
		hl.dispatch(dispatcher)
		arm(name, modes[name].idle)
	end
end

-- bind a key inside a mode, both bare and with SUPER (Caps still held)
local function mkey(key, fn, desc, opts)
	opts = opts or {}
	hl.bind(key, fn, { description = desc, repeating = opts.repeating })
	hl.bind(mainMod .. " + " .. key, fn, { repeating = opts.repeating })
end

-- Esc / Enter / the mode's own key leave the mode
local function exits(...)
	for _, key in ipairs({ "ESCAPE", "RETURN", ... }) do
		mkey(key, leave)
	end
end

-------------------------------------------------------------------------------
-- Everyday: SUPER + one key
-------------------------------------------------------------------------------
-- Apps & menus
bind("RETURN", exec("uwsm-app -- " .. terminal), "Terminal")
bind("B", exec("uwsm-app -- " .. browser), "Browser")
bind("E", exec("uwsm-app -- " .. fileManager), "File manager")
bind("SPACE", exec("pkill -x worf || ~/.local/bin/worf-apps --style " .. launcherStyle), "App launcher")
bind("X", exec("~/.config/worf/control-menu/control-menu.sh"), "Control menu")
bind("slash", exec("~/.config/worf/keybinds/keybinds.sh"), "Keybind cheat sheet")
bind("V", exec("~/.config/worf/clipboard/clipboard.sh"), "Clipboard history")
bind("N", exec("swaync-client -t -sw"), "Notification panel")
bind("W", exec("pkill -x " .. topBar .. " || setsid -f " .. topBar), "Show / hide waybar")
bind("C", exec("~/.config/waybar/scripts/caffeine.sh toggle"), "Caffeine: keep awake (toggle)")
bind("A", exec("~/.local/bin/kokoro-reader toggle"), "Kokoro: read selection or clipboard / stop")
bind("D", exec("~/.local/bin/kokoro-reader menu"), "Kokoro: voice and stop menu")
bind("SHIFT + A", exec("~/.local/bin/kokoro-switch automatic"), "Kokoro: toggle automatic speech")
bind("SHIFT + S", exec("~/.local/bin/kokoro-switch avatar"), "Angel: show or hide avatar")
bind("backslash", exec("~/.config/worf/control-menu/power-menu.sh"), "Power menu")

-- Windows
bind("BACKSPACE", hl.dsp.window.close(), "Close window")
bind("F", hl.dsp.window.fullscreen({ mode = 1 }), "Maximize (toggle)")
bind("T", hl.dsp.window.float({ action = "toggle" }), "Float / tile (toggle)")
bind("P", hl.dsp.window.pin(), "Pin floating window on all workspaces")
bind("G", hl.dsp.group.toggle(), "Group / ungroup (tabs)")
bind("U", hl.dsp.window.cycle_next({ prev = false }), "Focus next window")

local dirs = {
	-- vim, arrow, direction, resize dx, dy
	{ "H", "LEFT", "left", -40, 0 },
	{ "J", "DOWN", "down", 0, 40 },
	{ "K", "UP", "up", 0, -40 },
	{ "L", "RIGHT", "right", 40, 0 },
}
for _, d in ipairs(dirs) do
	bind(d[1], hl.dsp.focus({ direction = d[3] }), "Focus " .. d[3])
	bind(d[2], hl.dsp.focus({ direction = d[3] }))
end

-- Mouse: SUPER + left drag moves, right drag resizes
bind("mouse:272", hl.dsp.window.drag(), "Drag window", { mouse = true })
bind("mouse:273", hl.dsp.window.resize(), "Resize window with mouse", { mouse = true })

-- Workspaces
for i = 1, 10 do
	local key = tostring(i % 10) -- workspace 10 is key 0
	bind(key, hl.dsp.focus({ workspace = i }), i == 1 and "Go to workspace 1…10 (keys 1…0)" or nil)
end
bind("O", hl.dsp.focus({ workspace = "previous" }), "Other workspace (back and forth)")
bind("period", hl.dsp.focus({ workspace = "e+1" }), "Next workspace")
bind("comma", hl.dsp.focus({ workspace = "e-1" }), "Previous workspace")
bind("mouse_down", hl.dsp.focus({ workspace = "e+1" }), "Next workspace (scroll)")
bind("mouse_up", hl.dsp.focus({ workspace = "e-1" }), "Previous workspace (scroll)")
bind("S", hl.dsp.workspace.toggle_special(), "Scratchpad (toggle)")

-- Mode keys
bind("semicolon", function() enter("leader") end, "LEADER: then one more key")
bind("M", function() enter("move") end, "MOVE mode: hjkl / 1…0")
bind("R", function() enter("resize") end, "RESIZE mode: hjkl")

-------------------------------------------------------------------------------
-- LEADER (SUPER + ;, then one key)
-------------------------------------------------------------------------------
modes.leader = {
	idle = 4000,
	hint = "LEADER   m move · r resize  │  b bluetooth · a audio · n network · t btop · e cameras · space run"
		.. "  │  f fullscreen · c center · j split · g next tab"
		.. "  │  s region · o screen · i window · v record"
		.. "  │  w wallpaper · x next wall · d dnd · ⌫ clip delete · l lock · u reload  │  esc",
}
hl.define_submap("leader", function()
	mkey("M", function() enter("move") end, "Move mode")
	mkey("R", function() enter("resize") end, "Resize mode")

	-- tools
	mkey("B", once(tui("bluetui")), "Bluetooth (bluetui)")
	mkey("A", once(tui("wiremix")), "Audio mixer (wiremix)")
	mkey("N", once(tui("nmtui")), "Network (nmtui)")
	mkey("T", once(tui("btop")), "System monitor (btop)")
	mkey("E", once(exec("~/.local/bin/eagleEye.sh")), "EagleEye cameras (toggle)")
	mkey("SPACE", once(exec("pkill -x worf || ~/.local/bin/worf --show run --style " .. launcherStyle)), "Run command")

	-- window
	mkey("F", once(hl.dsp.window.fullscreen({ mode = 0 })), "Real fullscreen (toggle)")
	mkey("C", once(hl.dsp.window.center()), "Center floating window")
	mkey("J", once(hl.dsp.layout("togglesplit")), "Toggle split direction")
	mkey("G", once(hl.dsp.group.next()), "Next tab in group")

	-- screenshots & recording
	mkey("S", once(exec("hyprshot -m region -o " .. shots)), "Screenshot: region")
	mkey("O", once(exec("hyprshot -m output -m active -o " .. shots)), "Screenshot: whole screen")
	mkey("I", once(exec("hyprshot -m window -m active -o " .. shots)), "Screenshot: window")
	mkey("V", once(exec("~/.config/swaync/scripts/record.sh")), "Screen recording (start / stop)")

	-- desktop & session
	mkey("W", once(exec("~/.config/worf/wallpaper/wallpaper-picker.sh")), "Wallpaper picker")
	mkey("X", once(exec("~/.config/worf/wallpaper/wallpaper.sh next")), "Next wallpaper")
	mkey("D", once(exec("swaync-client -d -sw")), "Do-not-disturb (toggle)")
	mkey("BACKSPACE", once(exec("~/.config/worf/clipboard/clipboard.sh delete")), "Delete from clipboard history")
	mkey("L", once(exec("hyprlock")), "Lock screen")
	mkey("U", once(hl.dsp.reload_config()), "Reload Hyprland config")

	exits("semicolon")
end)

-------------------------------------------------------------------------------
-- MOVE mode (SUPER + M): hjkl move, numbers send to a workspace
-------------------------------------------------------------------------------
modes.move = {
	idle = 8000,
	hint = "MOVE   h j k l move window  │  1…0 send + follow · shift 1…0 send, stay here · s scratchpad  │  esc / enter done",
}
hl.define_submap("move", function()
	for _, d in ipairs(dirs) do
		local move = stay("move", hl.dsp.window.move({ direction = d[3] }))
		mkey(d[1], move, "Move window " .. d[3])
		mkey(d[2], move)
	end
	for i = 1, 10 do
		local key = tostring(i % 10)
		local first = i == 1
		mkey(key, once(hl.dsp.window.move({ workspace = i, follow = true })), first and "Send window to workspace 1…10 and follow" or nil)
		mkey("SHIFT + " .. key, once(hl.dsp.window.move({ workspace = i, follow = false })), first and "Send window to workspace 1…10, stay here" or nil)
	end
	mkey("S", once(hl.dsp.window.move({ workspace = "special" })), "Send window to scratchpad")
	exits("M")
end)

-------------------------------------------------------------------------------
-- RESIZE mode (SUPER + R): hjkl resize (hold to keep going), shift = small steps
-------------------------------------------------------------------------------
modes.resize = {
	idle = 8000,
	hint = "RESIZE   h j k l resize (hold to repeat) · shift + h j k l small steps  │  esc / enter done",
}
hl.define_submap("resize", function()
	for _, d in ipairs(dirs) do
		local big = stay("resize", hl.dsp.window.resize({ x = d[4], y = d[5], relative = true }))
		local small = stay("resize", hl.dsp.window.resize({ x = d[4] / 4, y = d[5] / 4, relative = true }))
		mkey(d[1], big, "Resize window (" .. d[3] .. ")", { repeating = true })
		mkey(d[2], big, nil, { repeating = true })
		mkey("SHIFT + " .. d[1], small, nil, { repeating = true })
	end
	exits("R")
end)

-------------------------------------------------------------------------------
-- Hardware keys (keyd's Tab layer sends these too). Work on the lock screen.
-------------------------------------------------------------------------------
local held = { locked = true, repeating = true }
local locked = { locked = true }
bind("!XF86PowerOff", exec("~/.config/worf/control-menu/power-menu.sh"), "Power menu")
bind("!XF86AudioRaiseVolume", exec("swayosd-client --output-volume raise"), "Volume up", held)
bind("!XF86AudioLowerVolume", exec("swayosd-client --output-volume lower"), "Volume down", held)
bind("!XF86AudioMute", exec("swayosd-client --output-volume mute-toggle"), "Mute", locked)
bind("!XF86AudioMicMute", exec("swayosd-client --input-volume mute-toggle"), "Mic mute", locked)
bind("!XF86MonBrightnessUp", exec("swayosd-client --brightness raise"), nil, held)
bind("!XF86MonBrightnessDown", exec("swayosd-client --brightness lower"), nil, held)
bind("!XF86AudioNext", exec("playerctl next"), "Next track", locked)
bind("!XF86AudioPrev", exec("playerctl previous"), "Previous track", locked)
bind("!XF86AudioPlay", exec("playerctl play-pause"), "Play / pause", locked)
bind("!XF86AudioPause", exec("playerctl play-pause"), nil, locked)

-- Print key (other keyboards / remote sessions); on the 60% use LEADER s / o / i
bind("!Print", exec("hyprshot -m output -m active -o " .. shots), "Screenshot: screen")
bind("Print", exec("hyprshot -m region -o " .. shots), "Screenshot: region")

-------------------------------------------------------------------------------
-- Submap "menu": active only while a control-menu.sh menu is open (the script enters
-- and leaves it). Right-click anywhere (long-press in Moonlight) closes the menu,
-- since phone keyboards have no Esc and Worf keeps the keyboard while open.
-------------------------------------------------------------------------------
hl.define_submap("menu", function()
	hl.bind("mouse:273", exec("pkill -x worf"))
end)
