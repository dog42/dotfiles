-- workspaces configurations (currently empty)
hl.workspace_rule({ workspace = "1", monitor = "DP-8"})
hl.workspace_rule({ workspace = "2", monitor = "DP-7"})
hl.workspace_rule({ workspace = "3", monitor = "eDP-1"})
hl.on("workspace.created", function(ws)
	if ws.addressable_name == "special:obsidian" and ws.is_empty then
		hl.exec_cmd(terminal .. " --class obsidian-notes -e env OBSIDIAN_SCRATCHPAD=1 nvim")
	end
end)