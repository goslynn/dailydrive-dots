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
{ pkgs, ... }:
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

    mcpServers = {
      # Real NixOS / home-manager options and nixpkgs packages, so option
      # names are looked up instead of guessed. plasma-manager is not covered:
      # those options come from evaluating this flake (see the plasma-dev
      # skill).
      nixos = {
        command = "${pkgs.mcp-nixos}/bin/mcp-nixos";
      };
    };
  };
}
