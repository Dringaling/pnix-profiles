<!-- SPDX-FileCopyrightText: 2026 Dringaling -->
<!-- SPDX-License-Identifier: CC0-1.0 -->

# Changelog

All notable changes to `pnix-profiles` will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.1.0] - 2026-12-05

Initial public release of `pnix-profiles`.

### Added
- **28 curated Void Linux (`xbps`) profiles** under `cached_profiles/void/`:
  - Desktop & appearance: `xfce`, `gnome`, `kde`, `noctalia`, `theme`, `xfce-theme-orchis`, `whitesur-require`, `recent-folders`
  - Fonts & input: `base-fonts`, `vietnamese-fonts`, `fcitx5-lotus`
  - Browsers & office: `brave`, `chrome-src`, `onlyoffice`, `wps-office-src`, `copy-image-to-clipboard`
  - Development & terminal: `dev-tools`, `tmux`, `beauty-terminal`, `crush-copy`, `nix-opencode`, `nix-goose`, `xbps-src-tools`
  - Utilities & virtualization: `archive`, `sys-utilities`, `syncthing`, `virtualbox-ose`, `wine`
- **Full & minimal profile templates:** English canonical `full` and comment-free `minimal` templates for Void (`templates/void/`), starter templates for Debian (`templates/debian/`) and Arch (`templates/arch/`), plus Vietnamese localized template comments (`templates/lang/vi/{common,void}.log`).
- **Search & recommendation metadata:** Curated `catalog/void-catalog.tsv`, multilingual query expansion `catalog/keyword-map.tsv`, directed recommendations `catalog/recommend.tsv`, and data-driven `pnix.fzf.conf` preview layout.
- **Standardized profile metadata:** All Void profiles follow the canonical 4-group field layout with bilingual (English + Vietnamese) `LONG_DESC`, concise `DESC`, and clean discovery `TAGS` (using `pnix` without redundant `metapackage` tags).
