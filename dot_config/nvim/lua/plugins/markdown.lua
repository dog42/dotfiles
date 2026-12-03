-- Markdown-Rendering im Normal-Modus und Inline-Bildvorschau (Kitty)

local function get_vault_root()
  local path = (Obsidian and Obsidian.workspace and Obsidian.workspace.path)
      and tostring(Obsidian.workspace.path)
    or vim.fn.expand(vim.env.OBSIDIAN_VAULT or "")
  if not path or path == "" then
    return nil
  end
  return (path:gsub("/+$", ""))
end

local function path_exists(p)
  return p ~= nil and p ~= "" and (vim.fn.filereadable(p) == 1 or vim.fn.isdirectory(p) == 1)
end

-- Löst Pfade aus Wikilinks/Markdown-Links in fester Reihenfolge auf:
-- 1. direkt (absolut), 2. relativ zur aktuellen Datei, 3. relativ zum Vault-Root,
-- 4. relativ zum Elternordner der Vault (z. B. work/ für Android-kompatible Links),
-- 5. in assets/sketches/.
local function resolve_vault_asset(file, src)
  if not src or src == "" then
    return nil
  end
  local clean = src:gsub("|.*$", ""):gsub("^<", ""):gsub(">$", "")
  if clean:match("^file://") then
    clean = vim.uri_to_fname(clean)
  end
  clean = clean:gsub("%%20", " ")

  if clean:match("^/") or clean:match("^~") then
    local abs = vim.fn.expand(clean)
    if path_exists(abs) then
      return abs
    end
  end

  if file and file ~= "" then
    local rel = vim.fs.normalize(vim.fs.dirname(file) .. "/" .. clean)
    if path_exists(rel) then
      return rel
    end
  end

  local vault_path = get_vault_root()
  if not vault_path then
    return nil
  end

  local in_vault = vim.fs.normalize(vault_path .. "/" .. clean)
  if path_exists(in_vault) then
    return in_vault
  end

  local parent_path = vim.fs.dirname(vault_path)
  if parent_path and parent_path ~= "" and parent_path ~= vault_path then
    local in_parent = vim.fs.normalize(parent_path .. "/" .. clean)
    if path_exists(in_parent) then
      return in_parent
    end
  end

  local in_sketches = vault_path .. "/assets/sketches/" .. vim.fs.basename(clean)
  if path_exists(in_sketches) then
    return in_sketches
  end

  return nil
end

local function extract_link_under_cursor()
  local line = vim.api.nvim_get_current_line()
  local col = vim.api.nvim_win_get_cursor(0)[2] + 1

  -- Wikilinks: [[target|alias]] oder ![[target|alias]]
  local init = 1
  while true do
    local s, e, inner = line:find("!?%[%[(.-)%]%]", init)
    if not s then
      break
    end
    if col >= s and col <= e then
      local target = inner:gsub("|.*$", ""):gsub("#.*$", "")
      return vim.trim(target)
    end
    init = e + 1
  end

  -- Markdown-Links: [label](target) oder ![alt](target)
  init = 1
  while true do
    local s, e, target = line:find("!?%[.-%]%((.-)%)", init)
    if not s then
      break
    end
    if col >= s and col <= e then
      target = vim.trim(target):gsub('^<', ''):gsub('>$', '')
      return target
    end
    init = e + 1
  end

  return nil
end

local IMAGE_EXTS = {
  png = true,
  jpg = true,
  jpeg = true,
  gif = true,
  webp = true,
  svg = true,
  bmp = true,
}

local function pick_and_insert_work_file()
  local ok_builtin, builtin = pcall(require, "telescope.builtin")
  local ok_actions, actions = pcall(require, "telescope.actions")
  local ok_state, action_state = pcall(require, "telescope.actions.state")
  if not (ok_builtin and ok_actions and ok_state) then
    vim.notify("Telescope ist nicht verfügbar", vim.log.levels.ERROR)
    return
  end

  local vault_path = get_vault_root()
  local search_root = (vault_path and vim.fs.dirname(vault_path)) or vim.fn.getcwd()
  local opts = {
    cwd = search_root,
    prompt_title = "Datei/Bild einfügen (" .. vim.fs.basename(search_root) .. "/)",
    attach_mappings = function(prompt_bufnr)
      actions.select_default:replace(function()
        local selection = action_state.get_selected_entry()
        actions.close(prompt_bufnr)
        if not selection then
          return
        end
        local rel = (selection.value or selection[1] or ""):gsub("^%./", "")
        if rel == "" then
          return
        end
        local ext = (rel:match("%.([^./]+)$") or ""):lower()
        local prefix = IMAGE_EXTS[ext] and "!" or ""
        local alias = vim.fs.basename(rel)
        local link = prefix .. "[[" .. rel .. "|" .. alias .. "]]"
        vim.api.nvim_put({ link }, "c", true, true)
      end)
      return true
    end,
  }

  if vim.fn.executable("fd") == 1 then
    opts.find_command = {
      "fd",
      "--type",
      "f",
      "--exclude",
      ".git",
      "--exclude",
      ".obsidian",
      "--exclude",
      "*.aux",
      "--exclude",
      "*.log",
      "--exclude",
      "*.out",
      "--exclude",
      "*.toc",
      "--exclude",
      "*.synctex.gz",
      "--exclude",
      "*.o",
    }
  end

  builtin.find_files(opts)
