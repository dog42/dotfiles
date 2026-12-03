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

local function normalize_task_text(s)
  return vim.trim(s:lower():gsub("[^%w%s]", " "):gsub("%s+", " "))
end

local function task_similarity(a, b)
  local na, nb = normalize_task_text(a), normalize_task_text(b)
  if na == "" or nb == "" then
    return 0
  end
  if na == nb then
    return 1.0
  end
  if na:find(nb, 1, true) or nb:find(na, 1, true) then
    return math.min(#na, #nb) / math.max(#na, #nb)
  end

  local wa, wb = {}, {}
  local count_a, count_b, shared = 0, 0, 0
  for w in na:gmatch("%S+") do
    if not wa[w] then
      wa[w] = true
      count_a = count_a + 1
    end
  end
  for w in nb:gmatch("%S+") do
    if not wb[w] then
      wb[w] = true
      count_b = count_b + 1
      if wa[w] then
        shared = shared + 1
      end
    end
  end
  local union = count_a + count_b - shared
  return union > 0 and (shared / union) or 0
end

-- Synchronisiert erledigte Aufgaben (- [x]) aus todo.md zurück in die jeweilige
-- Ursprungsdatei (Daily oder Meeting-Abschnitt, setzt dort [>] -> [x]) und
-- verschiebt sie in todo.md automatisch mit Abschlussdatum (✅ YYYY-MM-DD) nach ## Done.
local function sync_completed_tasks(opts)
  opts = opts or {}
  local silent = opts.silent == true

  local vault = get_vault_root()
  local todo_path = vault .. "/todo.md"
  if vim.fn.filereadable(todo_path) ~= 1 then
    return 0, 0
  end

  local today = os.date("%Y-%m-%d")
  local todo_lines = vim.fn.readfile(todo_path)
  local new_todo_lines = {}
  local newly_done = {}
  local targets = {}
  local in_done = false

  for _, line in ipairs(todo_lines) do
    if vim.trim(line) == "## Done" then
      in_done = true
      table.insert(new_todo_lines, line)
    elseif line:match("^##%s") then
      in_done = false
      table.insert(new_todo_lines, line)
    else
      local rest = line:match("^%s*%- %[[xX]%]%s*(.+)$")
      if rest then
        if not in_done then
          local done_line = line
          if not done_line:match("✅%s*%d%d%d%d%-%d%d%-%d%d") then
            done_line = done_line:gsub("%s+$", "") .. " ✅ " .. today
          end
          table.insert(newly_done, done_line)
        else
          table.insert(new_todo_lines, line)
        end

        local clean_rest = rest:gsub("%s*✅%s*%d%d%d%d%-%d%d%-%d%d%s*$", "")
        local body, link = clean_rest:match("^(.-)%s*%(%[%[([^%]]+)%]%]%)%s*$")
        if not link then
          link = clean_rest:match("%[%[([^%]]+)%]%]")
          body = clean_rest
        end

        if body and link then
          local task_text = vim.trim(body)
          if task_text ~= "" then
            local filepath, heading_date = nil, nil
            local daily_date = link:match("^(%d%d%d%d%-%d%d%-%d%d)$")
            if daily_date then
              filepath = vault .. "/00_inbox/dailies/" .. daily_date .. ".md"
            else
              local stem, mdate = link:match("^([^#]+)#(%d%d%d%d%-%d%d%-%d%d)$")
              if stem and mdate then
                filepath = vault .. "/30_meetings/" .. stem .. ".md"
                heading_date = mdate
              end
            end

            if filepath and vim.fn.filereadable(filepath) == 1 then
              targets[filepath] = targets[filepath] or {}
              table.insert(targets[filepath], {
                text = task_text,
                full_rest = vim.trim(clean_rest),
                heading_date = heading_date,
              })
            end
          end
        end
      else
        table.insert(new_todo_lines, line)
      end
    end
  end

  local moved_done = #newly_done
  if moved_done > 0 then
    insert_under_heading(new_todo_lines, "## Done", newly_done)
    vim.fn.writefile(new_todo_lines, todo_path)
  end

  local synced = 0
  for filepath, items in pairs(targets) do
    local lines = vim.fn.readfile(filepath)
    local candidates = {}
    local current_heading_date = nil

    for i, line in ipairs(lines) do
      local d = line:match("^#+%s*(%d%d%d%d%-%d%d%-%d%d)")
      if d then
        current_heading_date = d
      elseif line:match("^#+%s") then
        current_heading_date = nil
      else
        local indent, _, src_rest = line:match("^(%s*%- )%[([ >%-!])%]%s*(.*)$")
        if indent then
          table.insert(candidates, {
            idx = i,
            indent = indent,
            src_rest = src_rest,
            trimmed = vim.trim(src_rest),
            heading_date = current_heading_date,
            used = false,
          })
        end
      end
    end

    local modified = false
    for _, item in ipairs(items) do
      local matched = nil
      -- 1. Exakter Treffer
      for _, cand in ipairs(candidates) do
        local heading_ok = (item.heading_date == nil) or (cand.heading_date == item.heading_date)
        if not cand.used and heading_ok and (cand.trimmed == item.text or cand.trimmed == item.full_rest) then
          matched = cand
          break
        end
      end

      -- 2. Fehlertoleranter Fallback (falls Text in todo.md leicht geändert/korrigiert wurde)
      if not matched then
        local best, best_score, second_score = nil, 0, 0
        for _, cand in ipairs(candidates) do
          local heading_ok = (item.heading_date == nil) or (cand.heading_date == item.heading_date)
          if not cand.used and heading_ok then
            local score = task_similarity(item.text, cand.trimmed)
            if score > best_score then
              second_score = best_score
              best_score = score
              best = cand
            elseif score > second_score then
              second_score = score
            end
          end
        end
        if best and best_score >= 0.6 and (best_score - second_score >= 0.1 or second_score < 0.6) then
          matched = best
        end
      end

      if matched then
        matched.used = true
        lines[matched.idx] = matched.indent .. "[x] " .. matched.src_rest
        modified = true
        synced = synced + 1
      end
    end

    if modified then
      vim.fn.writefile(lines, filepath)
    end
  end

  if moved_done > 0 or synced > 0 then
    pcall(vim.cmd, "checktime")
    if not silent then
      local parts = {}
      if moved_done > 0 then
        table.insert(parts, string.format("%d nach ## Done verschoben", moved_done))
      end
      if synced > 0 then
        table.insert(parts, string.format("%d in Quelle abgehakt", synced))
      end
      vim.notify("Aufgaben aktualisiert: " .. table.concat(parts, ", ") .. ".", vim.log.levels.INFO)
    end
  end

  return synced, moved_done
end

-- Sammelt offene Aufgaben (- [ ] / - [!] / - [-]) aus Dailies & Meetings nach todo.md
-- und markiert sie in der Quelle automatisch als verschoben (- [>]).
-- Synchronisiert außerdem erledigte Aufgaben (- [x]) aus todo.md zurück in die Quelle.
local function migrate_tasks(opts)
  opts = opts or {}
  local include_today = opts.include_today == true
  local silent = opts.silent == true

  local synced, moved_done = sync_completed_tasks({ silent = true })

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
    if moved_done > 0 or synced > 0 then
      local parts = {}
      if moved_done > 0 then
        table.insert(parts, string.format("%d nach ## Done verschoben", moved_done))
      end
      if synced > 0 then
        table.insert(parts, string.format("%d in Quelle abgehakt", synced))
      end
      vim.notify("Aufgaben aktualisiert: " .. table.concat(parts, ", ") .. ".", vim.log.levels.INFO)
    elseif not silent then
      vim.notify("Keine offenen oder zu synchronisierenden Aufgaben gefunden.", vim.log.levels.INFO)
    end
    return 0
  end

  local todo_path = vault .. "/todo.md"
  local todo_lines = vim.fn.filereadable(todo_path) == 1 and vim.fn.readfile(todo_path)
    or { "# Todo", "", "## Inbox", "", "## Now", "", "## Next", "", "## Someday", "", "## Done" }

  insert_under_heading(todo_lines, "## Now", urgent_tasks)
  insert_under_heading(todo_lines, "## Inbox", inbox_tasks)
  insert_under_heading(todo_lines, "## Someday", someday_tasks)
  vim.fn.writefile(todo_lines, todo_path)
  pcall(vim.cmd, "checktime")

  local parts = { string.format("%d nach todo.md übernommen", total) }
  if moved_done > 0 then
    table.insert(parts, string.format("%d nach ## Done verschoben", moved_done))
  end
  if synced > 0 then
    table.insert(parts, string.format("%d in Quelle abgehakt", synced))
  end
  vim.notify("Aufgaben aktualisiert: " .. table.concat(parts, ", ") .. ".", vim.log.levels.INFO)
  return total
end

local function open_today_with_migration()
  migrate_tasks({ include_today = false, silent = true })
  vim.cmd("Obsidian today")
end

local function open_vault_file(relpath)
  local path = get_vault_root() .. "/" .. relpath
  vim.cmd("edit " .. vim.fn.fnameescape(path))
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
    end, { desc = "Offene Aufgaben nach todo.md übernehmen & erledigte zurücksynchronisieren" })

    -- Erledigte Aufgaben (- [x]) beim Speichern von todo.md zurück in Daily/Meeting synchronisieren
    vim.api.nvim_create_autocmd("BufWritePost", {
      pattern = "todo.md",
      callback = function(ev)
        local buf_path = vim.fn.resolve(vim.api.nvim_buf_get_name(ev.buf))
        local todo_path = vim.fn.resolve(get_vault_root() .. "/todo.md")
        if buf_path == todo_path then
          sync_completed_tasks({ silent = false })
        end
      end,
    })

    local is_scratchpad = vim.env.OBSIDIAN_SCRATCHPAD == "1"
    local is_start_todo = vim.env.OBSIDIAN_START_TODO == "1"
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
            if is_start_todo then
              migrate_tasks({ include_today = false, silent = true })
              open_vault_file("todo.md")
              vim.cmd("vsplit")
              vim.cmd("Obsidian today")
              return
            end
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
    {
      "<leader>ot",
      function()
        open_vault_file("todo.md")
      end,
      desc = "Obsidian: Open todo.md",
    },
    {
      "<leader>oi",
      function()
        open_vault_file("ideas.md")
      end,
      desc = "Obsidian: Open ideas.md",
    },
    { "<leader>ob", show_backlinks, desc = "Obsidian: Backlinks" },
    { "<leader>ol", "<cmd>Obsidian links<cr>", desc = "Obsidian: Links" },
    { "<leader>o#", "<cmd>Obsidian tags<cr>", desc = "Obsidian: Tags" },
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
