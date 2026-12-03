# Trading Journal

Diari trading + PnL MT5 + review + news ForexFactory + beza harian + favorit Kiraan Gold.
Satu kod (`www/`) untuk **web/PWA** (Netlify) dan **app Android** (Capacitor).

## Download app Android

**https://github.com/hamzahkojai/journaltrading/releases/latest/download/TradingJournal.apk**

Buka link kat phone → download → Install (benarkan "Install unknown apps" untuk Chrome/My Files kali pertama).
Update: install APK baru atas app lama — data kekal (kunci signing sama setiap build).
App pun akan tunjuk banner "Update app ada" bila ada build baru.

## Struktur

| Folder | Isi |
|---|---|
| `www/` | Web app (index.html satu fail, PWA, font offline) |
| `android/` | Projek Capacitor Android (splash tanpa ikon → terus animasi intro) |
| `netlify/functions/sync.mjs` | API `/api/sync` (Netlify Blobs) — EA hantar trade, app tarik |
| `mt5/TradingJournalSync.mq5` | EA MT5 auto-sync trade + beza |
| `laptop-autostart/` | Auto buka MT5 bila laptop on |
| `apps-script/sync.gs` | Apps Script Kiraan Gold (favorit + gambar + news) |

## Build APK (automatik)

Setiap push ke `main` (fail `www/`, `android/`, config) → GitHub Actions build APK signed → Release baru.
Manual: tab **Actions → Build APK Android → Run workflow**.

Perlu sekali je: repo secret **`ANDROID_KEY_PASSWORD`** (Settings → Secrets and variables → Actions).
Keystore: `android/app/tj-release.keystore` (alias `tradingjournal`). Jangan tukar/hilangkan password — kalau hilang, update kena uninstall (data hilang).

## Ciri app Android (v5.0)

- Intro animasi terus (tiada ikon splash), status bar ikut tema terang
- Notif news HIGH 5/15/30 minit sebelum keluar (USD / semua)
- Peringatan harian tulis diari (masa pilih sendiri)
- Backup → share terus ke Google Drive / WhatsApp / Files
- Butang back Android: tutup gambar → balik page → minimize
- Auto sync bila buka semula app, getar bila simpan
- Semak update dari GitHub Releases
- Font offline (tak perlu internet untuk UI)

## Pindah data dari PWA lama

PWA lama (Chrome) → Tetapan → **Backup penuh** → simpan fail →
App baru → **Restore dari backup**. Sync Key, URL Kiraan Gold & Sheet ikut sekali (kalau backup dari v5.0).