end

-- gx & <leader>of in Markdown: Dateien/Bilder aus Vault ODER Elternordner öffnen & einfügen
vim.api.nvim_create_autocmd("FileType", {
  pattern = "markdown",
  callback = function(ev)
    vim.keymap.set("n", "gx", function()
      local target = extract_link_under_cursor()
      if target and target ~= "" then
        if target:match("^https?://") or target:match("^mailto:") then
          vim.ui.open(target)
          return
        end
        local resolved = resolve_vault_asset(vim.api.nvim_buf_get_name(ev.buf), target)
        if resolved then
          vim.ui.open(resolved)
          return
        end
      end
      vim.ui.open(vim.fn.expand("<cfile>"))
    end, { buffer = ev.buf, desc = "Markdown: Link/Datei (inkl. Vault-Elternordner) öffnen (gx)" })

    vim.keymap.set("n", "<leader>of", pick_and_insert_work_file, {
      buffer = ev.buf,
      desc = "Obsidian: Datei/Bild aus Workspace einfügen",
    })
  end,
})

-- <CR> (Obsidian Smart Action) um Nicht-Markdown-Dateien (PDFs, Bilder, ...) aus Vault/Elternordner erweitern
vim.api.nvim_create_autocmd("User", {
  pattern = "ObsidianNoteEnter",
  callback = function(ev)
    vim.keymap.set("n", "<CR>", function()
      local target = extract_link_under_cursor()
      if target and target ~= "" then
        local ext = (target:match("%.([^./]+)$") or ""):lower()
        if ext ~= "" and ext ~= "md" then
          local resolved = resolve_vault_asset(vim.api.nvim_buf_get_name(ev.buf), target)
          if resolved then
            vim.schedule(function()
              vim.ui.open(resolved)
            end)
            return ""
          end
        end
      end
      local ok, actions = pcall(require, "obsidian.actions")
      if ok and actions.smart_action then
        return actions.smart_action()
      end
      return "<CR>"
    end, {
      expr = true,
      buffer = ev.buf,
      desc = "Obsidian Smart Action (inkl. Dateien aus Elternordner)",
    })
  end,
})

return {
  -- 1. Render-Markdown: Exklusiver Renderer für den Normal-Modus
  {
    "MeanderingProgrammer/render-markdown.nvim",
    opts = {
      file_types = { "markdown" },
      -- Rendert AUSSCHLIESSLICH im Normal-Modus (und Befehlsmodus).
      -- Im Insert-Modus schaltet sich das Plugin vollständig ab -> 100% sauberer Raw-Text zum Editieren!
      render_modes = { "n", "c" },
      anti_conceal = {
        enabled = false, -- Im Normal-Modus auch die Zeile unter dem Cursor formatiert halten
      },
      -- Wichtig bei anti_conceal = false: Neovim darf Conceal auf der Cursor-Zeile
      -- im Normal-/Command-Modus nicht wieder aufdecken, sonst überlagern sich `- [ ]` und Icon!
      win_options = {
        concealcursor = { rendered = "nc" },
      },
      checkbox = {
        enabled = true,
        unchecked = {
          icon = "󰄱 ",
          highlight = "RenderMarkdownUnchecked",
        },
        checked = {
          icon = "󰱒 ",
          highlight = "RenderMarkdownChecked",
        },
        custom = {
          someday = { raw = "[-]", rendered = "󰥔 ", highlight = "RenderMarkdownTodo" },
          forwarded = { raw = "[>]", rendered = " ", highlight = "RenderMarkdownWarn" },
          important = { raw = "[!]", rendered = " ", highlight = "RenderMarkdownError" },
        },
      },
      bullet = {
        enabled = true,
        icons = { "•", "◦", "◆", "◇" },
      },
      latex = {
        enabled = true,
        converter = "pdftoppm",
      },
    },
    ft = { "markdown" },
  },

  -- 2. Bildvorschau im Kitty-Terminal über LazyVims natives snacks.image
  {
    "folke/snacks.nvim",
    opts = {
      image = {
        enabled = true,
        math = { enabled = false }, -- Konflikt mit render-markdown.nvim vermeiden
        doc = {
          inline = true,
          float = true,
          max_width = 80,
          max_height = 40,
        },
        resolve = function(file, src)
          return resolve_vault_asset(file, src)
        end,
      },
    },
  },

  -- 3. Markdown-Linter (markdownlint-cli2: MD013, MD022, MD032 usw.) deaktivieren
  {
    "mfussenegger/nvim-lint",
    optional = true,
    opts = function(_, opts)
      opts.linters_by_ft = opts.linters_by_ft or {}
      opts.linters_by_ft.markdown = {}
      opts.linters_by_ft["markdown.mdx"] = {}
    end,
  },
}
