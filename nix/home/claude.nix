# Claude Code: the user-wide half of its setup.
#
# Two places, split by scope:
#   here (home-manager)   what applies to every project — MCP servers and the
#                         stable settings baseline
#   ~/.dotfiles/.claude/  what only makes sense in this repo — lint hooks
#                         (settings.json) and the ricing skills; versioned
#                         with the repo, picked up when Claude runs in it
#
# mutableSettings: Claude Code writes its own settings.json (/model, /effort,
# /config). Declared keys are merged over that file on every activation and
# win; undeclared keys are left alone. So only stable preferences belong in
# `settings` — anything changed interactively (model, effortLevel) stays out,
# or each switch would revert it.
#
# MCP servers end up in a plugin the module synthesizes ("hm"), so their tools
# are namespaced mcp__plugin_hm_<server>__<tool>.
{ config, pkgs, ... }:
let
  # kwin-mcp's virtual session gets a private D-Bus but shares
  # XDG_RUNTIME_DIR with the real session, so services it D-Bus-activates
  # there collide with the host's: its xdg-document-portal took over
  # $XDG_RUNTIME_DIR/doc and the host's one died. A runtime dir of its own
  # keeps every socket and mount of the virtual session apart. The host bus
  # is unaffected (DBUS_SESSION_BUS_ADDRESS is an absolute path); for
  # session_connect, pass wayland_display as an absolute path.
  kwin-mcp-isolated = pkgs.writeShellScript "kwin-mcp-isolated" ''
    runtime="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/kwin-mcp"
    mkdir -p -m 700 "$runtime"
    export XDG_RUNTIME_DIR="$runtime"
    exec ${pkgs.callPackage ../pkgs/kwin-mcp.nix { }}/bin/kwin-mcp "$@"
  '';

  # nixd evaluates this flake for option completion and diagnostics — the
  # same sources as nvim's (nvim/.config/nvim/lua/plugins/nix.lua).
  flake = ''builtins.getFlake "${config.home.homeDirectory}/.dotfiles"'';
  laptop = "(${flake}).nixosConfigurations.laptop";
  nixdSettings.nixd = {
    nixpkgs.expr = "import (${flake}).inputs.nixpkgs { }";
    options = {
      nixos.expr = "${laptop}.options";
      home_manager.expr = "${laptop}.options.home-manager.users.type.getSubOptions [ ]";
    };
  };
in
{
  programs.claude-code = {
    enable = true;
    mutableSettings = true;

    settings = {
      permissions.defaultMode = "auto";
      tui = "fullscreen";
      theme = "auto";
      agentPushNotifEnabled = true;
      skipDangerousModePermissionPrompt = true;
    };

    # Diagnostics after each .nix edit (only when there is something to
    # report) and option lookups, from the same flake evaluation a rebuild
    # does.
    lspServers.nixd = {
      command = "${pkgs.nixd}/bin/nixd";
      extensionToLanguage.".nix" = "nix";
      settings = nixdSettings;
      initializationOptions = nixdSettings;
    };

    mcpServers = {
      # Real NixOS / home-manager options and nixpkgs packages, so option
      # names are looked up instead of guessed. plasma-manager is not covered:
      # those options come from evaluating this flake (see the plasma-dev
      # skill).
      nixos = {
        command = "${pkgs.mcp-nixos}/bin/mcp-nixos";
      };

      # GUI automation on Plasma (nix/pkgs/kwin-mcp.nix). session_start, the
      # default, is an isolated virtual KWin; session_connect drives the real
      # desktop and is only used after asking (CLAUDE.md). Screenshots come
      # back as images in the tool result, capped at 1600 px.
      kwin = {
        command = toString kwin-mcp-isolated;
        args = [
          "--screenshot-images"
          "--screenshot-max-edge"
          "1600"
        ];
      };
    };
  };
}
