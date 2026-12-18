# CLAUDE.md

NixOS + KDE Plasma 6 (Wayland) dotfiles for one laptop (`nixosConfigurations.laptop`),
on the `nixos` branch. The whole system and every dotfile is declared here.
README.md is the user-facing tour; this file is how to work in the repo.

## Map

| Path | What |
|---|---|
| `flake.nix` | One host; home-manager as a NixOS module, plasma-manager shared to it |
| `nix/hosts/laptop/` | Hardware, users, boot |
| `nix/system/` | System modules: desktop (Plasma, SDDM, portals, fonts, Krohnkite), services, networking, gaming, virtualisation |
| `nix/home/` | home-manager: packages, dotfile links, theming (dconf), Claude Code |
| `nix/home/plasma/` | The rice: plasma-manager config, matugen templates, own KWin script and plasmoid |
| `nix/pkgs/` | Local packages and patches not in nixpkgs |
| `<app>/.config/<app>/` | Dotfiles, linked live into `~/.config` (see below) |
| `.claude/skills/` | rice-apply, rice-look, plasma-dev — how to apply, see and debug changes |

## Conventions

- **English everywhere in the repo**: comments, docs, user-visible strings,
  metadata and commit messages — whatever language the conversation is in.
- Comments explain *why* (the constraint, the rejected alternative), not what
  the code does.
- Dotfiles that apps rewrite at runtime are linked with `mkOutOfStoreSymlink`
  (`nix/home/dotfiles.nix`): edits are live, no rebuild. Don't move them into
  the store.
- Every program a config in this repo calls must be declared in
  `nix/home/packages.nix` (or `nix/system/packages.nix` if needed outside the
  session).
- Colour has one source: matugen renders everything from the wallpaper
  (`nix/home/plasma/default.nix` header explains the flow). No hard-coded
  colours outside `nix/home/plasma/matugen/`.
- The wallpaper is state, not config: `rice-theme <image>` sets it. Never
  declare `programs.plasma.workspace.wallpaper`.
- New files must be `git add -N`'d before a build, or the flake can't see them.

## Applying and verifying changes

Use the skills; they hold the procedures:

- **rice-apply** — which path a change needs (none / sudo-free home-manager
  activation / system `test`), reloads, and making it permanent.
- **rice-look** — seeing the result: state first, isolated KWin session
  second, live screenshots last.
- **plasma-dev** — option lookup (`hm-opt`), GUI → Nix (`kde-rc-diff`), KWin
  script hot-reload, plasmoids.

## Policies

- **Privileges**: system changes go through
  `nixos-rebuild test --elevate run0`; the user types the password in the KDE
  dialog. Announce it before launching. `switch` only when closing a task and
  after the user confirms. No NOPASSWD rules, no global sudo timestamps.
- **Screens**: default to state checks and the isolated virtual session. The
  live desktop only when the task needs it or the user asks, and **ask before
  every live capture or live input**. Screenshots never go into the repo.
- **Taste**: the user describes what they want; Claude shows the result and
  asks. A screenshot proves nothing broke, not that it looks right.
- **Commits**: at the end of a task, after the user confirms the result.
