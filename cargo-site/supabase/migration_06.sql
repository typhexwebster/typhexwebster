-- ─────────────────────────────────────────────────────────────
-- Migration 06 — Statistik für das Fenster „listen somewhere else"
--
-- Einmal ausführen: Supabase → SQL Editor → den INHALT dieser Datei
-- einfügen → Run. Gefahrlos wiederholbar. Läuft auch, wenn 05 noch
-- fehlt (dann fehlt nur die Galerie-Umsortierung aus 05).
-- ─────────────────────────────────────────────────────────────

-- Neue Ereignisart tut_open (section = 'music' | 'library', album_id, album_title)
alter table public.events drop constraint if exists events_type_check;
alter table public.events add constraint events_type_check
  check (type in ('view', 'play', 'download',
                  'media_open', 'media_tab', 'media_item', 'desc_open', 'tut_open'));

-- Auswertung: wie in 05, plus 'tut_opened' je Release
create or replace function public.analytics_extra(
  p_since timestamptz
) returns jsonb
language sql stable
as $$
  with ev as (
    select * from public.events
     where at >= p_since
       and type in ('media_open', 'media_tab', 'media_item', 'desc_open', 'tut_open')
  )
  select jsonb_build_object(
    'media_opens',   (select count(*) from ev where type = 'media_open'),
    'media_openers', (select count(distinct visitor) from ev where type = 'media_open'),

    'media_from', coalesce((select jsonb_agg(jsonb_build_object('k', k, 'n', n, 'u', u) order by n desc)
        from (select coalesce(section, '—') k, count(*) n, count(distinct visitor) u
                from ev where type = 'media_open' group by 1) t), '[]'::jsonb),

    'media_tabs', coalesce((select jsonb_agg(jsonb_build_object('k', k, 'n', n, 'u', u) order by n desc)
        from (select section k, count(*) n, count(distinct visitor) u
                from ev where type = 'media_tab' and section is not null group by 1) t), '[]'::jsonb),

    'media_items', coalesce((select jsonb_agg(jsonb_build_object('k', k, 'tab', tab, 'n', n, 'u', u) order by n desc)
        from (select coalesce(track_title, '—') k, section tab, count(*) n, count(distinct visitor) u
                from ev where type = 'media_item'
               group by 1, 2 order by 3 desc limit 30) t), '[]'::jsonb),

    'desc_opened', coalesce((select jsonb_agg(jsonb_build_object('k', k, 'n', n, 'u', u) order by n desc)
        from (select max(album_title) k, count(*) n, count(distinct visitor) u
                from ev where type = 'desc_open'
               group by album_id order by 2 desc limit 20) t), '[]'::jsonb),

    'tut_opened', coalesce((select jsonb_agg(jsonb_build_object('k', k, 'n', n, 'u', u) order by n desc)
        from (select max(album_title) k, count(*) n, count(distinct visitor) u
                from ev where type = 'tut_open'
               group by album_id order by 2 desc limit 20) t), '[]'::jsonb)
  );
$$;

revoke all on function public.analytics_extra(timestamptz) from public;
revoke all on function public.analytics_extra(timestamptz) from anon, authenticated;
grant execute on function public.analytics_extra(timestamptz) to service_role;

notify pgrst, 'reload schema';
