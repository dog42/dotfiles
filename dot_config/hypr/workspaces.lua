-- workspaces configurations (currently empty)
hl.workspace_rule({ workspace = "1", monitor = "DP-8"})
hl.workspace_rule({ workspace = "2", monitor = "DP-7"})
hl.workspace_rule({ workspace = "3", monitor = "eDP-1"})
hl.workspace_rule({
	workspace = "special:obsidian",
	on_created_empty = terminal .. " --class obsidian-notes -e env OBSIDIAN_SCRATCHPAD=1 nvim",
})