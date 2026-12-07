/* Supabase project for cloud sync (see README, "Sync across devices").
   Both values are public by design: the table's row-level security keeps each account's rows private.
   Leave them empty to turn sync off; the site then keeps marks and referrals in this browser only. */
window.SYNC_CONFIG = {
  url: "",
  anonKey: "",
};
