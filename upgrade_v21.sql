begin;
create table if not exists public.sb_registrations (
 id uuid primary key references auth.users(id) on delete cascade,
 name text not null, phone text not null, unit_code text not null,
 status text not null default 'pending' check(status in ('pending','approved','rejected')),
 reason text not null default '', created timestamptz not null default now(),
 reviewed timestamptz, reviewer uuid
);
alter table public.sb_registrations enable row level security;
revoke all on public.sb_registrations from public, anon, authenticated;
create or replace function public.sb_registration(action text, d jsonb default '{}'::jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare uid uuid:=auth.uid(); admin boolean; r public.sb_registrations%rowtype; target uuid; unit_id bigint; mail text; nm text; ph text; uc text;
begin
 if uid is null then raise exception 'Cần đăng nhập'; end if;
 select email into mail from auth.users where id=uid and email_confirmed_at is not null;
 if mail is null then raise exception 'Cần xác nhận email'; end if;
 select exists(select 1 from public.sb_profiles where id=uid and role='admin') into admin;
 if action='status' then
  return coalesce((select to_jsonb(x) from public.sb_registrations x where id=uid),'null'::jsonb);
 elsif action='submit' then
  if exists(select 1 from public.sb_profiles where id=uid) then raise exception 'Tài khoản đã được cấp quyền'; end if;
  nm:=btrim(coalesce(d->>'name','')); ph:=btrim(coalesce(d->>'phone','')); uc:=btrim(coalesce(d->>'unit_code',''));
  if length(nm) not between 2 and 120 or ph !~ '^[+0-9 ()-]{8,20}$' or length(uc) not between 1 and 80 then raise exception 'Kiểm tra họ tên, số điện thoại và mã căn hộ'; end if;
  insert into public.sb_registrations(id,name,phone,unit_code) values(uid,nm,ph,uc)
  on conflict(id) do update set name=excluded.name,phone=excluded.phone,unit_code=excluded.unit_code,status='pending',reason='',created=now(),reviewed=null,reviewer=null where sb_registrations.status='rejected';
  return (select to_jsonb(x) from public.sb_registrations x where id=uid);
 elsif admin and action='list' then
  return (select coalesce(jsonb_agg(to_jsonb(x)||jsonb_build_object('email',u.email) order by x.created desc),'[]'::jsonb) from public.sb_registrations x join auth.users u on u.id=x.id);
 elsif admin and action in ('approve','reject') then
  target:=(d->>'id')::uuid;
  select * into r from public.sb_registrations where id=target for update;
  if not found or r.status<>'pending' then raise exception 'Hồ sơ không còn chờ duyệt'; end if;
  if exists(select 1 from public.sb_profiles where id=target) then raise exception 'Tài khoản đã được cấp quyền thủ công'; end if;
  if action='approve' then
   unit_id:=(d->>'unit')::bigint;
   if not exists(select 1 from public.sb_units where id=unit_id) then raise exception 'Căn hộ không tồn tại'; end if;
   select email into mail from auth.users where id=target and email_confirmed_at is not null;
   if mail is null then raise exception 'Email chưa được xác nhận'; end if;
   insert into public.sb_profiles(id,username,name,phone,role,unit) values(target,mail,r.name,r.phone,'resident',unit_id);
   update public.sb_registrations set status='approved',reviewed=now(),reviewer=uid where id=target;
  else
   nm:=btrim(coalesce(d->>'reason','')); if length(nm) not between 1 and 500 then raise exception 'Nhập lý do từ chối'; end if;
   update public.sb_registrations set status='rejected',reason=nm,reviewed=now(),reviewer=uid where id=target;
  end if;
  insert into public.sb_audit(actor,action) values(uid,'registration_'||action||':'||target::text);
  return jsonb_build_object('ok',true);
 end if;
 raise exception 'Không có quyền';
end $$;
revoke all on function public.sb_registration(text,jsonb) from public,anon;
grant execute on function public.sb_registration(text,jsonb) to authenticated;
commit;
