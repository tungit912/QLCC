begin;
create table if not exists public.sb_meetings(id bigint generated always as identity primary key,title text not null,location text not null,starts timestamptz not null,ends timestamptz not null,closed boolean not null default false);
create table if not exists public.sb_attendance(meeting bigint references public.sb_meetings(id),unit bigint references public.sb_units(id),created timestamptz default now(),primary key(meeting,unit));
alter table public.sb_meetings enable row level security;
alter table public.sb_attendance enable row level security;
revoke all on public.sb_meetings, public.sb_attendance from anon, authenticated;
create or replace function public.sb_api(action text, d jsonb default '{}'::jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.sb_profiles%rowtype; p public.sb_polls%rowtype; a boolean; opts jsonb; ch integer; pid bigint; result jsonb; target uuid;
begin
 select * into u from public.sb_profiles where id=auth.uid();
 if not found then raise exception 'Tài khoản chưa được cấp quyền'; end if;
 a := u.role='admin';
 if action='state' then
 return jsonb_build_object('me',to_jsonb(u),'units',case when a then (select coalesce(jsonb_agg(x order by id),'[]') from public.sb_units x) else '[]'::jsonb end,
 'users',case when a then (select coalesce(jsonb_agg(x order by name),'[]') from public.sb_profiles x) else '[]'::jsonb end,
 'polls',(select coalesce(jsonb_agg(to_jsonb(x)||jsonb_build_object('ended',x.closed or x.deadline<=now(),'voted',exists(select 1 from public.sb_votes v where v.poll=x.id and v.unit=u.unit),'counts',case when a or x.closed or x.deadline<=now() then (select jsonb_agg((select count(*) from public.sb_votes v where v.poll=x.id and v.choice=i) order by i) from generate_series(0,jsonb_array_length(x.options)-1) i) else null end) order by x.id desc),'[]') from public.sb_polls x),
 'meetings',(select coalesce(jsonb_agg(to_jsonb(m)||jsonb_build_object('attended',exists(select 1 from public.sb_attendance t where t.meeting=m.id and t.unit=u.unit),'total',case when a then (select count(*) from public.sb_attendance t where t.meeting=m.id) else null end) order by m.id desc),'[]') from public.sb_meetings m), 'notices',(select coalesce(jsonb_agg(x order by id desc),'[]') from public.sb_notices x),
 'feedback',(select coalesce(jsonb_agg(to_jsonb(f)||jsonb_build_object('name',s.name) order by f.id desc),'[]') from public.sb_feedback f join public.sb_profiles s on s.id=f."user" where a or f."user"=u.id));
 elsif action='vote' and not a then
 pid:=(d->>'poll')::bigint; ch:=(d->>'choice')::integer;
 select * into p from public.sb_polls where id=pid for update;
 if not found or p.closed or p.deadline<=clock_timestamp() or u.unit is null or ch is null or ch<0 or ch>=jsonb_array_length(p.options) then raise exception 'Không đủ điều kiện bình chọn'; end if;
 insert into public.sb_votes(poll,unit,choice) values(pid,u.unit,ch) on conflict do nothing;
 if not found then raise exception 'Căn hộ đã bình chọn'; end if;
 elsif action='attend' and not a then
 select id into pid from public.sb_meetings where id=(d->>'id')::bigint and not closed and starts<=now() and ends>now() for update;
 if not found or u.unit is null then raise exception 'Hội nghị chưa mở hoặc đã kết thúc'; end if;
 insert into public.sb_attendance(meeting,unit) values(pid,u.unit) on conflict do nothing;
 elsif action='feedback' and not a then
 if nullif(btrim(d->>'body'),'') is null then raise exception 'Thiếu nội dung'; end if;
 insert into public.sb_feedback("user",body) values(u.id,d->>'body');
 elsif a then
 case action
 when 'meeting' then
 if (d->>'ends')::timestamptz <= (d->>'starts')::timestamptz then raise exception 'Thời gian không hợp lệ'; end if;
 insert into public.sb_meetings(title,location,starts,ends) values(nullif(btrim(d->>'title'),''),nullif(btrim(d->>'location'),''),(d->>'starts')::timestamptz,(d->>'ends')::timestamptz);
 when 'meeting_close' then update public.sb_meetings set closed=true where id=(d->>'id')::bigint;
 when 'unit' then insert into public.sb_units(code,building,floor,owner) values(nullif(btrim(d->>'code'),''),nullif(btrim(d->>'building'),''),nullif(btrim(d->>'floor'),''),nullif(btrim(d->>'owner'),''));
 when 'user' then
 select id into target from auth.users where lower(email)=lower(btrim(d->>'username'));
 if target is null then raise exception 'Tạo người dùng trong Supabase Authentication trước'; end if;
 insert into public.sb_profiles(id,username,name,phone,role,unit) values(target,btrim(d->>'username'),nullif(btrim(d->>'name'),''),coalesce(d->>'phone',''),'resident',(d->>'unit')::bigint);
 when 'poll' then
 select coalesce(jsonb_agg(btrim(v) order by n),'[]') into opts from regexp_split_to_table(d->>'options',E'\\r?\\n') with ordinality as t(v,n) where btrim(v)<>'';
 if jsonb_array_length(opts)<2 or jsonb_array_length(opts)>20 or (select count(distinct v) from jsonb_array_elements_text(opts) v)<>jsonb_array_length(opts) or (d->>'deadline')::timestamptz<=now() then raise exception 'Kiểm tra phương án và thời hạn'; end if;
 insert into public.sb_polls(title,description,options,deadline) values(nullif(btrim(d->>'title'),''),coalesce(d->>'description',''),opts,(d->>'deadline')::timestamptz);
 when 'close' then update public.sb_polls set closed=true where id=(d->>'id')::bigint;
 when 'notice' then insert into public.sb_notices(title,body) values(nullif(btrim(d->>'title'),''),nullif(btrim(d->>'body'),''));
 when 'reply' then if coalesce(d->>'status','') not in ('Mới','Đang xử lý','Đã xử lý') then raise exception 'Trạng thái không hợp lệ'; end if; update public.sb_feedback set status=d->>'status',reply=coalesce(d->>'reply','') where id=(d->>'id')::bigint;
 else raise exception 'Không có chức năng'; end case;
 else raise exception 'Không có quyền'; end if;
 insert into public.sb_audit(actor,action) values(u.id,action);
 return jsonb_build_object('ok',true);
end $$;
revoke all on function public.sb_api(text,jsonb) from public, anon;
grant execute on function public.sb_api(text,jsonb) to authenticated;

commit;
