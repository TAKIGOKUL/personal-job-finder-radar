/* Optional cloud sync: Google sign-in through Supabase, and one table (radar_items) of the signed-in
   account's marks and referrals. Does nothing until docs/sync-config.js has a project URL and key. */
(function () {
  "use strict";
  const cfg = window.SYNC_CONFIG || {};
  const LIB = "https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.45.4/dist/umd/supabase.min.js";
  const TABLE = "radar_items", PAGE = 1000, BACK = "jr.signin-tab";
  const configured = !!(cfg.url && cfg.anonKey);
  const listeners = new Set();
  let client = null, user = null;
  const emit = () => listeners.forEach((f) => { try { f(user); } catch (e) { console.error(e); } });

  function loadLib() {
    if (window.supabase && window.supabase.createClient) return Promise.resolve();
    return new Promise((ok, fail) => {
      const s = document.createElement("script");
      s.src = LIB;
      s.onload = ok;
      s.onerror = () => fail(new Error("The sign-in library didn't load. Check your connection."));
      document.head.append(s);
    });
  }

  const ready = !configured ? Promise.resolve(false) : loadLib().then(async () => {
    client = window.supabase.createClient(cfg.url, cfg.anonKey, {
      auth: { flowType: "pkce", detectSessionInUrl: true, persistSession: true, autoRefreshToken: true },
    });
    const { data } = await client.auth.getSession(); // also finishes a Google sign-in that just returned here
    user = data && data.session ? data.session.user : null;
    client.auth.onAuthStateChange((_event, session) => {
      const next = session ? session.user : null;
      if ((next && next.id) !== (user && user.id)) { user = next; emit(); }
    });
    if (/[?&](code|error)=/.test(location.search)) {
      let tab = "";
      try { tab = sessionStorage.getItem(BACK) || ""; sessionStorage.removeItem(BACK); } catch (e) { /* ignore */ }
      history.replaceState(null, "", location.pathname + (location.hash || tab));
    }
    return true;
  }).catch((e) => { console.warn("Sync unavailable:", e); return false; });

  async function signIn() {
    if (!(await ready)) throw new Error("Sync isn't available right now.");
    try { sessionStorage.setItem(BACK, location.hash); } catch (e) { /* ignore */ }
    const { error } = await client.auth.signInWithOAuth({ provider: "google", options: { redirectTo: location.origin + location.pathname } });
    if (error) throw error;
  }
  async function signOut() {
    if (client) await client.auth.signOut();
    user = null;
    emit();
  }
  /* Every row of the signed-in account: [{ kind, id, data }]. */
  async function pull() {
    const rows = [];
    for (let from = 0; ; from += PAGE) {
      const { data, error } = await client.from(TABLE).select("kind,id,data").range(from, from + PAGE - 1);
      if (error) throw error;
      rows.push(...data);
      if (data.length < PAGE) return rows;
    }
  }
  async function push(rows) {
    const now = new Date().toISOString();
    for (let i = 0; i < rows.length; i += 500) {
      const { error } = await client.from(TABLE).upsert(
        rows.slice(i, i + 500).map((r) => ({ user_id: user.id, kind: r.kind, id: r.id, data: r.data, updated_at: now })),
        { onConflict: "user_id,kind,id" });
      if (error) throw error;
    }
  }

  window.CloudSync = {
    configured, ready, signIn, signOut, pull, push,
    user: () => user,
    onChange: (f) => listeners.add(f),
  };
})();
