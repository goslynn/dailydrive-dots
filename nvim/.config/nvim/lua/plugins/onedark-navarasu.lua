-- navarasu/onedark.nvim. Styles: dark, darker, cool, deep, warm, warmer, light.
-- Change `style` below and restart nvim (or :Lazy reload onedark.nvim, then :colorscheme onedark).
return {
  {
    "navarasu/onedark.nvim",
    priority = 1000,
    opts = {
      style = "warm",
      -- jdtls tags public/static/final/... as semantic token "modifier".
      -- Neovim links @lsp.type.modifier to @type.qualifier, the old treesitter
      -- name for what is now @keyword.modifier; onedark only defines the new
      -- name, so it falls back to @type (yellow). Point it at the new name.
      highlights = {
        ["@lsp.type.modifier"] = { link = "@keyword.modifier" },
      },
    },
  },
}
