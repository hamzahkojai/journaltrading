/**
 * KIRAAN GOLD + TRADING JOURNAL — sync.gs
 * Simpan favorit, jurnal & gambar Kiraan Gold dalam Google Drive kau (folder KIRAAN_SYNC).
 * Trading Journal baca data yang sama (baca je).
 *
 * SETUP (sekali je):
 * 1. Buka https://script.google.com → New project → padam semua code → tampal fail ni.
 * 2. Tukar TOKEN kat bawah kepada kod rahsia kau sendiri (huruf/nombor, panjang sikit).
 * 3. Save (ikon disket) → Deploy → New deployment → ⚙ Select type: Web app
 *      Execute as: Me
 *      Who has access: Anyone
 *    → Deploy → Authorize access → pilih akaun Google kau → Advanced → Go to project → Allow.
 * 4. Copy "Web app URL" (berakhir /exec).
 * 5. Tampal URL + TOKEN dalam Kiraan Gold (Lain-lain → Simpan online) dan dalam
 *    Trading Journal (Tetapan → Kiraan Gold · favorit harian).
 *
 * Kalau ubah code ni nanti: Deploy → Manage deployments → ✎ Edit → Version: New version → Deploy
 * (URL kekal sama).
 */

const TOKEN = 'TUKAR-KOD-RAHSIA-NI';
const FOLDER_NAME = 'KIRAAN_SYNC';
const FF_FEED = 'https://nfs.faireconomy.media/ff_calendar_thisweek.json';

/* ---------------- helpers ---------------- */
function out_(o) {
  return ContentService.createTextOutput(JSON.stringify(o)).setMimeType(ContentService.MimeType.JSON);
}
function folder_() {
  const it = DriveApp.getFoldersByName(FOLDER_NAME);
  return it.hasNext() ? it.next() : DriveApp.createFolder(FOLDER_NAME);
}
function sub_(name) {
  const f = folder_(), it = f.getFoldersByName(name);
  return it.hasNext() ? it.next() : f.createFolder(name);
}
function readText_(fold, name) {
  const it = fold.getFilesByName(name);
  return it.hasNext() ? it.next().getBlob().getDataAsString() : null;
}
function writeText_(fold, name, text) {
  const it = fold.getFilesByName(name);
  if (it.hasNext()) { it.next().setContent(text); }
  else { fold.createFile(name, text, MimeType.PLAIN_TEXT); }
}
function okId_(id) { return /^[\w.\-]{1,100}$/.test(String(id || '')); }
function emptyState_() { return { v: 1, updated: 0, fav: [], fb: [], del: {}, imgs: [] }; }

/* ---------------- GET ---------------- */
function doGet(e) {
  const p = (e && e.parameter) || {};
  if (p.token !== TOKEN) return out_({ ok: false, error: 'token salah' });
  try {
    const action = p.action || 'state';

    if (action === 'state') {
      const raw = readText_(folder_(), 'state.json');
      return out_({ ok: true, state: raw ? JSON.parse(raw) : emptyState_() });
    }

    if (action === 'img') {
      if (!okId_(p.id)) return out_({ ok: false, error: 'id salah' });
      const data = readText_(sub_('imgs'), p.id + '.txt');
      return data ? out_({ ok: true, data: data }) : out_({ ok: false, error: 'tiada gambar' });
    }

    if (action === 'news') {
      const cache = CacheService.getScriptCache();
      const hit = cache.get('ff');
      if (hit) return out_({ ok: true, events: JSON.parse(hit) });
      try {
        const r = UrlFetchApp.fetch(FF_FEED, { muteHttpExceptions: true });
        const txt = r.getContentText();
        if (r.getResponseCode() === 200 && txt.trim().charAt(0) === '[') {
          if (txt.length < 95000) cache.put('ff', txt, 3600);
          writeText_(folder_(), 'news.json', txt);
          return out_({ ok: true, events: JSON.parse(txt) });
        }
        throw new Error('HTTP ' + r.getResponseCode());
      } catch (err) {
        const old = readText_(folder_(), 'news.json');
        if (old) return out_({ ok: true, events: JSON.parse(old), stale: true });
        return out_({ ok: false, error: 'news gagal', why: String(err) });
      }
    }

    if (action === 'ping') return out_({ ok: true, pong: true, at: Date.now() });

    return out_({ ok: false, error: 'action tak dikenali' });
  } catch (err) {
    return out_({ ok: false, error: String(err) });
  }
}

/* ---------------- POST ---------------- */
function doPost(e) {
  let b = {};
  try { b = JSON.parse((e && e.postData && e.postData.contents) || '{}'); } catch (_) {}
  if (b.token !== TOKEN) return out_({ ok: false, error: 'token salah' });
  const lock = LockService.getScriptLock();
  try {
    lock.waitLock(25000);

    if (b.action === 'state') {
      const s = b.state || emptyState_();
      s.updated = s.updated || Date.now();
      writeText_(folder_(), 'state.json', JSON.stringify(s));
      return out_({ ok: true, saved: true, fav: (s.fav || []).length, fb: (s.fb || []).length });
    }

    if (b.action === 'putimg') {
      if (!okId_(b.id)) return out_({ ok: false, error: 'id salah' });
      if (!b.data || String(b.data).indexOf('data:') !== 0) return out_({ ok: false, error: 'data gambar salah' });
      writeText_(sub_('imgs'), b.id + '.txt', String(b.data));
      return out_({ ok: true, saved: b.id });
    }

    return out_({ ok: false, error: 'action tak dikenali' });
  } catch (err) {
    return out_({ ok: false, error: String(err) });
  } finally {
    try { lock.releaseLock(); } catch (_) {}
  }
}

/* Jalankan sekali dari editor (pilih "setup" → Run) untuk bagi kebenaran Drive & buat folder. */
function setup() {
  folder_(); sub_('imgs');
  Logger.log('Folder ' + FOLDER_NAME + ' siap. Sekarang Deploy → Web app.');
}
