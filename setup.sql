-- GH GUNG HUI AIR CON PTE LTD — WSH Portal additions
-- Run once in Supabase SQL Editor. Does not delete existing data.
create extension if not exists pgcrypto;

alter table public.employees
  add column if not exists pin_hash text;

create table if not exists public.attendance (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id),
  employee_id uuid not null references public.employees(id),
  employee_name text not null,
  employee_code text not null,
  worksite_id uuid not null references public.worksites(id),
  worksite_name text not null,
  clock_in timestamptz not null default now(),
  clock_out timestamptz,
  clock_in_lat double precision,
  clock_in_lng double precision,
  clock_out_lat double precision,
  clock_out_lng double precision,
  paid_minutes integer
);

alter table public.attendance enable row level security;
grant select on public.attendance to authenticated;

drop policy if exists "Admin can view attendance" on public.attendance;
create policy "Admin can view attendance" on public.attendance
for select to authenticated
using (auth.jwt()->>'email' = 'mahinzaman086@gmail.com'
and company_id = 'c021c723-d999-4629-abdb-97a2f1d20c84');

-- Admin-only worker creation. PIN is stored as a bcrypt hash, not plain text.
create or replace function public.admin_add_worker(
 p_company_id uuid, p_full_name text, p_phone text,
 p_employee_code text, p_pin text, p_worksite_id uuid
) returns uuid
language plpgsql security definer set search_path=public,extensions
as $$
declare new_id uuid; site_name text;
begin
 if coalesce(auth.jwt()->>'email','') <> 'mahinzaman086@gmail.com' then
   raise exception 'Admin access required';
 end if;
 if p_company_id <> 'c021c723-d999-4629-abdb-97a2f1d20c84' then raise exception 'Invalid company'; end if;
 if p_pin !~ '^[0-9]{4,6}$' then raise exception 'PIN must be 4 to 6 digits'; end if;
 select worksite_name into site_name from worksites where id=p_worksite_id and company_id=p_company_id and active=true;
 if site_name is null then raise exception 'Choose an active worksite'; end if;
 insert into employees(company_id,full_name,phone,employee_code,worksite_id,active,pin_hash)
 values(p_company_id,p_full_name,p_phone,p_employee_code,p_worksite_id,true,crypt(p_pin,gen_salt('bf')))
 returning id into new_id;
 return new_id;
end $$;
revoke all on function public.admin_add_worker(uuid,text,text,text,text,uuid) from public, anon;
grant execute on function public.admin_add_worker(uuid,text,text,text,text,uuid) to authenticated;

create or replace function public.worker_login(p_phone text,p_pin text)
returns table(employee_id uuid,full_name text,employee_code text,worksite_id uuid,worksite_name text)
language sql security definer set search_path=public,extensions
as $$
 select e.id,e.full_name,e.employee_code,e.worksite_id,w.worksite_name
 from employees e join worksites w on w.id=e.worksite_id
 where e.company_id='c021c723-d999-4629-abdb-97a2f1d20c84'
 and e.phone=p_phone and e.active=true and e.pin_hash=crypt(p_pin,e.pin_hash);
$$;
revoke all on function public.worker_login(text,text) from public;
grant execute on function public.worker_login(text,text) to anon,authenticated;

create or replace function public.worker_clock(
 p_employee_id uuid,p_pin text,p_action text,p_worksite_id text,
 p_lat double precision,p_lng double precision
) returns text
language plpgsql security definer set search_path=public,extensions
as $$
declare e employees%rowtype; w worksites%rowtype; open_id uuid; mins integer;
begin
 select * into e from employees
 where id=p_employee_id and active=true
 and company_id='c021c723-d999-4629-abdb-97a2f1d20c84'
 and pin_hash=crypt(p_pin,pin_hash);
 if e.id is null then raise exception 'Worker login expired. Login again.'; end if;
 select * into w from worksites where id::text=p_worksite_id and company_id=e.company_id and active=true;
 if w.id is null then raise exception 'Invalid or inactive worksite QR/ID'; end if;
 if p_action='IN' then
   if exists(select 1 from attendance where employee_id=e.id and clock_out is null) then raise exception 'You are already clocked in'; end if;
   insert into attendance(company_id,employee_id,employee_name,employee_code,worksite_id,worksite_name,clock_in,clock_in_lat,clock_in_lng)
   values(e.company_id,e.id,e.full_name,e.employee_code,w.id,w.worksite_name,now(),p_lat,p_lng);
   return 'Clock In successful';
 elsif p_action='OUT' then
   select id into open_id from attendance where employee_id=e.id and clock_out is null order by clock_in desc limit 1;
   if open_id is null then raise exception 'No open Clock In found'; end if;
   update attendance set clock_out=now(),clock_out_lat=p_lat,clock_out_lng=p_lng,
     paid_minutes=greatest(0, floor(extract(epoch from (now()-clock_in))/60)::integer-60)
   where id=open_id;
   return 'Clock Out successful. 60-minute lunch deduction applied.';
 else raise exception 'Invalid action'; end if;
end $$;
revoke all on function public.worker_clock(uuid,text,text,text,double precision,double precision) from public;
grant execute on function public.worker_clock(uuid,text,text,text,double precision,double precision) to anon,authenticated;
