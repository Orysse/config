# thinkpad — dendritic NixOS config

NixOS configuration for my `thinkpad`, built with the dendritic pattern (flake-parts + [import-tree](https://github.com/vic/import-tree)) instead of a hand-maintained module list.

## Screenshots

The playing album as the wallpaper (niri, waybar, poster):

![Desktop with the album cover as wallpaper](./.github/desktop.jpg)

Neovim with the diff overlay, next to a terminal:

![Neovim diff overlay beside a terminal](./.github/tiled.jpg)

The file picker:

![Neovim file picker](./.github/picker.jpg)


## Structure

```
modules/
├─ parts.nix     flake-parts systems
├─ features/     one app per folder — perSystem package + nixosModule
├─ system/       core system modules (boot, users, network, impermanence)
├─ flavors/      optional per-host profiles (ai, dev, infra, security, secrets, wireguard, gaming)
└─ hosts/        nixosConfigurations
```

## Key facts

- No home-manager — programs are configured via [nix-wrapper-modules](https://github.com/BirdeeHub/nix-wrapper-modules) instead.
- `/` is tmpfs; only `/nix` and `/persistent` survive a reboot ([preservation](https://github.com/nix-community/preservation)).
- Disk layout is fully declarative via [disko](https://github.com/nix-community/disko) (GPT + LUKS + btrfs).
- Secrets are decrypted via [sops-nix](https://github.com/Mic92/sops-nix), keyed to a YubiKey or the host's SSH key, pulled from a separate encrypted repo (`nix-secrets`).
- Desktop: niri, waybar, wob, mako, kanshi, fuzzel, kitty, tmux, zsh, nvim — Everforest Dark Medium throughout.
- Every feature is independently runnable: `nix run .#kitty`, `nix build .#zsh`, etc.

## Docs

- [New host bootstrap](./docs/new-host-bootstrap.md) — disk setup, password hashes, registering a host as a secrets recipient.
- [Desktop (niri, stock tools)](./docs/laptop-stock.md) — design and build steps of the current desktop.
- [Secure boot / measured boot host enrollment](./docs/secure-boot-enrollment.md) — continues from there: lanzaboote + Secure Boot + TPM2 LUKS unlock.

## Commands

```bash
nix flake check
nix build .#nixosConfigurations.thinkpad.config.system.build.toplevel
nh os switch
```
