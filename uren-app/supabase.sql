-- Urenregistratie: plak dit hele bestand in Supabase > SQL Editor en klik op Run.
-- Opnieuw uitvoeren mag: bestaande gegevens blijven staan.

create schema if not exists extensions;
create extension if not exists pgcrypto with schema extensions;

create table if not exists public.employees (
  id           uuid primary key default gen_random_uuid(),
  name         text not null,
  code_hash    text not null,
  is_admin     boolean not null default false,
  active       boolean not null default true,
  failed       int not null default 0,
  locked_until timestamptz,
  created_at   timestamptz not null default now()
);
create unique index if not exists employees_name_key on public.employees (lower(name));

create table if not exists public.hours (
  id            uuid primary key default gen_random_uuid(),
  employee_id   uuid not null references public.employees(id),
  work_date     date not null,
  start_time    time not null,
  end_time      time not null,
  break_minutes int not null default 0,
  minutes       int not null,
  note          text not null default '',
  updated_at    timestamptz not null default now(),
  unique (employee_id, work_date)
);

create table if not exists public.sessions (
  token_hash  text primary key,
  employee_id uuid not null references public.employees(id) on delete cascade,
  expires_at  timestamptz not null
);

-- Niemand kan rechtstreeks aan de tabellen: alles loopt via de functies hieronder.
alter table public.employees enable row level security;
alter table public.hours     enable row level security;
alter table public.sessions  enable row level security;
revoke all on public.employees, public.hours, public.sessions from anon, authenticated;

-- Interne hulpfuncties (niet bereikbaar van buitenaf).
create schema if not exists priv;
revoke all on schema priv from public;

create or replace function priv.today() returns date
language sql stable as $$ select (now() at time zone 'Europe/Brussels')::date $$;

create or replace function priv.who(p_token text) returns public.employees
language plpgsql set search_path = public, extensions as $$
declare e public.employees;
begin
  select emp.* into e
    from sessions s join employees emp on emp.id = s.employee_id
   where s.token_hash = encode(digest(p_token, 'sha256'), 'hex')
     and s.expires_at > now() and emp.active;
  if e.id is null then raise exception 'SESSIE_VERLOPEN'; end if;
  return e;
end $$;

create or replace function priv.boss(p_token text) returns public.employees
language plpgsql set search_path = public as $$
declare e public.employees := priv.who(p_token);
begin
  if not e.is_admin then raise exception 'Geen toegang'; end if;
  return e;
end $$;

create or replace function priv.check_code(p_code text, p_admin boolean) returns void
language plpgsql as $$
begin
  if p_admin and p_code !~ '^[0-9]{8,12}$' then
    raise exception 'De code van een beheerder moet 8 tot 12 cijfers zijn';
  elsif not p_admin and p_code !~ '^[0-9]{6,12}$' then
    raise exception 'De code moet 6 tot 12 cijfers zijn';
  end if;
end $$;

-- Inloggen. Geeft bij een fout een antwoord terug (geen exception),
-- anders zou de teller van foute pogingen teruggedraaid worden.
create or replace function public.login(p_name text, p_code text) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare
  e public.employees;
  t text;
  fout json := json_build_object('error',
    'Naam of code klopt niet. Na 5 foute pogingen moet je 15 minuten wachten.');
begin
  select * into e from employees
   where lower(name) = lower(trim(p_name)) and active for update;
  if e.id is null or e.locked_until > now() then return fout; end if;

  if e.code_hash <> crypt(p_code, e.code_hash) then
    update employees set
      failed       = case when failed >= 4 then 0 else failed + 1 end,
      locked_until = case when failed >= 4 then now() + interval '15 minutes' end
     where id = e.id;
    return fout;
  end if;

  update employees set failed = 0, locked_until = null where id = e.id;
  delete from sessions where expires_at < now();
  t := encode(gen_random_bytes(32), 'hex');
  insert into sessions values (encode(digest(t, 'sha256'), 'hex'), e.id, now() + interval '2 hours');
  return json_build_object('token', t, 'name', e.name, 'is_admin', e.is_admin);
end $$;

create or replace function public.logout(p_token text) returns void
language sql security definer set search_path = public, extensions as $$
  delete from sessions where token_hash = encode(digest(p_token, 'sha256'), 'hex');
$$;

-- Uren opslaan (1 registratie per persoon per dag; opnieuw versturen = corrigeren).
-- Personeel: eigen uren, tot 7 dagen terug. Beheerder: iedereen, elke datum.
create or replace function public.save_hours(
  p_token text, p_date date, p_start time, p_end time,
  p_break int, p_note text, p_employee uuid default null
) returns json
language plpgsql security definer set search_path = public as $$
declare
  me public.employees := priv.who(p_token);
  target uuid := me.id;
  total int;
