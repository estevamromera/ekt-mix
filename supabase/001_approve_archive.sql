alter table mixreview.tracks add column if not exists approved_at timestamptz, add column if not exists approved_by text;

create or replace function public.mixreview_tracks(p_code text)
 returns jsonb language plpgsql security definer set search_path to ''
as $function$
begin
  perform mixreview._ok(p_code);
  return coalesce((select jsonb_agg(jsonb_build_object('id',t.id,'title',t.title,'version',t.version,'audio_path',t.audio_path,'source_file',t.source_file,'duration_s',t.duration_s,'created_at',t.created_at,
    'approved_at',t.approved_at,'approved_by',t.approved_by,
    'note_count',(select count(*) from mixreview.notes n where n.track_id=t.id),
    'open_count',(select count(*) from mixreview.notes n where n.track_id=t.id and not n.resolved)) order by t.sort, t.title, t.version)
    from mixreview.tracks t where not t.archived), '[]'::jsonb);
end $function$;

create or replace function public.mixreview_track(p_code text, p_id uuid)
 returns jsonb language plpgsql security definer set search_path to ''
as $function$
begin
  perform mixreview._ok(p_code);
  return (select jsonb_build_object('id',t.id,'title',t.title,'version',t.version,'audio_path',t.audio_path,'duration_s',t.duration_s,'peaks',t.peaks,
    'created_at',t.created_at,'approved_at',t.approved_at,'approved_by',t.approved_by,
    'notes', coalesce((select jsonb_agg(mixreview._note_json(n) order by n.time_s) from mixreview.notes n where n.track_id=t.id),'[]'::jsonb))
    from mixreview.tracks t where t.id=p_id and not t.archived);
end $function$;

create or replace function public.mixreview_approve(p_code text, p_id uuid, p_author text, p_approved boolean)
 returns void language plpgsql security definer set search_path to ''
as $function$
declare k text;
begin
  perform mixreview._ok(p_code);
  select lower(trim(title)) into k from mixreview.tracks where id=p_id;
  if k is null then return; end if;
  if p_approved then
    update mixreview.tracks set approved_at=null, approved_by=null where lower(trim(title))=k and id<>p_id and approved_at is not null;
    update mixreview.tracks set approved_at=now(), approved_by=left(trim(p_author),60) where id=p_id;
  else
    update mixreview.tracks set approved_at=null, approved_by=null where id=p_id;
  end if;
end $function$;

create or replace function public.mixreview_archive_song(p_code text, p_id uuid)
 returns void language plpgsql security definer set search_path to ''
as $function$
declare k text;
begin
  perform mixreview._ok(p_code);
  select lower(trim(title)) into k from mixreview.tracks where id=p_id;
  if k is null then return; end if;
  update mixreview.tracks set archived=true where lower(trim(title))=k;
end $function$;

grant execute on function public.mixreview_approve(text,uuid,text,boolean), public.mixreview_archive_song(text,uuid) to anon, authenticated;
