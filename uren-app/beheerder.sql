-- Eenmalig: maak jouw eigen beheerdersaccount.
-- Pas hieronder de naam en de code (8 tot 12 cijfers) aan en klik op Run.
do $$
declare
  naam text := 'Samir';
  code text := 'VERVANG_MIJ';
begin
  if code !~ '^[0-9]{8,12}$' then
    raise exception 'Kies eerst een eigen code van 8 tot 12 cijfers';
  end if;
  insert into public.employees (name, code_hash, is_admin)
  values (naam, extensions.crypt(code, extensions.gen_salt('bf', 10)), true);
end $$;
