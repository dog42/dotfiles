-- AUTOSTART

hl.on("hyprland.start", function()
    -- unlock kwallet
    hl.exec_cmd("sleep 0 && /usr/lib/pam_kwallet_init && sleep 1")
    
    hl.exec_cmd("[workspace 2 silent] " .. terminal)
    hl.exec_cmd("hyprpaper")
    hl.exec_cmd("waybar")
    hl.exec_cmd("[workspace 1 silent] brave")
    hl.exec_cmd("walker --gapplication-service")
    hl.exec_cmd("elephant")
    hl.exec_cmd("dunst")
    hl.exec_cmd("hypridle")
    hl.exec_cmd("udiskie")
    hl.exec_cmd("seafile-applet")
    -- Obsidian Scratchpad beim Systemstart mit todo.md öffnen (nach kurzem Delay für Monitor/Seafile)
    hl.exec_cmd("sh -c 'sleep 3 && exec " .. terminal .. " --class obsidian-notes -e env OBSIDIAN_SCRATCHPAD=1 OBSIDIAN_START_TODO=1 nvim'")
end)
