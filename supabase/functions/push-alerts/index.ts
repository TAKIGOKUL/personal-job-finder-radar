// Sends Job Radar's web push alerts. pg_cron calls it every 15 minutes from 8:30 AM to 9:15 PM IST (see supabase/push.sql).
// Each browser saved its next week of alerts with jr_push_save; this sends the one that is due, and any Kochi walk-in
// drive it hasn't been told about yet (docs/data/walkins.json, made from jobs.json by app/tool/walkins.dart).
import webpush from "npm:web-push@3.6.7";
import { createClient } from "npm:@supabase/supabase-js@2";

const SITE = "https://takigokul.github.io/personal-job-finder-radar/";
const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });

type Alert = { at: string; title: string; body: string; key: string };
type Sub = { endpoint: string; keys: { p256dh: string; auth: string }; plan: Alert[]; told: string[]; sent_until: string };
type Note = { title: string; body: string; key: string; ttl: number; urgency: "normal" | "high" };

const b64 = (u: Uint8Array) => btoa(String.fromCharCode(...u));

async function send(sub: Sub, n: Note): Promise<number> {
  const d = webpush.generateRequestDetails({ endpoint: sub.endpoint, keys: sub.keys }, JSON.stringify({ title: n.title, body: n.body, key: n.key, tag: n.key }), { TTL: n.ttl, urgency: n.urgency });
  const res = await fetch(d.endpoint, { method: "POST", headers: d.headers as Record<string, string>, body: d.body });
  await res.body?.cancel();
  return res.status;
}

Deno.serve(async (req) => {
  const { data: cfg, error } = await sb.rpc("jr_push_config");
  if (error || !cfg?.token) return new Response("not set up", { status: 500 });
  if (req.headers.get("x-push-token") !== cfg.token) return new Response("denied", { status: 403 });
  const input = await req.json().catch(() => ({}));

  let pub = cfg.vapid_public as string | null, priv = cfg.vapid_private as string | null;
  if (!priv) {
    const k = webpush.generateVAPIDKeys();
    const { data, error: e } = await sb.rpc("jr_push_set_keys", { pub: k.publicKey, priv: k.privateKey });
    if (e) return new Response("keys", { status: 500 });
    const again = await sb.rpc("jr_push_config");
    pub = again.data.vapid_public; priv = again.data.vapid_private;
    if (data !== pub) return new Response("keys", { status: 500 });
  }
  webpush.setVapidDetails(SITE, pub!, priv!);
  if (input.setup) return Response.json({ vapid_public: pub });
  if (input.dry) {
    const d = webpush.generateRequestDetails(input.dry, JSON.stringify(input.payload ?? { title: "Test" }), { TTL: 60 });
    return Response.json({ endpoint: d.endpoint, headers: d.headers, body: b64(new Uint8Array(d.body)) });
  }

  const { data: rows, error: le } = await sb.rpc("jr_push_list", { token: cfg.token });
  if (le) return new Response("list", { status: 500 });
  const subs = (rows ?? []) as Sub[];

  const now = Date.now();
  let walkins: Alert[] = [];
  try {
    const r = await fetch(`${SITE}data/walkins.json?t=${Math.floor(now / 60000)}`);
    if (r.ok) walkins = await r.json();
  } catch (_) { /* no walk-ins this time */ }

  const results: Record<string, unknown>[] = [];
  let sent = 0;
  const one = async (s: Sub) => {
    const since = Date.parse(s.sent_until);
    // The newest alert that came due since the last run; older ones that were missed are skipped, not piled up.
    const due = (s.plan ?? []).filter((a) => { const t = Date.parse(a.at); return t > since && t <= now && t > now - 90 * 60000; })
      .sort((a, b) => Date.parse(a.at) - Date.parse(b.at));
    const fresh = walkins.filter((w) => !(s.told ?? []).includes(w.key));
    const notes: Note[] = [
      ...fresh.slice(0, 5).map((w) => ({ title: w.title, body: w.body, key: w.key, ttl: 12 * 3600, urgency: "high" as const })),
      ...(due.length ? [{ ...due[due.length - 1], ttl: 3 * 3600, urgency: "normal" as const }] : []),
    ];
    const out: Record<string, unknown> = { endpoint: s.endpoint, sent_until: new Date(now).toISOString() };
    if (fresh.length) out.told = fresh.map((w) => w.key);
    for (const n of notes) {
      let status = 0;
      try { status = await send(s, n); } catch (_) { status = 0; }
      if (status === 404 || status === 410) { results.push({ endpoint: s.endpoint, gone: true }); return; }
      if (status < 200 || status >= 300) { results.push({ endpoint: s.endpoint, failed: true }); return; }
      sent++;
    }
    results.push(out);
  };
  for (let i = 0; i < subs.length; i += 10) await Promise.all(subs.slice(i, i + 10).map(one));
  if (results.length) await sb.rpc("jr_push_done", { token: cfg.token, results });
  return Response.json({ subscribers: subs.length, walkins: walkins.length, sent });
});
