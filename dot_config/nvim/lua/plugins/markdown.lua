-- Markdown-Rendering im Normal-Modus und Inline-Bildvorschau (Kitty)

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
          -- 1. Ist src bereits ein lesbarer absoluter Pfad?
          if vim.fn.filereadable(src) == 1 then
            return src
          end
          local vault_path = Obsidian and Obsidian.workspace and tostring(Obsidian.workspace.path)
          if not vault_path then
            return
          end
          -- 2. Pfad relativ zum Vault-Root prüfen
          local in_vault = vault_path .. "/" .. src
          if vim.fn.filereadable(in_vault) == 1 then
            return in_vault
          end
          -- 3. Pfad in assets/sketches prüfen
          local in_sketches = vault_path .. "/assets/sketches/" .. vim.fs.basename(src)
          if vim.fn.filereadable(in_sketches) == 1 then
            return in_sketches
          end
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
