local colors = require("config.colors")

return {
  -- load colorscheme
  -- { "catppuccin/nvim", name = "catppuccin", priority = 1000 },
  -- { "ellisonleao/gruvbox.nvim" },
  {
    "ficcdaf/ashen.nvim",
    opts = {
      colors = {
        background = colors.background,
        red_glowing = colors.red_glowing,
        red_ember = colors.red_ember,
      },
      hl = {
        merge_override = {
          CursorLineNr = { "red_ember", "g_9" },
          LineNr = { "g_7", "background" },
          Added = { "green_light", nil }, -- Neovim Standard Diff
          ["@diff.plus"] = { "green_light", nil }, -- Treesitter Diff
          DiffAdd = { "green_light", "g_9" }, -- Klassisches VimDiff
          GitSignsAdd = { "green_light", nil }, -- Gitsigns (+ Symbol)
        },
      },
    },
  },
  -- Configure LazyVim to load colorscheme
  {
    "LazyVim/LazyVim",
    opts = {
      -- colorscheme = "catppuccin" ,
      -- colorscheme = "gruvbox",
      colorscheme = "ashen",
      -- underline = false,
    },
  },
  {
    "folke/snacks.nvim",
    opts = {
      dashboard = {
        sections = {
          { section = "header" },
          { section = "keys", gap = 0, padding = 1 },
          { icon = " ", title = "Recent Files", section = "recent_files", limit = 3, indent = 2, padding = 1 },
          -- { section = "startup" },
        },
        preset = {
          header = (function()
            math.randomseed(os.time())
            local logos = { "~/.config/logo1.txt", "~/.config/logo2.txt" }
            local chosen = logos[math.random(#logos)]
            local f = io.open(vim.fn.expand(chosen), "r")
            if f then
              local content = f:read("*a")
              f:close()
              return content
            end
            return "LAZYDOG"
          end)(),
        },
      },
    },
  },

  {
    "nvim-lualine/lualine.nvim",
    opts = {
      sections = {
        lualine_z = {
          {
            "filename",
            symbols = {
              modified = "",
            },
          },
          {
            function()
              return "! UNSAVED !"
            end,
            cond = function()
              return vim.bo.modified
            end,
            color = { fg = colors.background, bg = colors.warning, gui = "bold" },
          },
        },
      },
    },
  },
}
