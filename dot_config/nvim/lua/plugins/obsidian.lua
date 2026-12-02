-- Schlanke Konfiguration für obsidian-nvim/obsidian.nvim (main-Branch)

local function get_vault_root()
  local path = (Obsidian and Obsidian.workspace and Obsidian.workspace.path)
      and tostring(Obsidian.workspace.path)
    or vim.fn.expand(vim.env.OBSIDIAN_VAULT or "~/Notes/vault")
  return (path:gsub("/+$", ""))
end

local function insert_under_heading(lines, heading, new_items)
  if #new_items == 0 then
    return
  end
  local heading_idx = nil
  for i, line in ipairs(lines) do
    if vim.trim(line) == heading then
      heading_idx = i
      break
    end
  end

  if not heading_idx then
    if #lines > 0 and lines[#lines] ~= "" then
      table.insert(lines, "")
    end
    table.insert(lines, heading)
    for _, item in ipairs(new_items) do
      table.insert(lines, item)
    end
    return
  end

  local insert_pos = heading_idx + 1
  while insert_pos <= #lines and lines[insert_pos]:match("^%s*<!%-%-.*%-%->%s*$") do
    insert_pos = insert_pos + 1
  end

  for offset, item in ipairs(new_items) do
    table.insert(lines, insert_pos + offset - 1, item)
  end
end

