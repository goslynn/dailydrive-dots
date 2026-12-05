-- Default colorscheme: navarasu/onedark.nvim (see onedark-navarasu.lua).
-- Catppuccin (Frappé) is still installed as part of LazyVim's core specs and
-- matches kitty/btop/yazi (see README "Theming"); switch back with
-- colorscheme = "catppuccin-frappe".
return {
  {
    "catppuccin/nvim",
    name = "catppuccin",
    opts = { flavour = "frappe" },
  },
  {
    "LazyVim/LazyVim",
    opts = { colorscheme = "onedark" },
  },
}
