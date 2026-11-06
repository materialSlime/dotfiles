hl.window_rule({
	name = "Center floating tui",
	match = {
		title = "floating-tui",
	},
	float = true,
	center = true,
})

hl.window_rule({
	name = "Screensaver Overlay",
	match = {
		title = "custom-screensaver",
	},
	float = true,
	fullscreen = 1,
	center = true,
})

hl.window_rule({
	name = "Picture in picture",
	match = {
		title = "Picture-in-Picture|Picture in picture",
	},
	opaque = 1,
	float = true,
	pin = true,
})

hl.layer_rule({
	name = "Stable launcher menus",
	match = { namespace = "^worf$" },
	no_anim = true,
})

hl.layer_rule({
	name = "BlurNC",
	match = {
		namespace = "swaync-control-center|swaync-notification-window",
	},
	blur = true,
	ignore_alpha = false,
	animation = "slide right",
})

hl.window_rule({
	name = "Float modal dialogs",
	match = { modal = true },
	float = true,
	center = true,
})

hl.window_rule({
	name = "Float file pickers",
	match = { title = "^(Open|Save|Select|Choose).*|.*(Open File|Save As|File Upload).*" },
	float = true,
	center = true,
	size = "900 600",
})

hl.window_rule({
	name = "Portal file chooser",
	match = { class = "xdg-desktop-portal-gtk" },
	float = true,
	center = true,
	size = "900 600",
})

hl.window_rule({
	name = "Polkit prompt",
	match = { class = "polkit-gnome-authentication-agent-1" },
	float = true,
	center = true,
	pin = true,
})

hl.window_rule({
	name = "Float Utilities",
	match = {
		class = "org.gnome.Calculator|org.gnome.FileRoller|nwg-look|Bitwarder|imv",
	},
	float = true,
})

hl.window_rule({
	name = "Opaque Media",
	match = {
		class = "zen|chromium|blender|mpv|imv",
	},
	opaque = true,
})

hl.workspace_rule({
	workspace = 6,
	layout = "master",
})

hl.window_rule({
	name = "EagleEye cameras",
	match = {
		title = "^EagelEye.*",
	},
	workspace = "6 silent",
})

-- Zen popups (extension windows, Audible player) open titled "Zen Browser" and get
-- their real title ~0.6 s later. Static rules like float only run at map time, so
-- they can't match it. Only windows under 3 s old count, so a tab title can't float
-- a normal browser window.
local zen_popup_titles = { "^Audible Cloud Player", "^Extension: ", "^moz%-extension://" }
local zen_new = {}

local function float_zen_popup(w)
	if not zen_new[w.address] then
		return
	end
	for _, pattern in ipairs(zen_popup_titles) do
		if w.title:find(pattern) then
			zen_new[w.address] = nil
			hl.dispatch(hl.dsp.window.float({ action = "enable", window = w }))
			hl.dispatch(hl.dsp.window.resize({ x = 1000, y = 700, window = w }))
			hl.dispatch(hl.dsp.window.center({ window = w }))
			return
		end
	end
end

hl.on("window.open", function(w)
	if w.class ~= "zen" then
		return
	end
	local address = w.address
	zen_new[address] = true
	hl.timer(function()
		zen_new[address] = nil
	end, { timeout = 3000, type = "oneshot" })
	float_zen_popup(w)
end)

hl.on("window.title", float_zen_popup)
