-- Eigenständige Xournal++ Skizzen-Erweiterung für Obsidian & Neovim
-- Erstellen, Bearbeiten, automatische Vorlagen & verlustfreier Bildzuschnitt (ImageMagick trim)

local M = {}

local function get_vault_path()
  if Obsidian and Obsidian.workspace and Obsidian.workspace.path then
    return tostring(Obsidian.workspace.path)
  end
  return vim.fn.getcwd()
end

-- 1. Skizze erstellen oder bearbeiten
function M.create_or_edit_sketch(sketch_name, is_new)
  local vault_path = get_vault_path()
  local sketches_dir = vault_path .. "/assets/sketches"
  vim.fn.mkdir(sketches_dir, "p")

  local xopp_file = sketches_dir .. "/" .. sketch_name .. ".xopp"
  local png_file = sketches_dir .. "/" .. sketch_name .. ".png"
  local rel_png = "assets/sketches/" .. sketch_name .. ".png"

  -- Falls die Datei noch nicht existiert: Aus Vorlage (schwarzer Hintergrund, plain) initialisieren
  if vim.fn.filereadable(xopp_file) == 0 then
    local template = vault_path .. "/assets/templates/sketch_template.xopp"
    if vim.fn.filereadable(template) == 1 then
      vim.fn.system({ "cp", template, xopp_file })
    else
      local min_xml = '<?xml version="1.0" standalone="no"?>\n<xournal creator="xournalpp" fileversion="4">\n<title>Xournal++ document</title>\n<page width="595.27559" height="841.88976">\n<background type="solid" color="#000000ff" style="plain"/>\n<layer/>\n</page>\n</xournal>\n'
      local p = io.popen("gzip -c > " .. vim.fn.shellescape(xopp_file), "w")
      if p then
        p:write(min_xml)
        p:close()
      end
    end
  end

  -- Xournal++ starten
  local cmd = { "xournalpp", xopp_file }
  vim.notify("Öffne Xournal++ für: " .. sketch_name, vim.log.levels.INFO)

  vim.system(cmd, {}, function(obj)
    if obj.code == 0 then
      -- 1. Export als transparentes 300-DPI PNG
      local export_cmd = {
        "xournalpp",
        "-i",
        png_file,
        xopp_file,
        "--export-no-background",
        "--export-png-dpi=300",
      }
      vim.system(export_cmd, {}, function(export_obj)
        if export_obj.code == 0 then
          -- 2. Automatisch auf den gezeichneten Inhalt zuschneiden (Trim + 15px Rand)
          local trim_cmd = {
            "magick",
            png_file,
            "-trim",
            "+repage",
            "-bordercolor",
            "transparent",
            "-border",
            "15",
            png_file,
          }
          vim.system(trim_cmd, {}, function()
            vim.schedule(function()
              vim.notify("Skizze zugeschnitten & exportiert: " .. sketch_name .. ".png", vim.log.levels.INFO)
              -- Link an Cursor-Position einfügen nur wenn als neue Skizze aufgerufen
              if is_new then
                local line = vim.api.nvim_get_current_line()
                if not line:find(sketch_name, 1, true) then
                  local link = string.format("![[%s|%s]]", rel_png, sketch_name)
                  vim.api.nvim_put({ link }, "c", true, true)
                end
              end
            end)
          end)
        else
          vim.schedule(function()
            vim.notify("Fehler beim PNG-Export der Skizze", vim.log.levels.ERROR)
          end)
        end
      end)
    end
  end)
end

-- 3. Link unter Cursor untersuchen
function M.get_link_under_cursor()
  local line = vim.api.nvim_get_current_line()
  local col = vim.api.nvim_win_get_cursor(0)[2] + 1 -- 1-indexed

  -- Markdown-Links prüfen: [alt](target) oder ![alt](target)
  local init = 1
  while true do
    local s, e, is_img, alt, target = line:find("(!?)%[([^%]]*)%]%(([^%)]+)%)", init)
    if not s then break end
    if col >= s and col <= e then
      return target, alt, is_img == "!" and "MarkdownImage" or "Markdown"
    end
    init = e + 1
  end

  -- Wiki-Links prüfen: [[target]] oder ![[target]] oder [[target|alt]]
  init = 1
  while true do
    local s, e, is_img, content = line:find("(!?)%[%[([^%]]+)%]%]", init)
    if not s then break end
    if col >= s and col <= e then
      local pipe = content:find("|")
      local target = pipe and content:sub(1, pipe - 1) or content
      local alias = pipe and content:sub(pipe + 1) or target
      return target, alias, is_img == "!" and "WikiImage" or "Wiki"
    end
    init = e + 1
  end

  -- Kulante Erkennung: Skizzen-Pfad irgendwo auf der Zeile
  local sketch_target = line:match("%((assets/sketches/[^%)]+)%)")
    or line:match("%[%[(assets/sketches/[^%]]+)%]%]")
    or line:match("%(([^%)]+%.png)%)")
    or line:match("%[%[([^%]]+%.png)%]%]")
    or line:match("%(([^%)]+%.xopp)%)")
    or line:match("%[%[([^%]]+%.xopp)%]%]")
  if sketch_target then
    sketch_target = sketch_target:gsub("|.*$", "")
    return sketch_target, sketch_target, "Sketch"
  end

  return nil, nil, nil
