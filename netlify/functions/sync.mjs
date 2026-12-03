// Trading Journal — MT5 sync endpoint
// POST /api/sync  ← EA MT5 hantar closed trades + info akaun
// GET  /api/sync  ← app ambil semua trade
// Auth: header "X-Sync-Key". Kalau env SYNC_KEY diset, key mesti sama.
import { getStore } from "@netlify/blobs";

const H = {
  "content-type": "application/json; charset=utf-8",
  "access-control-allow-origin": "*",
  "access-control-allow-headers": "content-type,x-sync-key",
  "access-control-allow-methods": "GET,POST,OPTIONS",
  "cache-control": "no-store",
};
const json = (o, status = 200) => new Response(JSON.stringify(o), { status, headers: H });

async function hash(s) {
  const b = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s));
  return [...new Uint8Array(b)].map((x) => x.toString(16).padStart(2, "0")).join("").slice(0, 40);
}

export default async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: H });

  const url = new URL(req.url);
  const key = (req.headers.get("x-sync-key") || url.searchParams.get("key") || "").trim();
  const required = (process.env.SYNC_KEY || "").trim();
  if (required ? key !== required : key.length < 12) return json({ error: "Sync key salah" }, 401);

  const store = getStore("trading-channel-sync");
  const id = "acc-" + (await hash(key));
  const data = (await store.get(id, { type: "json" })) || { account: null, trades: {}, updatedAt: 0 };
  data.beza = data.beza || {};

  if (req.method === "GET") {
    const bezaMap = Object.fromEntries(Object.entries(data.beza).sort((a, b) => b[0].localeCompare(a[0])).slice(0, 60));
    return json({ account: data.account, updatedAt: data.updatedAt, trades: Object.values(data.trades), bezaMap });
  }

  if (req.method === "POST") {
    let body;
    try { body = await req.json(); } catch { return json({ error: "JSON rosak" }, 400); }
    let n = 0;
    for (const t of body.trades || []) {
      if (!t || t.pos == null || !t.ct) continue;
      const login = t.login || body.account?.login || "";
      data.trades[`${login}-${t.pos}`] = {
        login, pos: String(t.pos), symbol: String(t.symbol || ""), side: t.side === "buy" ? "buy" : "sell",
        lots: +t.lots || 0, ot: +t.ot || +t.ct, ct: +t.ct, op: +t.op || 0, cp: +t.cp || 0,
        profit: +t.profit || 0, comm: +t.comm || 0, swap: +t.swap || 0,
      };
      n++;
    }
    if (body.account) data.account = { ...body.account, at: Date.now() };
    const b = body.beza;
    if (b && b.date && +b.h915 && +b.h1015) data.beza[String(b.date).slice(0, 10)] = { h915: +b.h915, h1015: +b.h1015, at: Date.now() };
    data.updatedAt = Date.now();
    await store.setJSON(id, data);
    return json({ ok: true, received: n, total: Object.keys(data.trades).length });
  }

  return json({ error: "Method tak disokong" }, 405);
};

export const config = { path: "/api/sync" };
