-- Run once in Supabase SQL Editor on a NEW project.
begin;
create table public.sb_units(id bigint generated always as identity primary key, code text unique not null, building text not null, floor text not null, owner text not null);
create table public.sb_profiles(id uuid primary key references auth.users(id), username text not null, name text not null, phone text default '', role text not null check(role in ('admin','resident')), unit bigint references public.sb_units(id), check(role='admin' or unit is not null));
create table public.sb_polls(id bigint generated always as identity primary key,title text not null,description text not null,options jsonb not null,deadline timestamptz not null,closed boolean not null default false);
create table public.sb_votes(poll bigint references public.sb_polls(id),unit bigint references public.sb_units(id),choice integer not null,created timestamptz default now(),primary key(poll,unit));
create table public.sb_notices(id bigint generated always as identity primary key,title text not null,body text not null,created timestamptz default now());
create table public.sb_feedback(id bigint generated always as identity primary key,"user" uuid references public.sb_profiles(id),body text not null,status text default 'Mới',reply text default '',created timestamptz default now());
create table public.sb_audit(id bigint generated always as identity primary key, actor uuid, action text, created timestamptz default now());
DO $$ declare t text; begin foreach t in array array['sb_units','sb_profiles','sb_polls','sb_votes','sb_notices','sb_feedback','sb_audit'] loop execute format('alter table public.%I enable row level security',t); execute format('revoke all on public.%I from anon, authenticated',t); end loop; end $$;
create function public.sb_api(action text, d jsonb default '{}'::jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare u public.sb_profiles%rowtype; p public.sb_polls%rowtype; a boolean; opts jsonb; ch integer; pid bigint; result jsonb; target uuid;
begin
 select * into u from public.sb_profiles where id=auth.uid();
 if not found then raise exception 'Tài khoản chưa được cấp quyền'; end if;
 a := u.role='admin';
 if action='state' then
 return jsonb_build_object('me',to_jsonb(u),'units',case when a then (select coalesce(jsonb_agg(x order by id),'[]') from public.sb_units x) else '[]'::jsonb end,
 'users',case when a then (select coalesce(jsonb_agg(x order by name),'[]') from public.sb_profiles x) else '[]'::jsonb end,
 'polls',(select coalesce(jsonb_agg(to_jsonb(x)||jsonb_build_object('ended',x.closed or x.deadline<=now(),'voted',exists(select 1 from public.sb_votes v where v.poll=x.id and v.unit=u.unit),'counts',case when a or x.closed or x.deadline<=now() then (select jsonb_agg((select count(*) from public.sb_votes v where v.poll=x.id and v.choice=i) order by i) from generate_series(0,jsonb_array_length(x.options)-1) i) else null end) order by x.id desc),'[]') from public.sb_polls x),
 'notices',(select coalesce(jsonb_agg(x order by id desc),'[]') from public.sb_notices x),
 'feedback',(select coalesce(jsonb_agg(to_jsonb(f)||jsonb_build_object('name',s.name) order by f.id desc),'[]') from public.sb_feedback f join public.sb_profiles s on s.id=f."user" where a or f."user"=u.id));
 elsif action='vote' and not a then
 pid:=(d->>'poll')::bigint; ch:=(d->>'choice')::integer;
 select * into p from public.sb_polls where id=pid for update;
 if not found or p.closed or p.deadline<=clock_timestamp() or u.unit is null or ch is null or ch<0 or ch>=jsonb_array_length(p.options) then raise exception 'Không đủ điều kiện bình chọn'; end if;
 insert into public.sb_votes(poll,unit,choice) values(pid,u.unit,ch) on conflict do nothing;
 if not found then raise exception 'Căn hộ đã bình chọn'; end if;
 elsif action='feedback' and not a then
 if nullif(btrim(d->>'body'),'') is null then raise exception 'Thiếu nội dung'; end if;
 insert into public.sb_feedback("user",body) values(u.id,d->>'body');
 elsif a then
 case action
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
-- After creating an admin user in Authentication > Users, replace the email below and execute separately:
-- insert into public.sb_profiles(id,username,name,role) select id,email,'Ban quản trị','admin' from auth.users where email='admin@example.com';
