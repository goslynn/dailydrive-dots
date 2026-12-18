-- LSPs that come from Nix (nix/home/packages.nix) instead of Mason.
--
--   nixd      lang.nix's server, replacing the extra's nil_ls: it evaluates
--             the dotfiles flake, so it completes and documents the real
--             NixOS and home-manager options (plasma-manager included) at the
--             pinned versions. statix (linter) and nixfmt (formatter) are Nix
--             too.
--   marksman  lang.markdown; Mason's build is a self-contained .NET binary
--             that aborts at startup without libicu, which nix-ld doesn't
--             provide ("Couldn't find a valid ICU package")

-- Option sources are this flake's, so they match what a rebuild would use.
local flake = 'builtins.getFlake "' .. vim.fn.expand("~/.dotfiles") .. '"'
local laptop = "(" .. flake .. ").nixosConfigurations.laptop"

return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        nil_ls = { enabled = false },
        nixd = {
          mason = false,
          settings = {
            nixd = {
              nixpkgs = { expr = "import (" .. flake .. ").inputs.nixpkgs { }" },
              options = {
                nixos = { expr = laptop .. ".options" },
                home_manager = {
                  expr = laptop .. ".options.home-manager.users.type.getSubOptions [ ]",
                },
              },
            },
          },
        },
        marksman = { mason = false },
      },
    },
  },
}