end

-- 4. Prüfen ob ein Pfad oder Link zu einer Xournal++ Skizze gehört
function M.is_sketch(target)
  if not target or target == "" then
    return false
  end
  local vault_path = get_vault_path()
  local clean_name = vim.fs.basename(target):gsub("%.%w+$", "")
  local xopp_in_sketches = vault_path .. "/assets/sketches/" .. clean_name .. ".xopp"
  local xopp_direct = vault_path .. "/" .. target:gsub("%.png$", ".xopp")

  if vim.fn.filereadable(xopp_in_sketches) == 1
    or vim.fn.filereadable(xopp_direct) == 1
    or target:match("%.xopp$")
    or target:find("assets/sketches/")
  then
    return true, clean_name
  end
  return false
end

-- 5. Link unter Cursor als Skizze behandeln (falls zutreffend)
function M.handle_cursor_link()
  local loc = M.get_link_under_cursor()
  if not loc then
    return false
  end
  local is_sk, clean_name = M.is_sketch(loc)
  if is_sk then
    M.create_or_edit_sketch(clean_name, false)
    return true
  end
  return false
end

-- 6. Plugin-Spezifikation für lazy.nvim
local spec = {
  name = "xournalpp-integration",
  dir = vim.fn.stdpath("config"),
  lazy = false,
  keys = {
    {
      "<leader>ox",
      function()
        vim.ui.input({ prompt = "Skizzen-Name: " }, function(input)
          if input and input ~= "" then
            M.create_or_edit_sketch(input, true)
          end
        end)
      end,
      desc = "Xournal++: New sketch",
    },
    {
      "<leader>oe",
      function()
        local loc = M.get_link_under_cursor()
        if loc then
          local _, clean_name = M.is_sketch(loc)
          M.create_or_edit_sketch(clean_name or vim.fs.basename(loc):gsub("%.%w+$", ""), false)
        else
          vim.notify("Kein Skizzen-Link unter dem Cursor gefunden", vim.log.levels.WARN)
        end
      end,
      desc = "Xournal++: Edit sketch under cursor",
    },
    {
      "<leader>es",
      function()
        local loc = M.get_link_under_cursor()
        if loc then
          local _, clean_name = M.is_sketch(loc)
          M.create_or_edit_sketch(clean_name or vim.fs.basename(loc):gsub("%.%w+$", ""), false)
        else
          vim.notify("Kein Skizzen-Link unter dem Cursor gefunden", vim.log.levels.WARN)
        end
      end,
      desc = "Xournal++: Edit sketch under cursor (alias)",
    },
  },
  config = function()
    vim.api.nvim_create_user_command("XournalNew", function(opts)
      local name = opts.args
      if name == "" then
        vim.ui.input({ prompt = "Skizzen-Name: " }, function(input)
          if input and input ~= "" then
            M.create_or_edit_sketch(input, true)
          end
        end)
      else
        M.create_or_edit_sketch(name, true)
      end
    end, { nargs = "?", desc = "Neue Xournal++ Skizze anlegen" })

    vim.api.nvim_create_user_command("XournalEdit", function()
      local loc = M.get_link_under_cursor()
      if loc then
        local _, clean_name = M.is_sketch(loc)
        M.create_or_edit_sketch(clean_name or vim.fs.basename(loc):gsub("%.%w+$", ""), false)
      else
        vim.notify("Kein Skizzen-Link unter dem Cursor gefunden", vim.log.levels.WARN)
      end
    end, { desc = "Skizze unter dem Cursor in Xournal++ bearbeiten" })

    -- gf in Markdown-Notizen: Skizzen direkt in Xournal++ öffnen, sonst Obsidian/Standard-gf
    vim.api.nvim_create_autocmd("FileType", {
      pattern = "markdown",
      callback = function(ev)
        vim.keymap.set("n", "gf", function()
          if M.handle_cursor_link() then
            return
          end
          local ok, api = pcall(require, "obsidian.api")
          if vim.b.obsidian_buffer and ok and api.cursor_link and api.cursor_link() then
            vim.cmd("Obsidian follow_link")
          else
            pcall(vim.cmd, "normal! gf")
          end
        end, { buffer = ev.buf, desc = "Xournal++/Obsidian: Link oder Skizze öffnen (gf)" })
      end,
    })
  end,
}

return setmetatable(spec, {
  __index = M,
})
