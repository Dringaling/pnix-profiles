<!-- SPDX-FileCopyrightText: 2026 Dringaling -->
<!-- SPDX-License-Identifier: CC0-1.0 -->

> **Language:** **English** | [Tiếng Việt](README.vi.md)

# pnix-profiles

Upstream declarative profile catalog, templates, and search metadata for [`pnix`](https://github.com/Dringaling/pnix).

Every file in this repository is plain UTF-8 text (no binaries, archives, images, fonts, or symlinks). Upstream directories are **read-only** at runtime; all user edits, enabled symlinks, archives, and sync backups live inside the gitignored `local/` overlay.

## Directory layout

```text
pnix-profiles/
├── cached_profiles/<distro>/<name>/   # Read-only upstream profile definitions (.conf, hooks, assets)
├── templates/
│   ├── <distro>/                      # Full & minimal .conf and -hooks.sh templates
│   └── lang/<lang>/                   # Shared (common.log) and per-distro (<distro>.log) template comments
├── catalog/                           # Curated search catalog, keyword map, and recommendations
├── pnix.fzf.conf                      # Data-driven preview field configuration for fzf
└── local/                             # Gitignored user overlay (profiles/, cached_profiles/, unused/, backup/)
```

## Included Void Linux profiles (v0.1.0)

28 curated Void Linux (`xbps`) profiles covering:
- **Desktops & themes:** `xfce`, `gnome`, `kde`, `noctalia`, `theme`, `xfce-theme-orchis`, `whitesur-require`, `recent-folders`
- **Fonts & input:** `base-fonts`, `vietnamese-fonts`, `fcitx5-lotus`
- **Browsers & office:** `brave`, `chrome-src`, `onlyoffice`, `wps-office-src`, `copy-image-to-clipboard`
- **Development & terminal:** `dev-tools`, `tmux`, `beauty-terminal`, `crush-copy`, `nix-opencode`, `nix-goose`, `xbps-src-tools`
- **Utilities & virtualization:** `archive`, `sys-utilities`, `syncthing`, `virtualbox-ose`, `wine`

## Templates & localized comments

- **Full templates** (`pnix-profile.conf.template` + `pnix-profile-hooks.sh.template`): canonical English comments with all supported fields ordered cleanly (Identity & Metadata → Repos/Warnings/Dependencies → Hooks & Managed Paths → Advanced Overrides). When `PNIX_LANG != en`, `pnix-init` automatically injects localized comments from `templates/lang/<lang>/{common,<distro>}.log`.
- **Minimal templates** (`pnix-profile-min.conf.template` + `pnix-profile-min-hooks.sh.template`): 6 core fields with zero comments (`pnix-init --min`).

## Contributing profiles

1. Fork or create a profile in `local/cached_profiles/<distro>/<name>/` with `pnix-init` or `pnix-edit`.
2. Validate it with `make check-profiles` and `scripts/catalog-check.sh` from `pnix-cores`.
3. Submit upstream via `pnix-contribute` (or a Pull Request targeting `contrib/review`).

## Changelog & License

- Release history: [CHANGELOG.md](CHANGELOG.md)
- License: **CC0-1.0** (Public Domain Dedication — see [LICENSE](LICENSE))
