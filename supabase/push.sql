-- Web push alerts for the Job Radar web app (applied to the project as migrations web_push_alerts,
-- web_push_sender_keys and web_push_schedule). Kept here for reference; run it once in a new project.
--
-- How it works:
--  * The web app (lib/alerts.dart, web/push.js) subscribes the browser and calls jr_push_save with the
--    subscription and its next week of planned alerts. Knowing the endpoint is what proves it is yours.
--  * pg_cron calls the Edge Function push-alerts (supabase/functions/push-alerts) every 15 minutes,
--    8:30 AM to 9:15 PM India time. It sends the alert that is due, and Kochi walk-ins it hasn't sent yet
--    (docs/data/walkins.json on the site, made by app/tool/walkins.dart in the Refresh jobs workflow).
--  * The function's call is checked against a token in jr_private.push_sender, which pg_cron passes.
--    The push key pair (VAPID) is made by the function on its first run and stays in that table.
--    The public half is _vapidKey in lib/alerts.dart: if you ever reset the keys, update it there.

create schema if not exists jr_private;
revoke all on schema jr_private from public, anon, authenticated;

create table if not exists jr_private.push_subs (
  endpoint   text        primary key,
  p256dh     text        not null,
  auth       text        not null,
  plan       jsonb       not null default '[]'::jsonb,
  told       text[]      not null default '{}',
  sent_until timestamptz not null default now(),
  fails      int         not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table jr_private.push_subs enable row level security;

create table if not exists jr_private.push_sender (token text not null, vapid_public text, vapid_private text);
insert into jr_private.push_sender (token)
select replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '')
where not exists (select 1 from jr_private.push_sender);
alter table jr_private.push_sender enable row level security;

-- Called by the web app.
create or replace function public.jr_push_save(sub jsonb, plan jsonb, told text[])
returns void language plpgsql security definer set search_path = '' as $$
declare
  ep text := sub->>'endpoint';
  k1 text := sub#>>'{keys,p256dh}';
  k2 text := sub#>>'{keys,auth}';
begin
  if ep is null or length(ep) > 1000
     or ep !~ '^https://(fcm\.googleapis\.com|updates\.push\.services\.mozilla\.com|web\.push\.apple\.com|[a-z0-9.-]+\.notify\.windows\.com|[a-z0-9.-]+\.push\.apple\.com)/' then
    raise exception 'unsupported push endpoint';
  end if;
  if k1 is null or k2 is null or length(k1) > 200 or length(k2) > 100 then raise exception 'bad keys'; end if;
  if jsonb_typeof(plan) <> 'array' or jsonb_array_length(plan) > 150 or octet_length(plan::text) > 60000 then raise exception 'plan too large'; end if;
  if coalesce(array_length(told, 1), 0) > 1000 then raise exception 'too many'; end if;
  if not exists (select 1 from jr_private.push_subs s where s.endpoint = ep)
     and (select count(*) from jr_private.push_subs) >= 5000 then raise exception 'full'; end if;
  insert into jr_private.push_subs as s (endpoint, p256dh, auth, plan, told)
  values (ep, k1, k2, plan, coalesce(told, '{}'))
  on conflict (endpoint) do update set
    p256dh = excluded.p256dh, auth = excluded.auth, plan = excluded.plan, fails = 0, updated_at = now(),
    told = (select coalesce(array_agg(distinct t), '{}') from unnest(s.told || excluded.told) t);
end $$;

create or replace function public.jr_push_remove(endpoint text)
returns void language sql security definer set search_path = '' as $$
  delete from jr_private.push_subs s where s.endpoint = jr_push_remove.endpoint;
$$;

-- Called by push-alerts with the token.
create or replace function public.jr_push_list(token text)
returns setof jsonb language plpgsql security definer set search_path = '' as $$
begin
  if not exists (select 1 from jr_private.push_sender p where p.token = jr_push_list.token) then raise exception 'denied'; end if;
  return query select jsonb_build_object('endpoint', s.endpoint, 'keys', jsonb_build_object('p256dh', s.p256dh, 'auth', s.auth),
    'plan', s.plan, 'told', to_jsonb(s.told), 'sent_until', s.sent_until) from jr_private.push_subs s;
end $$;

-- results: [{endpoint, gone?, failed?, sent_until?, told?: [...]}]
create or replace function public.jr_push_done(token text, results jsonb)
returns void language plpgsql security definer set search_path = '' as $$
declare r jsonb;
begin
  if not exists (select 1 from jr_private.push_sender p where p.token = jr_push_done.token) then raise exception 'denied'; end if;
  for r in select * from jsonb_array_elements(results) loop
    if (r->>'gone')::boolean then
      delete from jr_private.push_subs where endpoint = r->>'endpoint';
    elsif (r->>'failed')::boolean then
      update jr_private.push_subs set fails = fails + 1 where endpoint = r->>'endpoint';
      delete from jr_private.push_subs where endpoint = r->>'endpoint' and fails >= 20;
    else
      update jr_private.push_subs s set
        fails = 0,
        sent_until = coalesce((r->>'sent_until')::timestamptz, s.sent_until),
        told = case when r ? 'told' then (select coalesce(array_agg(distinct t), '{}') from unnest(s.told || array(select jsonb_array_elements_text(r->'told'))) t) else s.told end
      where s.endpoint = r->>'endpoint';
    end if;
  end loop;
end $$;

revoke all on function public.jr_push_save(jsonb, jsonb, text[]), public.jr_push_remove(text), public.jr_push_list(text), public.jr_push_done(text, jsonb) from public;
grant execute on function public.jr_push_save(jsonb, jsonb, text[]), public.jr_push_remove(text) to anon, authenticated;
revoke execute on function public.jr_push_list(text), public.jr_push_done(text, jsonb) from anon, authenticated;
grant execute on function public.jr_push_list(text), public.jr_push_done(text, jsonb) to service_role;

-- Only the function itself (service role) reads the token and keys.
create or replace function public.jr_push_config()
returns jsonb language sql security definer set search_path = '' as $$
  select jsonb_build_object('token', token, 'vapid_public', vapid_public, 'vapid_private', vapid_private) from jr_private.push_sender limit 1;
$$;

create or replace function public.jr_push_set_keys(pub text, priv text)
returns text language sql security definer set search_path = '' as $$
  update jr_private.push_sender set vapid_public = pub, vapid_private = priv where vapid_private is null;
  select vapid_public from jr_private.push_sender limit 1;
$$;

revoke all on function public.jr_push_config(), public.jr_push_set_keys(text, text) from public, anon, authenticated;
grant execute on function public.jr_push_config(), public.jr_push_set_keys(text, text) to service_role;

-- The schedule. Deploy supabase/functions/push-alerts first, and put your project's URL here.
create extension if not exists pg_net;
create extension if not exists pg_cron;

create or replace function jr_private.push_run(body jsonb default '{}'::jsonb)
returns bigint language sql security definer set search_path = '' as $$
  select net.http_post(
    url := 'https://cxtxxnjldjhtrfhmgypq.supabase.co/functions/v1/push-alerts',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-push-token', (select token from jr_private.push_sender limit 1)),
    body := body,
    timeout_milliseconds := 60000);
$$;
revoke all on function jr_private.push_run(jsonb) from public, anon, authenticated;

-- Every 15 minutes from 8:30 AM to 9:15 PM India time (03:00 to 15:45 UTC).
select cron.schedule('job-radar-push', '*/15 3-15 * * *', $$select jr_private.push_run()$$);
