-- Schlanke Konfiguration für obsidian-nvim/obsidian.nvim (main-Branch)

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
    local is_scratchpad = vim.env.OBSIDIAN_SCRATCHPAD == "1"
    local is_quick = vim.env.OBSIDIAN_QUICK == "1"
    if not is_scratchpad and not is_quick then
      return
    end

    local state_file = "/tmp/obsidian_scratchpad_last"

    -- Letzte geöffnete Markdown-Notiz ausschließlich für das Scratchpad merken
    if is_scratchpad then
      vim.api.nvim_create_autocmd("BufEnter", {
        pattern = "*.md",
        callback = function(ev)
          local path = vim.api.nvim_buf_get_name(ev.buf)
          if path ~= "" and vim.fn.filereadable(path) == 1 then
            vim.fn.writefile({ path }, state_file)
          end
        end,
      })
    end

    -- Beim Start: Arbeitsverzeichnis in den Vault setzen + letzte Scratchpad-Notiz oder Quick Switch öffnen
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
          if Obsidian and Obsidian.workspace and Obsidian.workspace.path then
            vim.cmd.cd(tostring(Obsidian.workspace.path))
          end
          if is_scratchpad and vim.fn.filereadable(state_file) == 1 then
            local last = vim.fn.readfile(state_file)[1]
            if last and last ~= "" and vim.fn.filereadable(last) == 1 then
              vim.cmd("edit " .. vim.fn.fnameescape(last))
              return
            end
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
    { "<leader>on", "<cmd>Obsidian new<cr>", desc = "Obsidian: Neue Notiz" },
    { "<leader>oo", "<cmd>Obsidian quick_switch<cr>", desc = "Obsidian: Notiz öffnen" },
    { "<leader>os", "<cmd>Obsidian search<cr>", desc = "Obsidian: Vault durchsuchen" },
    { "<leader>ot", "<cmd>Obsidian today<cr>", desc = "Obsidian: Heutige Daily Note" },
    { "<leader>oy", "<cmd>Obsidian yesterday<cr>", desc = "Obsidian: Gestrige Daily Note" },
    { "<leader>oT", "<cmd>Obsidian template<cr>", desc = "Obsidian: Vorlage einfügen" },
    { "<leader>ob", show_backlinks, desc = "Obsidian: Backlinks" },
    { "<leader>ol", "<cmd>Obsidian links<cr>", desc = "Obsidian: Links" },
    { "<leader>og", "<cmd>Obsidian tags<cr>", desc = "Obsidian: Tags" },
    { "<leader>oc", "<cmd>Obsidian toggle_checkbox<cr>", desc = "Obsidian: Checkbox umschalten", ft = "markdown" },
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
      order = { " ", "x", "-", ">", "~", "!" },
    },
    attachments = { folder = "assets/sketches" },
  },
}
