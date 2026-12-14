-- Run only in Supabase SQL Editor after creating and confirming the admin in Authentication > Users.
-- Replace the email below with the exact email in config.js.
do $$
declare target uuid; mail text := 'admin@smartbuilding.vn';
begin
 select id into target from auth.users where lower(email)=lower(mail) and email_confirmed_at is not null;
 if target is null then raise exception 'Create and confirm the admin user in Authentication first'; end if;
 if exists(select 1 from public.sb_profiles where id=target and role<>'admin') then raise exception 'Existing resident account; use a separate admin account'; end if;
 insert into public.sb_profiles(id,username,name,role) values(target,mail,'Ban quản trị','admin') on conflict(id) do nothing;
end $$;
