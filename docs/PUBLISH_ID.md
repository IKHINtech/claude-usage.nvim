# Panduan publikasi GitHub — IKHINtech

Target repository: **IKHINtech/claude-usage.nvim**.

Paket ini adalah kandidat rilis pertama, bukan repository yang sudah dipublikasikan. Versi internal plugin tetap 1.0.0; tag publik awal yang disarankan adalah v1.0.0-rc.1. Gunakan tag v1.0.0 hanya setelah pengujian native diselesaikan.

## 1. Persiapan

Ekstrak ZIP GitHub-ready ke folder proyek baru. Buka terminal dari folder claude-usage.nvim yang berisi README.md (bukan folder induknya).

```bash
git init -b main
git add .
python3 scripts/preflight.py
git diff --cached --stat
git diff --cached
git commit -m "Initial public release candidate"
```

Preflight memeriksa file dalam Git index. Tetap periksa diff secara manual dan jangan ikutkan file Claude settings, transcript, API key atau cache. Jika Git meminta identitas commit, gunakan nama dan email GitHub Anda.

## 2. Push

Jika GitHub CLI sudah terpasang, lakukan:

```bash
gh auth login
gh auth status
gh api user --jq .login
```

Pastikan akun IKHINtech dan pilih apakah akan langsung bersifat publik. Untuk repository publik baru:

```bash
gh repo create IKHINtech/claude-usage.nvim --public \\
  --source=. --remote=origin --push \\
  --description "Native Claude Code usage monitor, analytics and agent room for Neovim / LazyVim"
```

Jika ingin validasi secara privat, ganti --public dengan --private. Jika repository sudah ada, jangan jalankan perintah create; periksa history remote terlebih dahulu. Alternatif tanpa gh: buat repository kosong di https://github.com/new, tanpa menambahkan README/license/gitignore, lalu:

```bash
git remote add origin https://github.com/IKHINtech/claude-usage.nvim.git
git push -u origin main
```

Pilih salah satu cara, tidak perlu menjalankan keduanya.

## 3. Validasi dan prerelease

Buka tab Actions. Tunggu seluruh matrix Linux/macOS dan Neovim 0.10.4/stable selesai. Jangan menyebut rilis stable jika ada kegagalan. Setelah CI lulus, buat tag kandidat:

```bash
git tag -a v1.0.0-rc.1 -m "claude-usage.nvim v1.0.0-rc.1"
git push origin v1.0.0-rc.1
gh release create v1.0.0-rc.1 --verify-tag --prerelease \\
  --title "claude-usage.nvim v1.0.0-rc.1" --notes-file RELEASE_NOTES.md
```

Lanjutkan end-to-end test pada LazyVim di Linux atau Mac. Gunakan examples/lazyvim-github.lua, ganti branch main dengan tag RC, dan gabungkan konfigurasi sebelumnya. Hapus deklarasi plugin lokal yang duplikat. Jalankan :Lazy sync, restart, lalu :checkhealth claude-usage dan :ClaudeUsageRoom.

**Bridge statusLine:** lokasi script berubah ketika plugin beralih ke instalasi GitHub. Ulangi :ClaudeUsageSetup untuk setiap profil yang memakai bridge, backup settings.json, dan merge property statusLine yang baru.

## 4. Stable

Setelah CI dan checklist manual di RELEASE.md lulus, update README dan release notes sesuai hasil pengujian aktual, push perubahan, tunggu CI kembali lulus, dan buat tag stable:

```bash
git tag -a v1.0.0 -m "claude-usage.nvim v1.0.0"
git push origin v1.0.0
gh release create v1.0.0 --verify-tag --title "claude-usage.nvim v1.0.0" --notes-file RELEASE_NOTES.md
```

Untuk instalasi stable ubah branch main menjadi tag = "v1.0.0" pada konfigurasi LazyVim.

Panduan lengkap: [RELEASE.md](../RELEASE.md).
