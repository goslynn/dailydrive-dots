# Clean install on NixOS

A guide to bringing this environment up — KDE Plasma 6 + Krohnkite, matugen
colours — from an empty machine. This repo's `nixos` branch holds both the
dotfiles and the system declaration.

> For day-to-day use once installed, skip to [Daily operation](#daily-operation).
> For what each key does and how each tool is changed, `README.md` still
> applies.

---

## What this guide assumes

- AMD laptop (Ryzen + Radeon iGPU), **UEFI** boot.
- A disk that will be **wiped entirely**. If you need to keep partitions,
  adapt step 2 and don't copy the commands blindly.
- A single user: `vgonz`.
- An internet connection for the whole install.

What is **not** in this repo and has to come from your backups:

| What | Where it goes |
|---|---|
| Wallpaper gallery | `~/Pictures/Wallpapers/` |
| SSH / GPG keys | `~/.ssh/`, `~/.gnupg/` |
| git identity (`user.name`, `user.email`) | `git config --global` |

---

## 1. Boot the installer

Download the NixOS **minimal** ISO (`nixos-minimal-*-x86_64-linux.iso`) from
<https://nixos.org/download>, write it to a USB stick and boot from it.

Once inside:

```bash
sudo -i                      # the installer works as root
loadkeys us
```

Wired network: nothing to do. Over Wi-Fi:

```bash
systemctl start wpa_supplicant
wpa_cli
# > add_network / set_network 0 ssid "MyNetwork" / set_network 0 psk "password"
# > enable_network 0 / quit
ping -c3 nixos.org
```

---

## 2. Partition and install the base

Identify the disk (`lsblk`). What follows assumes `/dev/nvme0n1`;
**replace it with yours** — these commands erase data.

```bash
parted /dev/nvme0n1 -- mklabel gpt
parted /dev/nvme0n1 -- mkpart ESP fat32 1MiB 1GiB
parted /dev/nvme0n1 -- set 1 esp on
parted /dev/nvme0n1 -- mkpart root ext4 1GiB 100%

mkfs.fat -F 32 -n BOOT /dev/nvme0n1p1
mkfs.ext4 -L nixos      /dev/nvme0n1p2

mount /dev/disk/by-label/nixos /mnt
mkdir -p /mnt/boot
mount -o umask=077 /dev/disk/by-label/BOOT /mnt/boot
```

Generate the hardware configuration and install a minimal base:

```bash
nixos-generate-config --root /mnt
nixos-install                 # asks for the root password at the end
reboot
```

> This installs a bare NixOS on purpose. The real configuration is applied in
> step 4, from the installed system, so the `hardware-configuration.nix` that
> `nixos-generate-config` produces is this machine's.

---

## 3. First boot: user and network

Log in as `root` with the password you set and create your user:

```bash
useradd -m -G wheel vgonz
passwd vgonz
```

Connect to the network if needed (`nmtui` isn't there yet; use `wpa_cli` as
above), and switch to `vgonz`:

```bash
su - vgonz
```

---

## 4. Apply this configuration

```bash
nix-shell -p git --run 'git clone -b nixos https://github.com/goslynn/dailydrive-dots.git ~/.dotfiles'
~/.dotfiles/install.sh
```

Or in one go:

```bash
nix-shell -p curl --run 'curl -fsSL https://raw.githubusercontent.com/goslynn/dailydrive-dots/nixos/install.sh' | bash
```

The script is **re-runnable**: if something fails halfway, fix it and run it
again. In order, it:

| Step | What it does | How to check |
|---|---|---|
| 1 | Checks NixOS, network and git | fails with a clear message if not |
| 2 | Clones the repo into `~/.dotfiles` | `git -C ~/.dotfiles log -1` |
| 3 | Copies `/etc/nixos/hardware-configuration.nix` into the repo | `git -C ~/.dotfiles status` shows it modified |
| 4 | `nixos-rebuild switch --flake ~/.dotfiles#laptop` | takes a while; little is compiled, almost everything comes from the cache |
| 5 | Creates `~/Pictures/Wallpapers` | — |

> **About step 3:** the repo's `hardware-configuration.nix` is a
> *placeholder* that describes no real disk. It only exists so the flake
> evaluates before anything is installed. The script replaces it with your
> machine's — commit that change, but don't expect it to work on another
> computer.

When it finishes: reboot.

```bash
sudo reboot
```

---

## 5. After the first login

**SDDM** greets you. Pick the *Plasma (Wayland)* session and log in.

One manual thing is left: **restore your wallpapers** into
`~/Pictures/Wallpapers/`. The first wallpaper (and matugen's palette) comes
from the image named by `wallpaper` in `nix/home/plasma/default.nix`; if it
doesn't exist, `rice-theme` uses a fallback colour. Then pick whichever you
like with Meta+Shift+D.

Optionally, run `nix develop` once inside `~/.dotfiles` to install the git
pre-commit hook with the repo rules (`nix/checks.nix`).

---

## Daily operation

| Change | How it is applied |
|---|---|
| Edit a config in the repo (`nvim`, `zsh`, `yazi`, …) | Nothing: they are live symlinks into `~/.dotfiles` |
| Change the KDE rice (shortcuts, panel, Krohnkite) | Edit `nix/home/plasma/default.nix` → `nixos-rebuild switch` |
| Add or remove a package | Edit `nix/home/packages.nix` or `nix/system/packages.nix` → `sudo nixos-rebuild switch --flake ~/.dotfiles#laptop` |
| Change something system-wide (services, SDDM, Plasma) | Edit `nix/system/*.nix` → the same `nixos-rebuild switch` |
| Update everything | `nix flake update --flake ~/.dotfiles && sudo nixos-rebuild switch --flake ~/.dotfiles#laptop` |
| Try without making it permanent | `sudo nixos-rebuild test --flake ~/.dotfiles#laptop` (leaves the bootloader alone) |
| Undo | `sudo nixos-rebuild switch --rollback`, or pick another generation in the boot menu |
| Clean old generations | Automatic: weekly `nix.gc`, deletes anything older than 30 days |

**Where to change what:**

```
nix/hosts/laptop/         boot, locale, user, nix settings
nix/system/desktop.nix    plasma, sddm, fonts, dconf, zsh
nix/system/services.nix   pipewire, udisks2, bluetooth
nix/system/packages.nix   system packages
nix/home/dotfiles.nix     the symlinks into ~/.dotfiles
nix/home/packages.nix     user packages
nix/home/plasma/          the KDE rice (plasma-manager) + matugen
nix/checks.nix            formatting, lints and repo rules
```

### Why the dotfiles don't live in `/nix/store`

`nix/home/dotfiles.nix` uses `mkOutOfStoreSymlink`, so `~/.config/nvim`
points at `~/.dotfiles/nvim/.config/nvim` and **not** at a read-only symlink
into the store. That is on purpose: btop rewrites its `btop.conf` on exit,
and lazy.nvim and `:LazyExtras` rewrite `lazy-lock.json` and `lazyvim.json`.
Against the store, all those writes would fail.

Two consequences:

- Those writes land **inside the repo** and show up in `git status`. That is
  expected.
- **`~/.dotfiles` is a dependency of the environment.** If you delete or move
  the repo, the configs are left dangling. Don't move it without updating
  `dotfiles.nix`.

---

## Troubleshooting

**No graphical environment and I can't log in.**
Pick an earlier generation in the boot menu. From a TTY (`Ctrl+Alt+F2`),
`sudo nixos-rebuild switch --rollback`.

**Sound drops out when using the microphone over Bluetooth.**
It is WirePlumber's A2DP → HSP/HFP profile switch, not a fault. It is left
that way on purpose; see the comment in `nix/system/services.nix`.

**A hand-downloaded binary won't start** (`No such file or directory` on an
executable that does exist). It expects `/lib64/ld-linux-x86-64.so.2`, which
does not exist on NixOS. Use the nixpkgs package, or a `nix-shell`/devShell.
`nix-ld` (`nix/system/gaming.nix`) covers the usual cases; if a lib is
missing, add it to `programs.nix-ld.libraries` there.