-- Sammelt offene Aufgaben (- [ ] / - [!] / - [-]) aus Dailies & Meetings nach todo.md
-- und markiert sie in der Quelle automatisch als verschoben (- [>]).
local function migrate_tasks(opts)
  opts = opts or {}
  local include_today = opts.include_today == true
  local silent = opts.silent == true

  local vault = get_vault_root()
  local today = os.date("%Y-%m-%d")
  local urgent_tasks = {}
  local inbox_tasks = {}
  local someday_tasks = {}

  local function bucket_for(marker)
    if marker == "!" then
      return urgent_tasks
    elseif marker == "-" then
      return someday_tasks
    end
    return inbox_tasks
  end

  -- 1. Vergangene Dailies (00_inbox/dailies/YYYY-MM-DD.md)
  local daily_files = vim.fn.glob(vault .. "/00_inbox/dailies/*.md", false, true)
  table.sort(daily_files)
  for _, filepath in ipairs(daily_files) do
    local filename = vim.fn.fnamemodify(filepath, ":t")
    local date_str = filename:match("^(%d%d%d%d%-%d%d%-%d%d)%.md$")
    if date_str and (include_today or date_str < today) then
      local lines = vim.fn.readfile(filepath)
      local modified = false
      for i, line in ipairs(lines) do
        local indent, marker, rest = line:match("^(%s*%- )%[([ !%-])%]%s*(.*)$")
        if indent and vim.trim(rest) ~= "" then
          local link = "[[" .. date_str .. "]]"
          local text = rest:find(link, 1, true) and rest or (rest .. " (" .. link .. ")")
          table.insert(bucket_for(marker), "- [" .. marker .. "] " .. text)
          lines[i] = indent .. "[>] " .. rest
          modified = true
        end
      end
      if modified then
        vim.fn.writefile(lines, filepath)
      end
    end
  end

  -- 2. Meetings (30_meetings/*.md mit Datums-Überschriften ## YYYY-MM-DD)
  local meeting_files = vim.fn.glob(vault .. "/30_meetings/*.md", false, true)
  table.sort(meeting_files)
  for _, filepath in ipairs(meeting_files) do
    local stem = vim.fn.fnamemodify(filepath, ":t:r")
    local lines = vim.fn.readfile(filepath)
    local modified = false
    local heading_date = nil

    for i, line in ipairs(lines) do
      local d = line:match("^#+%s*(%d%d%d%d%-%d%d%-%d%d)")
      if d then
        heading_date = d
      elseif line:match("^#+%s") then
        heading_date = nil
      else
        local indent, marker, rest = line:match("^(%s*%- )%[([ !%-])%]%s*(.*)$")
        if indent and vim.trim(rest) ~= "" and heading_date and (include_today or heading_date < today) then
          local link = "[[" .. stem .. "#" .. heading_date .. "]]"
          local text = rest:find(link, 1, true) and rest or (rest .. " (" .. link .. ")")
          table.insert(bucket_for(marker), "- [" .. marker .. "] " .. text)
          lines[i] = indent .. "[>] " .. rest
          modified = true
        end
      end
    end

    if modified then
      vim.fn.writefile(lines, filepath)
    end
  end

  local total = #urgent_tasks + #inbox_tasks + #someday_tasks
  if total == 0 then
    if not silent then
      vim.notify("Keine offenen Aufgaben zum Übernehmen gefunden.", vim.log.levels.INFO)
    end
    return 0
  end

  local todo_path = vault .. "/todo.md"
  local todo_lines = vim.fn.filereadable(todo_path) == 1 and vim.fn.readfile(todo_path)
    or { "# Todo", "", "## Inbox", "", "## Now", "", "## Next", "", "## Someday" }

  insert_under_heading(todo_lines, "## Now", urgent_tasks)
  insert_under_heading(todo_lines, "## Inbox", inbox_tasks)
  insert_under_heading(todo_lines, "## Someday", someday_tasks)
  vim.fn.writefile(todo_lines, todo_path)
  pcall(vim.cmd, "checktime")

  vim.notify(string.format("%d Aufgabe(n) nach todo.md übernommen.", total), vim.log.levels.INFO)
  return total
end

local function open_today_with_migration()
  migrate_tasks({ include_today = false, silent = true })
  vim.cmd("Obsidian today")
end

-- Backlinks-Picker mit Dateipfad, Zeilennummer und Kontext (Workaround für obsidian.nvim main)
local function show_backlinks()
  local api = require("obsidian.api")
  local picker = require("obsidian.picker")
  local Path = require("obsidian.path")

  require("obsidian.lsp.handlers._references")(nil, { tag = false }, function(_, locations)
    local items = vim.lsp.util.locations_to_items(locations or {}, "utf-8")
    if #items == 0 then
      vim.notify("Keine Backlinks gefunden", vim.log.levels.INFO)
      return
    end

    picker.select(items, {
      prompt = "Backlinks",
      format_item = function(entry)
        local rel = entry.filename and Path.new(entry.filename):vault_relative_path() or "?"
        local loc = entry.lnum and (rel .. ":" .. entry.lnum) or rel
        local text = vim.trim(entry.text or "")
        return text ~= "" and (loc .. "  │  " .. text) or loc
      end,
      preview_item = function(entry)
        local preview = picker.preview_path(entry.filename)
        preview.pos = { entry.lnum or 1, entry.col and math.max(entry.col - 1, 0) or 0 }
        return preview
      end,
    }, function(choices)
      local entry = choices and choices[1]
      if entry then
        api.open_note(entry)
      end
    end)
  end)
end

return {
  "obsidian-nvim/obsidian.nvim",
  lazy = false,
  init = function()
    vim.api.nvim_create_user_command("ObsidianMigrateTasks", function()
      migrate_tasks({ include_today = true, silent = false })
    end, { desc = "Offene Aufgaben aus Dailies & Meetings nach todo.md übernehmen" })

    local is_scratchpad = vim.env.OBSIDIAN_SCRATCHPAD == "1"
    local is_quick = vim.env.OBSIDIAN_QUICK == "1"
    if not is_scratchpad and not is_quick then
      return
    end

    local state_file = "/tmp/obsidian_scratchpad_last"

    -- Letzte geöffnete Markdown-Notiz + Datum für das Scratchpad merken
    if is_scratchpad then
      vim.api.nvim_create_autocmd("BufEnter", {
        pattern = "*.md",
        callback = function(ev)
          local path = vim.api.nvim_buf_get_name(ev.buf)
          if path ~= "" and vim.fn.filereadable(path) == 1 then
            vim.fn.writefile({ os.date("%Y-%m-%d"), path }, state_file)
          end
        end,
      })
    end

    -- Beim Start: Arbeitsverzeichnis in den Vault setzen.
    -- Scratchpad: am neuen Tag / nach PC-Start automatisch Daily öffnen + Task-Migration ausführen;
    -- am selben Tag letzte Notiz wiederherstellen.
    vim.api.nvim_create_autocmd("VimEnter", {
      once = true,
      callback = function()
        if is_scratchpad then
          pcall(function()
            require("persistence").stop()
          end)
        end
        if vim.fn.argc() > 0 then
          return
        end
        vim.schedule(function()
          vim.cmd.cd(get_vault_root())
          if is_scratchpad then
            local today = os.date("%Y-%m-%d")
            if vim.fn.filereadable(state_file) == 1 then
              local state = vim.fn.readfile(state_file)
              local saved_date, saved_path = state[1], state[2]
              if saved_date == today and saved_path and saved_path ~= "" and vim.fn.filereadable(saved_path) == 1 then
                vim.cmd("edit " .. vim.fn.fnameescape(saved_path))
                return
              end
            end
            open_today_with_migration()
            return
          end
          vim.cmd("Obsidian quick_switch")
        end)
      end,
    })
  end,
  dependencies = {
    "nvim-lua/plenary.nvim",
    "nvim-telescope/telescope.nvim",
  },
  keys = {
    { "<leader>on", "<cmd>Obsidian new<cr>", desc = "Obsidian: New note" },
    { "<leader>oo", "<cmd>Obsidian quick_switch<cr>", desc = "Obsidian: Quick switch" },
    { "<leader>os", "<cmd>Obsidian search<cr>", desc = "Obsidian: Search vault" },
    { "<leader>od", open_today_with_migration, desc = "Obsidian: Today's daily note" },
    { "<leader>oy", "<cmd>Obsidian yesterday<cr>", desc = "Obsidian: Yesterday's daily note" },
    { "<leader>oT", "<cmd>Obsidian template<cr>", desc = "Obsidian: Insert template" },
    {
      "<leader>om",
      function()
        migrate_tasks({ include_today = true, silent = false })
      end,
      desc = "Obsidian: Migrate open tasks to todo.md",
    },
    { "<leader>ob", show_backlinks, desc = "Obsidian: Backlinks" },
    { "<leader>ol", "<cmd>Obsidian links<cr>", desc = "Obsidian: Links" },
    { "<leader>ot", "<cmd>Obsidian tags<cr>", desc = "Obsidian: Tags" },
    { "<leader>oc", "<cmd>Obsidian toggle_checkbox<cr>", desc = "Obsidian: Toggle checkbox", ft = "markdown" },
  },
  ---@module 'obsidian'
  ---@type obsidian.config
  opts = {
    legacy_commands = false,
    workspaces = {
      { name = "work", path = vim.fn.expand(vim.env.OBSIDIAN_VAULT or "~/Notes/vault") },
    },
    notes_subdir = "00_inbox",
    new_notes_location = "notes_subdir",

    note_id_func = function(title)
      if title ~= nil then
        return title:gsub(" ", "_"):gsub("[^A-Za-z0-9_-]", "")
      end
      return tostring(os.date("%Y-%m-%d_%H-%M"))
    end,

    completion = { min_chars = 1 },

    daily_notes = {
      folder = "00_inbox/dailies",
      date_format = "YYYY-MM-DD",
      alias_format = "YYYY-MM-DD",
      template = "daily.md",
    },

    templates = {
      folder = "assets/templates",
      date_format = "YYYY-MM-DD",
      time_format = "HH:mm",
    },

    picker = { name = "telescope.nvim" },
    ui = { enable = false }, -- Rendering übernimmt render-markdown.nvim
    checkbox = {
      create_new = true,
      order = { " ", "x", "-", ">", "!" },
    },
    attachments = { folder = "assets/sketches" },
  },
}
