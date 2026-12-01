-- Global Variables
shell = "/bin/zsh"
terminal = "kitty"
fileManager = "yazi"
editor = "nvim"
menu = "walker"

-- Helper for optional modules
local function require_optional(name)
	if package.searchpath(name, package.path) then return require(name) end
end

-- Load modules
require("monitors")
require("input")
require("bindings")
require("looknfeel")
require("envs")
require_optional("sys_envs")
require("autostart")
require("workspaces")

-- Window Rules
hl.window_rule({ suppress_event = "maximize", match = { class = ".*" } })

-- Fix some dragging issues with XWayland
hl.window_rule({
	no_focus = true,
	match = {
		class = "^$",
		title = "^$",
		xwayland = true,
		float = true,
		fullscreen = false,
		pin = false,
	},
})

-- Hyprland-run windowrule
hl.window_rule({
	move = "20 monitor_h-120",
	float = true,
	match = { class = "hyprland-run" },
})

-- Group Zathura PDF windows together into tabs
-- NOTE: To disable automatic tab grouping, simply comment out the following
-- hl.window_rule rule (prefix with --). Manual grouping with SUPER + W remains available.
hl.window_rule({
	group = "set",
	match = { class = "org\\.pwmt\\.zathura" },
})

-- Obsidian Scratchpad (SUPER + O): zentriertes Floating-Fenster im Special Workspace
hl.window_rule({
	workspace = "special:obsidian",
	float = true,
	size = "(monitor_w*0.85) (monitor_h*0.85)",
	center = true,
	match = { class = "obsidian-notes" },
})

hl.config({
	input = {
		touchdevice = {
			output = "eDP-1", -- Replace $monitor0 with your desired monitor (e.g., $monitor1, HDMI-A-1)
			transform = 0, -- Adjust if needed for rotation
		},
		tablet = {
			output = "eDP-1", -- Applies to pen input if used
			transform = 0,
		},
	},
	xwayland = {
		force_zero_scaling = true,
	},
})

-- Added by hyprmoncfg: its generated monitor rules load last, so nothing before this can override the applied layout.
do local path = os.getenv("HOME") .. "/.config/hypr/hyprmoncfg-monitors.lua"; local file = io.open(path, "r"); if file then file:close(); dofile(path) end end
