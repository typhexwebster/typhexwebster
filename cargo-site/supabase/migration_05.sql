-- ─────────────────────────────────────────────────────────────
-- Migration 05 — Galerie neu oben + Statistik für Media-Panel und
-- Description
--
-- Einmal ausführen: Supabase → SQL Editor → einfügen → Run.
-- Gefahrlos wiederholbar, es gehen keine Daten verloren.
-- ─────────────────────────────────────────────────────────────


-- ── 1. Galerie: Neuestes zuerst ──────────────────────────────
-- Bisher stand das älteste Stück oben. Hier wird jeder Bereich (Fotos,
-- Videos) einmal nach Upload-Zeit neu durchnummeriert, neuestes = 0.
-- Danach legt der Admin neue Uploads selbst oben an.
-- Achtung: Wiederholt man das Skript später, gilt wieder die Upload-Zeit —
-- eine im Admin von Hand geänderte Reihenfolge ginge dabei verloren.
update public.gallery_items g
   set sort_order = x.rn
  from (select id,
               (row_number() over (partition by kind order by created_at desc, id)) - 1 as rn
          from public.gallery_items) x
 where g.id = x.id;


-- ── 2. Neue Ereignisarten ────────────────────────────────────
--   media_open  Media-Panel geöffnet        section = Bereich, in dem man war
--   media_tab   Reiter gezeigt               section = 'images' | 'videos'
--   media_item  Stück in der Lightbox        section = Reiter, track_title = Name
--   desc_open   Description geöffnet         album_id, album_title
alter table public.events drop constraint if exists events_type_check;
alter table public.events add constraint events_type_check
  check (type in ('view', 'play', 'download',
                  'media_open', 'media_tab', 'media_item', 'desc_open'));


-- ── 3. Auswertung dazu ───────────────────────────────────────
-- Eigene Funktion neben analytics_summary, damit jene unverändert bleibt.
create or replace function public.analytics_extra(
  p_since timestamptz
) returns jsonb
language sql stable
as $$
  with ev as (
    select * from public.events
     where at >= p_since
       and type in ('media_open', 'media_tab', 'media_item', 'desc_open')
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
               group by album_id order by 2 desc limit 20) t), '[]'::jsonb)
  );
$$;

revoke all on function public.analytics_extra(timestamptz) from public;
revoke all on function public.analytics_extra(timestamptz) from anon, authenticated;
grant execute on function public.analytics_extra(timestamptz) to service_role;

notify pgrst, 'reload schema';