begin
  if p_employee is not null and p_employee <> me.id then
    perform priv.boss(p_token);
    target := p_employee;
  end if;
  if p_date is null or p_start is null or p_end is null then
    raise exception 'Vul datum, begin- en einduur in';
  end if;
  if p_date > priv.today() then raise exception 'Deze datum ligt in de toekomst'; end if;
  if not me.is_admin and p_date < priv.today() - 7 then
    raise exception 'Ouder dan 7 dagen: vraag je beheerder om dit aan te passen';
  end if;

  total := extract(epoch from (p_end - p_start))::int / 60;
  if total < 0 then total := total + 1440; end if;  -- werken tot na middernacht
  if total = 0 then raise exception 'Begin- en einduur zijn gelijk'; end if;
  if coalesce(p_break, 0) < 0 or coalesce(p_break, 0) >= total then
    raise exception 'De pauze klopt niet';
  end if;
  total := total - coalesce(p_break, 0);

  insert into hours (employee_id, work_date, start_time, end_time, break_minutes, minutes, note)
  values (target, p_date, p_start, p_end, coalesce(p_break, 0), total, left(coalesce(p_note, ''), 500))
  on conflict (employee_id, work_date) do update set
    start_time = excluded.start_time, end_time = excluded.end_time,
    break_minutes = excluded.break_minutes, minutes = excluded.minutes,
    note = excluded.note, updated_at = now();
  return json_build_object('minutes', total);
end $$;

create or replace function public.my_hours(p_token text) returns json
language plpgsql security definer set search_path = public as $$
declare me public.employees := priv.who(p_token);
begin
  return (select coalesce(json_agg(h order by h.work_date desc), '[]')
            from hours h where h.employee_id = me.id and h.work_date >= priv.today() - 31);
end $$;

create or replace function public.admin_overview(p_token text, p_from date, p_to date) returns json
language plpgsql security definer set search_path = public as $$
begin
  perform priv.boss(p_token);
  return json_build_object(
    'employees', (select coalesce(json_agg(json_build_object(
        'id', e.id, 'name', e.name, 'is_admin', e.is_admin, 'active', e.active,
        'sent_today', exists (select 1 from hours h
                              where h.employee_id = e.id and h.work_date = priv.today())
      ) order by e.name), '[]') from employees e),
    'hours', (select coalesce(json_agg(json_build_object(
        'id', h.id, 'employee_id', h.employee_id, 'name', e.name, 'work_date', h.work_date,
        'start_time', h.start_time, 'end_time', h.end_time,
        'break_minutes', h.break_minutes, 'minutes', h.minutes, 'note', h.note
      ) order by h.work_date desc, e.name), '[]')
      from hours h join employees e on e.id = h.employee_id
      where h.work_date between p_from and p_to)
  );
end $$;

create or replace function public.admin_add_employee(p_token text, p_name text, p_code text, p_admin boolean)
returns void language plpgsql security definer set search_path = public, extensions as $$
begin
  perform priv.boss(p_token);
  if length(trim(coalesce(p_name, ''))) < 2 then raise exception 'Vul een naam in'; end if;
  perform priv.check_code(p_code, p_admin);
  if exists (select 1 from employees where lower(name) = lower(trim(p_name))) then
    raise exception 'Die naam bestaat al';
  end if;
  insert into employees (name, code_hash, is_admin)
  values (trim(p_name), crypt(p_code, gen_salt('bf', 10)), p_admin);
end $$;

create or replace function public.admin_set_code(p_token text, p_employee uuid, p_code text)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare target public.employees;
begin
  perform priv.boss(p_token);
  select * into target from employees where id = p_employee;
  if target.id is null then raise exception 'Niet gevonden'; end if;
  perform priv.check_code(p_code, target.is_admin);
  update employees set code_hash = crypt(p_code, gen_salt('bf', 10)), failed = 0, locked_until = null
   where id = p_employee;
  delete from sessions where employee_id = p_employee;
end $$;

-- Uit dienst: kan niet meer inloggen, de uren blijven bewaard.
create or replace function public.admin_set_active(p_token text, p_employee uuid, p_active boolean)
returns void language plpgsql security definer set search_path = public as $$
declare me public.employees := priv.boss(p_token);
begin
  if p_employee = me.id then raise exception 'Je kan jezelf niet uitschakelen'; end if;
  update employees set active = p_active where id = p_employee;
  if not p_active then delete from sessions where employee_id = p_employee; end if;
end $$;

create or replace function public.admin_delete_hours(p_token text, p_id uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  perform priv.boss(p_token);
  delete from hours where id = p_id;
end $$;

grant execute on function
  public.login(text, text), public.logout(text),
  public.save_hours(text, date, time, time, int, text, uuid), public.my_hours(text),
  public.admin_overview(text, date, date), public.admin_add_employee(text, text, text, boolean),
  public.admin_set_code(text, uuid, text), public.admin_set_active(text, uuid, boolean),
  public.admin_delete_hours(text, uuid)
to anon;
