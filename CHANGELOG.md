<!-- SPDX-FileCopyrightText: 2026 Dringaling -->
<!-- SPDX-License-Identifier: CC0-1.0 -->

# Changelog

All notable changes to `pnix-profiles` will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.1.0] - 2026-12-20

Initial public release of `pnix-profiles`.

### Added
- **40 curated Void Linux (`xbps`) profiles** under `cached_profiles/void/`:
  - Desktop & appearance: `xfce`, `gnome`, `kde`, `hyprland`, `noctalia`, `theme`, `xfce-theme-orchis`, `whitesur-require`, `recent-folders`
  - Fonts & input: `base-fonts`, `vietnamese-fonts`, `fcitx5-lotus`, `fcitx5-ngosen`
  - Browsers, notes & office: `brave`, `chrome-src`, `librewolf`, `obsidian`, `onlyoffice`, `wps-office-src`, `copy-image-to-clipboard`
  - Development & terminal: `dev-tools`, `pnix-dev`, `tmux`, `beauty-terminal`, `crush-copy`, `nix-opencode`, `nix-goose`, `xbps-src-tools`, `vup-tools`
  - Utilities & virtualization: `archive`, `bottles`, `sys-utilities`, `syncthing`, `virtualbox-ose`, `wine`
  - Community repo pilot profiles: `crc-brgvos`, `crc-d77void`, `crc-hyprland`, `crc-librewolf`, `crc-odyssey`
- **Full & minimal profile templates:** English canonical `full` and comment-free `minimal` templates for Void (`templates/void/`), starter templates for Debian (`templates/debian/`) and Arch (`templates/arch/`), including `PRE_DEP_PROFILES` and `VUP_DEPS` fields, normalized template tags, `xbps-binpkgs` / `SRC_CLEAN=clean` defaults, plus Vietnamese localized template comments (`templates/lang/vi/{common,void}.log`).
- **Split per-distro catalog & overlay metadata:** Unified TSV schema grouped under `catalog/void/` (`void-profiles.tsv`, `void-official.tsv`, `void-community.tsv`, `void-community-repos.tsv`, `void-recommend.tsv`), shared `catalog/keyword-map.tsv` and `catalog/taxonomy.toml`, Vietnamese description overrides (`catalog/void/lang/vi/void-desc-override.tsv`), and data-driven `pnix.fzf.conf` preview layout.
- **Standardized profile metadata:** Void profiles follow the canonical 4-group field layout with bilingual (English + Vietnamese) `LONG_DESC`, concise `DESC`, `$HOME`-safe `OWNED_PATHS` / `CONFIG_PATHS`, and normalized discovery `TAGS`.
