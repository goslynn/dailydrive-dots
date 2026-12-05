# GUI/TUI apps for live display configuration on Hyprland (state as of 2026-11-19)

Method: GitHub API (`gh api`) for stars, last push, releases and READMEs, queried 2026-11-19. Nixpkgs versions come from `nix eval` against the nixpkgs pinned in the user's flake (the lock is modified in the working tree). Web search was used to find newer tools. The Hyprland wiki "Useful utilities" page was not fetched (see Gaps).

## Q1. Per-tool capabilities: Hyprland integration, files written, Lua support, identification, profiles, preview/revert, mirror, scale/VRR/HDR

### Takeaway
Five tools currently write Hyprland 0.55+ Lua and can identify monitors by EDID: **hyprmoncfg** (TUI plus daemon, serial matching, confirm/revert), **Monique** (GTK4 GUI plus daemon, make/model/serial matching, 10 s revert), **nwg-displays** (GTK3 GUI, `use-desc`, manual profiles), **hyprmon** (TUI, opt-in `desc:`, manual profiles) and wdisplays via kanshi. HyprDynamicMonitors matches by description, but Lua output is still an open PR. way-displays explicitly does not support Hyprland. For a rule like "panel off only when my personal monitor is connected", the best fits are hyprmoncfg and Monique, because their daemons match profiles by serial or description and apply them automatically.

### Cited Findings

