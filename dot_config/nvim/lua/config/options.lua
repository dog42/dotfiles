-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here
vim.g.root_spec = { "cwd" }
vim.opt.clipboard = "unnamedplus"

-- Enable spellchecking for German and English
vim.opt.spelllang = { "de", "en" }
vim.opt.spell = true

-- Dynamically update window title
vim.opt.title = true


