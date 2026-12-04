<!-- SPDX-FileCopyrightText: 2026 Dringaling -->
<!-- SPDX-License-Identifier: CC0-1.0 -->

> **Ngôn ngữ:** [English](README.md) | **Tiếng Việt**

# pnix-profiles

Kho dữ liệu profile khai báo, mẫu template và catalog tìm kiếm chính thức cho [`pnix`](https://github.com/Dringaling/pnix).

Toàn bộ tệp trong repository này đều là văn bản thuần UTF-8 (không chứa binary, file nén, ảnh, font hay symlink). Các thư mục upstream luôn **chỉ đọc** khi chạy; mọi tùy biến cá nhân, symlink đang bật, bản lưu trữ và sao lưu đồng bộ đều nằm trong thư mục `local/` (đã gitignore).

## Cấu trúc thư mục

```text
pnix-profiles/
├── cached_profiles/<distro>/<name>/   # Định nghĩa profile upstream chỉ đọc (.conf, hooks, assets)
├── templates/
│   ├── <distro>/                      # Template .conf và -hooks.sh bản đầy đủ (full) & tối giản (minimal)
│   └── lang/<lang>/                   # Chú thích bản địa hóa dùng chung (common.log) và theo distro (<distro>.log)
├── catalog/                           # Catalog tìm kiếm, bảng từ khóa và gợi ý cài đặt
├── pnix.fzf.conf                      # Cấu hình các trường hiển thị preview của fzf
└── local/                             # Lớp dữ liệu người dùng (profiles/, cached_profiles/, unused/, backup/)
```

## Bộ profile Void Linux có sẵn (v0.1.0)

28 profile Void Linux (`xbps`) được chọn lọc sẵn:
- **Desktop & giao diện:** `xfce`, `gnome`, `kde`, `noctalia`, `theme`, `xfce-theme-orchis`, `whitesur-require`, `recent-folders`
- **Font & bộ gõ:** `base-fonts`, `vietnamese-fonts`, `fcitx5-lotus`
- **Trình duyệt & văn phòng:** `brave`, `chrome-src`, `onlyoffice`, `wps-office-src`, `copy-image-to-clipboard`
- **Lập trình & terminal:** `dev-tools`, `tmux`, `beauty-terminal`, `crush-copy`, `nix-opencode`, `nix-goose`, `xbps-src-tools`
- **Tiện ích & ảo hóa:** `archive`, `sys-utilities`, `syncthing`, `virtualbox-ose`, `wine`

## Template & chú thích đa ngôn ngữ

- **Template đầy đủ (`full`):** `pnix-profile.conf.template` và `pnix-profile-hooks.sh.template` dùng chú thích tiếng Anh chuẩn ngắn gọn theo 4 nhóm trường trực quan (Định danh & Metadata → Kho/Cảnh báo/Phụ thuộc → Hooks & Đường dẫn quản lý → Tùy chọn nâng cao). Khi `PNIX_LANG != en`, `pnix-init` tự động chèn chú thích bản địa hóa từ `templates/lang/<lang>/{common,<distro>}.log`.
- **Template tối giản (`minimal`):** `pnix-profile-min.conf.template` và `pnix-profile-min-hooks.sh.template` chỉ gồm 6 trường cốt lõi không chú thích (`pnix-init --min`).

## Đóng góp profile

1. Tạo hoặc chỉnh sửa profile trong `local/cached_profiles/<distro>/<name>/` bằng `pnix-init` hoặc `pnix-edit`.
2. Kiểm tra hợp lệ bằng `make check-profiles` và `scripts/catalog-check.sh` từ `pnix-cores`.
3. Gửi đóng góp lên upstream qua `pnix-contribute` (hoặc Pull Request vào nhánh `contrib/review`).

## Nhật ký thay đổi & Giấy phép

- Lịch sử phiên bản: [CHANGELOG.md](CHANGELOG.md)
- Giấy phép: **CC0-1.0** (Hiến tặng phạm vi công cộng — xem [LICENSE](LICENSE))