**hyprmoncfg (crmne/hyprmoncfg): TUI, CLI and daemon (`hyprmoncfgd`), Go, MIT**
- Edits mode, scale, VRR, mirror, transform and position on a drag canvas. It has a workspace planner. — [README](https://github.com/crmne/hyprmoncfg)
- "Hardware-identity matching: profiles follow monitor make, model, and serial instead of unstable connector names." A second unit of the same model can stand in when no profile knows it by serial. — [README](https://github.com/crmne/hyprmoncfg)
- Safe apply: "write monitors.conf -> reload Hyprland -> verify live state -> confirm or revert". The daemon uses the same code path. — [README](https://github.com/crmne/hyprmoncfg)
- "Hyprland 0.55 Lua config support: write Lua automatically when `hyprland.lua` is active." It writes `~/.config/hypr/hyprmoncfg-monitors.lua` (or `.conf`) and appends one line to load it at the end of the root config. It never replaces the user's own `monitors.lua`. `hyprmoncfg doctor` checks load order. — [README](https://github.com/crmne/hyprmoncfg)
- Profiles are JSON files in `~/.config/hyprmoncfg/profiles/`, each with generated `.conf` and `.lua` sidecars, so they work with dotfiles. The daemon scores profiles on hotplug and lid events. `disable_unknown_outputs` is available, and displays explicitly saved as disabled stay disabled. — [README](https://github.com/crmne/hyprmoncfg)
- Daemon IPC with a writer lock, so the TUI, CLI and panels don't race on files. Mentions ICC and HDR calibration per unit. — [README](https://github.com/crmne/hyprmoncfg)
- Activity: created 2026-03-25. 483 stars. Last push and release **v1.30.0 on 2026-11-19** (v1.29.1 on 2026-11-15), so it releases very often. Packaged in AUR, Fedora COPR, Nixpkgs and Gentoo GURU. **The user's nixpkgs pin has 1.22.1, 8 minor versions behind.** — GitHub API; [README](https://github.com/crmne/hyprmoncfg); `nix eval`
- Strongly oriented toward Omarchy: it has Omarchy-specific integrations such as a wake rule in `monitors.lua` and stopping the Omarchy watcher. — [README](https://github.com/crmne/hyprmoncfg)
- Author's blog post: "I Built a Monitor Configuration Tool for Hyprland". — [paolino.me](https://paolino.me/hyprmoncfg-monitor-configuration-for-hyprland/)

**Monique (ToRvaLDz/monique): GUI, Python with GTK4 and libadwaita, plus daemon `moniqued`**
- Drag-and-drop canvas covering resolution, scale and rotation. Profiles, a daemon that switches on hotplug (500 ms debounce), a confirm-or-revert countdown of 10 s, clamshell mode, workspace assignment, and SDDM/greetd login-screen sync. — [README](https://github.com/ToRvaLDz/monique)
- Matches monitors by make, model and serial, or by connector name. — [README](https://github.com/ToRvaLDz/monique)
- HDR and color management: CM presets, **10-bit output** (`bitdepth` 8/10), ICC profiles, SDR brightness and saturation, EDID luminance overrides (Hyprland `monitorv2`). VRR is supported. — [README](https://github.com/ToRvaLDz/monique)
- Writes `~/.config/hypr/monitors.conf` and/or `~/.config/hypr/monitors.lua` (the default is both). You choose under Preferences → Hyprland Config Format: legacy, lua or both. You add `require("monitors")` yourself. The filename is configurable. — [README](https://github.com/ToRvaLDz/monique)
- **Kanshi export**: can write every saved profile to a `.kanshi` file. — [README](https://github.com/ToRvaLDz/monique)
- v0.8.2 (2026-09-25): an explicitly chosen profile is remembered per monitor set, so the daemon no longer flips back to a "better" profile when a disabled monitor drops into standby and reconnects. v0.8.3 (2026-09-30) is a Niri fix. — [releases](https://github.com/ToRvaLDz/monique/releases)
- Activity: 202 stars. Last push 2026-11-09. Latest release v0.8.3 (2026-09-30). **Not in nixpkgs** (`nix eval` fails). It ships a flake with a NixOS module (`inputs.monique.nixosModules.default`), an overlay and `nix run`. Also on AUR and PyPI. — [README](https://github.com/ToRvaLDz/monique); `nix eval`
- Conflict: hyprmoncfg's comparison table says Monique has no Hyprland 0.55 Lua support, but Monique's own README documents `monitors.lua` output. The table is outdated. — [hyprmoncfg README](https://github.com/crmne/hyprmoncfg) vs [Monique README](https://github.com/ToRvaLDz/monique)

**nwg-displays (nwg-piotr/nwg-displays): GUI, Python with GTK3, supports sway, Hyprland, Niri and mangowm**
- For Hyprland 0.55+ (Lua), v0.4.3 (2026-05-17) generates `~/.config/hypr/monitors.lua` and `workspaces.lua`. You add `require("monitors")` and `require("workspaces")`. Legacy setups use `source = ~/.config/hypr/monitors.conf`. — [v0.4.3 release](https://github.com/nwg-piotr/nwg-displays/releases); [README](https://github.com/nwg-piotr/nwg-displays)
- v0.4.4 (2026-08-24) fixed "monitor descriptions with hashes in hyprland lua config" (#140) and "implemented Hyprland colorspace + VRR support" (#137). v0.5.0 (2026-10-20) added mangowm and fixed Niri includes. — [releases](https://github.com/nwg-piotr/nwg-displays/releases)
- Source code shows a `use-desc` option (identify by description), a mirror selector, and HDR options (disabled, enabled or forced) with min/max/avg luminance fields. A `ProfileManager` saves JSON profiles in `<config_dir>/profiles/`, with a `description` per display and an `active_profile.json`. There is also profile-bound wallpapers and a `nwg-displays-apply` command. — [main.py](https://github.com/nwg-piotr/nwg-displays/blob/master/nwg_displays/main.py), [profiles.py](https://github.com/nwg-piotr/nwg-displays/blob/master/nwg_displays/profiles.py)
- It applies changes by writing the file and relying on Hyprland's autoreload: "Do not set `disable_autoreload true`… or you'll have to reload Hyprland manually." It has no confirm or revert timer. — [README](https://github.com/nwg-piotr/nwg-displays); [hyprmoncfg comparison](https://github.com/crmne/hyprmoncfg)
- Open bugs that matter here:
  - #151 (2026-11-10): profiles ignore or invert the "active" checkbox. This is exactly the "panel off" use case, though `nwg-displays-apply` respects it. #153 is a pending fix.
  - #154: detecting an existing Lua monitor config.
  - #143: apply reports success even when the compositor never loads the file.
  - #122: memory leak leading to the OOM killer.
  - #109: configs of disconnected monitors get overwritten.
  - #117: clamshell mode request.
  — [issues](https://github.com/nwg-piotr/nwg-displays/issues)
- Activity: about 1,132 stars (the most popular). 46 open issues. Last push and release v0.5.0 on 2026-10-20. **Nixpkgs has 0.5.0 (current).** The ArchWiki points to it for Hyprland monitor arrangement. — GitHub API; `nix eval`; [ArchWiki Hyprland](https://wiki.archlinux.org/title/Hyprland)
- It does not switch profiles automatically. — [hyprmoncfg comparison](https://github.com/crmne/hyprmoncfg)

**hyprmon (erans/hyprmon): TUI, Go with Bubble Tea, Hyprland only**
- Live apply with `A` through `hyprctl keyword monitor`, and revert to the previous config with `Z`. The hyprmoncfg table calls this "Partial (manual rollback)". — [README](https://github.com/erans/hyprmon); [hyprmoncfg](https://github.com/crmne/hyprmoncfg)
- Profiles: save with `P`, apply with `hyprmon --profile <name>`, stored in `~/.config/hyprmon/profiles/`. `--list-profiles --json` provides output for Waybar and similar bars. There is no daemon ("roadmap"). — [README](https://github.com/erans/hyprmon); [hyprmoncfg](https://github.com/crmne/hyprmoncfg)
- `desc:` output is an opt-in per monitor, added in v0.0.15 (2026-04-18). It is unavailable for identical monitors or ones without an EDID description. **Live apply still uses connector names.** — [README](https://github.com/erans/hyprmon); [releases](https://github.com/erans/hyprmon/releases)
- Mirror (`M`, with protection against circular mirror chains), VRR (off, on or fullscreen-only), HDR color mode with SDR brightness and saturation, 8/10-bit, CM (sRGB, Wide, HDR), and scale steps of 0.05. — [README](https://github.com/erans/hyprmon)
- Lua writer added in v0.0.16 (2026-05-18). It writes `~/.config/hypr/hyprmon.lua` and adds `require("hyprmon")` to `hyprland.lua`, with timestamped `.bak` backups. v0.0.14 added workspace migration on profile apply and clamshell docs. — [releases](https://github.com/erans/hyprmon/releases); [README](https://github.com/erans/hyprmon)
- Activity: 530 stars. Last release v0.0.17 (2026-05-18). Pushes since then are dependabot bumps (last 2026-11-16). **Nixpkgs has 0.0.17 (current).** — GitHub API; `nix eval`

**HyprDynamicMonitors (fiffeek/hyprdynamicmonitors): daemon plus TUI, Go**
- A daemon reacting to monitor, power (UPower) and lid events. It needs Hyprland IPC, UPower and D-Bus. — [README](https://github.com/fiffeek/hyprdynamicmonitors)
- The TUI edits position, scale, mode, rotation, VRR and enable/disable. "Ephemeral apply" goes through `hyprctl` with a Y/N confirm and isn't saved. Saving creates a `config.toml` profile with `required_monitors` matched **by description** (exact or regex), optionally gated on AC/BAT or lid state, plus a Go template between `# <<<<< TUI AUTO START/END` markers. — [TUI docs](https://hyprdynamicmonitors.filipmikina.com/docs/quickstart/tui/)
- It renders to a file you source, for example `~/.config/hypr/monitors.conf`. The hyprmoncfg table credits it with mirror support but no Lua and no safe revert. — [README](https://github.com/fiffeek/hyprdynamicmonitors); [hyprmoncfg](https://github.com/crmne/hyprmoncfg)
- **No Lua output yet.** Issue #151 "Hyprland switch to Lua" is open. PR #156 (opened 2026-10-30, unmerged) would switch freeze, the TUI and prepare to `hl.monitor({...})`. It is a breaking change, and the TUI markers change to `--`. The PR says hand-written templates "can already render Lua". It also claims "hyprlang support is removed in the latest release" of Hyprland (not verified here). — [PR #156](https://github.com/fiffeek/hyprdynamicmonitors/pull/156); [issues](https://github.com/fiffeek/hyprdynamicmonitors/issues)
- Activity: 368 stars. Last release **v1.4.0 (2025-12-01)**. Last commit 2026-02-02 (a TUI panic fix). It has stalled for about 9 months. **Nixpkgs has 1.4.0.** — GitHub API; `nix eval`
- Author's comparison post: [filipmikina.com blog](https://filipmikina.com/blog/hyprdynamicmonitors)

**wdisplays (artizirk/wdisplays, now treated as upstream): GUI, C with GTK3**
- Works on any compositor that implements wlr-output-management-unstable-v1. The README explicitly mentions Hyprland. — [README](https://github.com/artizirk/wdisplays)
- 1.3.0 (2026-09-28) adds an optional "Save to kanshi Config": apply writes the layout into the kanshi profile for the connected monitors and reloads kanshi. It also adds remembered options, Ctrl+Return to apply, negative positions, and many crash fixes (unplugging, overlays). There is no persistent Hyprland config output of its own, and the changes are live and temporary. — [1.3.0 release](https://github.com/artizirk/wdisplays/releases); [README](https://github.com/artizirk/wdisplays)
- Activity: 288 stars. **Nixpkgs has 1.3.0.** — GitHub API; `nix eval`

**way-displays (alex-courtis/way-displays): daemon with a YAML config**
- "Hyprland already provides all the features of way-displays. It may function, however it is explicitly not supported… Please do not raise issues." — [README](https://github.com/alex-courtis/way-displays)
- 2.0.0 (2026-08-16) moved to wlroots 0.20 and libyaml and added `--list`. 2.0.1 was released 2026-11-01. 382 stars. Nixpkgs has 2.0.1. — [releases](https://github.com/alex-courtis/way-displays/releases); `nix eval`

**CLI and daemon references**
- Versions in the nixpkgs pin: wlr-randr 0.5.0, kanshi 1.9.0, shikane 1.1.1. wlr-layout-ui 2.2.0 is also packaged; its successor "hyprlayout" (fdev31) is Hyprland-specific, has 2 stars and is not in nixpkgs. — `nix eval`; [GitHub search](https://github.com/fdev31/hyprlayout)

**Newer or minor tools (2025–2026)**
- **monitui** (nathaniel-fargo/monitui, Rust TUI): spatial canvas, presets, 10 s confirm window, CLI apply. 46 stars, last push 2026-03-14, not in nixpkgs. — [LinuxLinks](https://www.linuxlinks.com/monitui-tui-wrangling-hyprland-monitors/); GitHub API
- **Noctalia "Monitor Layout" plugin**: drag positions and change resolution, scale and transform from inside Noctalia, applied via `hyprctl`. Making changes permanent means pasting the generated lines into `hyprland.conf` (hyprlang wording, so possibly outdated for Lua). Noctalia appears to have no built-in display panel. — [noctalia.dev plugin](https://noctalia.dev/plugins/monitor-layout)
- Tiny projects (1–10 stars, ignore for production):
  - Monitor-TUI-Omarchy (10★)
  - ImFelipeOliveira/hyprland-monitors (GUI, Lua, auto-revert, 1★)
  - hypr-monitor-tui (GeorgeDakhil)
  - IoannisNezis/hyprmon (iced GUI, 1★; different from erans/hyprmon)
  - hyprpier (Thunderbolt dock profiles)
  - hyprland-monitorprofile (serial-keyed)
  - coffebar/hyprland-monitor-attached (50★, runs a script on attach)

  — [GitHub search](https://github.com/search?q=hyprland+monitor&type=repositories)

### Inferences
- Hyprland implements wlr-output-management, which is why wdisplays, wlr-randr and kanshi work. But changes made that way are runtime-only, and Hyprland-native tools (hyprctl/IPC plus generated config) expose more settings: mirror, bitdepth, CM/HDR and `monitorv2`.
- On NixOS with a declarative Hyprland Lua config, any tool that appends `require(...)` to `hyprland.lua` will fail if that file is a read-only Home Manager symlink. Examples are hyprmon (auto-adds) and hyprmoncfg (appends a line). The user should add the `require` line manually in their Nix-managed config and let the tool own only its generated file. hyprmoncfg says read-only dotfiles are "left alone with a diagnostic".
- For "panel off only when my personal monitor (by serial) is connected":
  - **hyprmoncfg** fits best: a daemon, serial matching, Lua output, revert, and in nixpkgs, though the pinned version is stale.
  - **Monique** is a close second (GUI, serial matching, 10 s revert, NixOS module via flake, kanshi export).
  - nwg-displays can do it manually, but its profiles currently have the active-checkbox bug (#151) and nothing switches automatically.

### Gaps
- I did not verify whether Hyprland's latest release fully removed hyprlang (claimed in HDM PR #156).
- Hyprland wiki "Useful utilities" page: not fetched.
- I did not check Reddit (r/hyprland, r/unixporn) for reputation or user complaints.
- Exact HDR/bitdepth coverage in the hyprmoncfg editor: the README mentions HDR/ICC calibration per profile, but no 10-bit or CM toggle is shown in the editor feature list.
- Whether nixpkgs builds wdisplays with kanshi support enabled: unknown.
- Whether nwg-displays' Lua output uses `desc:` when `use-desc` is on: probable given the #140 fix ("descriptions with hashes in lua"), but not confirmed in the code.

## Q2. Maintenance, packaging and popularity

### Takeaway
As of 2026-11-19, the most active projects are hyprmoncfg (releases weekly, 483★), nwg-displays (most stars at about 1.1k, v0.5.0 in October 2026) and Monique (v0.8.3 in September 2026). hyprmon has been quiet since May 2026 apart from dependabot bumps. HyprDynamicMonitors has stalled since February 2026 and lacks Lua support.

### Cited Findings
| Tool | Stars | Latest release | Last push | nixpkgs (user pin) |
|---|---|---|---|---|
| nwg-displays | ~1,132 | v0.5.0 2026-10-20 | 2026-10-20 | 0.5.0 |
| hyprmon (erans) | 530 | v0.0.17 2026-05-18 | 2026-11-16 (deps) | 0.0.17 |
| hyprmoncfg | 483 | v1.30.0 2026-11-19 | 2026-11-19 | 1.22.1 (stale) |
| way-displays | 382 | 2.0.1 2026-11-01 | 2026-11-05 | 2.0.1 |
| HyprDynamicMonitors | 368 | v1.4.0 2025-12-01 | 2026-02-02 | 1.4.0 |
| wdisplays (artizirk) | 288 | 1.3.0 2026-09-28 | 2026-10-05 | 1.3.0 |
| Monique | 202 | v0.8.3 2026-09-30 | 2026-11-09 | not packaged (flake + NixOS module) |
| monitui | 46 | n/a | 2026-03-14 | not packaged |

Sources: GitHub REST API (`repos/*`, `releases`, `commits`) on 2026-11-19, and `nix eval nixpkgs#<pkg>.version` with the user's flake inputs. Repos: [nwg-displays](https://github.com/nwg-piotr/nwg-displays), [hyprmon](https://github.com/erans/hyprmon), [hyprmoncfg](https://github.com/crmne/hyprmoncfg), [way-displays](https://github.com/alex-courtis/way-displays), [HDM](https://github.com/fiffeek/hyprdynamicmonitors), [wdisplays](https://github.com/artizirk/wdisplays), [Monique](https://github.com/ToRvaLDz/monique), [monitui](https://github.com/nathaniel-fargo/monitui).

### Inferences
- hyprmoncfg ships very often (v1.29.1 → v1.30.0 in 4 days). Pinning nixpkgs gives a version months behind. Using the upstream flake or an overlay may be preferable, if one exists (not verified).
- A large share of 2026 changes across these projects are Lua-migration fixes, so the Lua paths are young code.

### Gaps
- I found no reliable community reputation data (Reddit or forum sentiment) within the call budget.

## Q3. Combining with profile daemons (kanshi, shikane, HyprDynamicMonitors) and exporting configs

### Takeaway
Two GUIs export natively to kanshi: wdisplays 1.3.0 (save on apply, reloads kanshi) and Monique (`.kanshi` export of all profiles). hyprmoncfg and Monique are their own profile daemons, as is HDM. Nothing found exports to shikane. Running two daemons that write config files at once (for example kanshi plus a Hyprland-config writer) will race. hyprmoncfg explicitly addresses this with a writer lock, but only among its own clients.

### Cited Findings
- wdisplays: "Save to kanshi Config: Writes the applied layout to your kanshi config… for the connected monitors, or adds a new one, and reloads kanshi." Can be disabled at build time with `-Dkanshi=disabled`. — [README](https://github.com/artizirk/wdisplays); [1.3.0 release](https://github.com/artizirk/wdisplays/releases)
- Monique: optionally writes every saved profile to a `.kanshi` file, and also runs its own `moniqued`. — [README](https://github.com/ToRvaLDz/monique)
- hyprmoncfg: its profiles carry generated `.conf` and `.lua` sidecars that remain usable without the tool. It uses one-writer IPC. — [README](https://github.com/crmne/hyprmoncfg)
- HDM: the TUI writes profiles straight into the HDM daemon's `config.toml`. It is designed as the TUI and daemon pair (the "Autorandr+Arandr for Hyprland" description). — [TUI docs](https://hyprdynamicmonitors.filipmikina.com/docs/quickstart/tui/); GitHub repo description
- hyprmon: `--profile <name>` and `--list-profiles --json` let external scripts or bars trigger profiles. It has no daemon. — [README](https://github.com/erans/hyprmon)
- kanshi 1.9.0 and shikane 1.1.1 are in nixpkgs (and Home Manager has `services.kanshi`; the module was not re-verified here). — `nix eval`

### Inferences
- kanshi and shikane act through wlr-output-management, so they cannot set Hyprland-only options (mirror, bitdepth, CM/HDR) and will fight with Hyprland's own `monitor` rules on reload. Pairing wdisplays with kanshi is the generic wlroots route, but it is the weakest option for HDR/10-bit on Hyprland.
- For the user's NixOS setup, there are two reasonable patterns. One is a tool-owned generated Lua file (hyprmoncfg, Monique, nwg-displays, hyprmon), `require`d from the Nix-managed `hyprland.lua`, with the profile JSON committed to dotfiles. The other is a declarative static fallback in Nix plus a daemon (hyprmoncfgd or moniqued) that overrides it at runtime.

### Gaps
- No tool found exports to shikane.
- Unverified whether hyprmoncfg's generated Lua file loads correctly when `hyprland.lua` is a Home Manager store symlink and the append step is skipped.
