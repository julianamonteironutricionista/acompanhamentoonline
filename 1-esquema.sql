-- Acompanhamento 4 Meses - esquema da base de dados (Supabase)
-- Correr uma vez no SQL Editor do projeto Supabase. Pode voltar a correr-se sem perder dados.

-- 1. Tabelas ---------------------------------------------------------------

-- Emails da equipa (nutricionistas). Só estes veem todas as pacientes.
create table if not exists public.equipa (
  email text primary key check (email = lower(email))
);

-- Uma linha por paciente. Só emails desta lista (ou da equipa) conseguem entrar.
create table if not exists public.pacientes (
  id uuid primary key default gen_random_uuid(),
  email text not null unique check (email = lower(email)),
  nome text not null default '',
  inicio date not null default current_date,
  ativa boolean not null default true,
  criado_em timestamptz not null default now()
);

-- Registos de cada paciente: config/programa, dias/<data>, semanas/<segunda>.
create table if not exists public.docs (
  paciente_id uuid not null references public.pacientes(id) on delete cascade,
  col text not null check (col in ('config','dias','semanas')),
  id text not null,
  data jsonb not null,
  atualizado_em timestamptz not null default now(),
  primary key (paciente_id, col, id)
);

-- Conteúdo comum a todas as pacientes: receitas e kit de materiais.
create table if not exists public.partilhados (
  col text not null check (col in ('receitas','materiais')),
  id text not null,
  data jsonb not null,
  atualizado_em timestamptz not null default now(),
  primary key (col, id)
);

create or replace function public.toca_atualizado() returns trigger
language plpgsql as $$ begin new.atualizado_em := now(); return new; end $$;
drop trigger if exists docs_atualizado on public.docs;
create trigger docs_atualizado before update on public.docs for each row execute function public.toca_atualizado();
drop trigger if exists partilhados_atualizado on public.partilhados;
create trigger partilhados_atualizado before update on public.partilhados for each row execute function public.toca_atualizado();

-- 2. Quem é quem -----------------------------------------------------------

create or replace function public.email_atual() returns text
language sql stable as $$ select lower(coalesce(auth.jwt() ->> 'email', '')) $$;

create or replace function public.is_nutri() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.equipa where email = public.email_atual())
$$;

create or replace function public.meu_paciente() returns uuid
language sql stable security definer set search_path = public as $$
  select id from public.pacientes where email = public.email_atual() and ativa limit 1
$$;

-- Resumo para o painel da nutricionista (respeita as regras de acesso).
create or replace function public.resumo_pacientes()
returns table (paciente_id uuid, dias_registados bigint, ultimo_dia text)
language sql stable security invoker set search_path = public as $$
  select d.paciente_id, count(*), max(d.id)
  from public.docs d where d.col = 'dias' and public.is_nutri()
  group by d.paciente_id
$$;

revoke all on function public.resumo_pacientes() from anon;
revoke all on function public.is_nutri() from anon;
revoke all on function public.meu_paciente() from anon;

-- 3. Regras de acesso (RLS) ------------------------------------------------

alter table public.equipa enable row level security;
alter table public.pacientes enable row level security;
alter table public.docs enable row level security;
alter table public.partilhados enable row level security;

drop policy if exists equipa_ler on public.equipa;
create policy equipa_ler on public.equipa for select to authenticated using (public.is_nutri());

drop policy if exists pacientes_ler on public.pacientes;
create policy pacientes_ler on public.pacientes for select to authenticated
  using (public.is_nutri() or id = public.meu_paciente());
drop policy if exists pacientes_gerir on public.pacientes;
create policy pacientes_gerir on public.pacientes for all to authenticated
  using (public.is_nutri()) with check (public.is_nutri());

drop policy if exists docs_ler on public.docs;
create policy docs_ler on public.docs for select to authenticated
  using (public.is_nutri() or paciente_id = public.meu_paciente());
drop policy if exists docs_inserir on public.docs;
create policy docs_inserir on public.docs for insert to authenticated
  with check (public.is_nutri() or (paciente_id = public.meu_paciente() and col <> 'config'));
drop policy if exists docs_alterar on public.docs;
create policy docs_alterar on public.docs for update to authenticated
  using (public.is_nutri() or (paciente_id = public.meu_paciente() and col <> 'config'))
  with check (public.is_nutri() or (paciente_id = public.meu_paciente() and col <> 'config'));
drop policy if exists docs_apagar on public.docs;
create policy docs_apagar on public.docs for delete to authenticated
  using (public.is_nutri() or (paciente_id = public.meu_paciente() and col <> 'config'));

drop policy if exists partilhados_ler on public.partilhados;
create policy partilhados_ler on public.partilhados for select to authenticated
  using (public.is_nutri() or public.meu_paciente() is not null);
drop policy if exists partilhados_gerir on public.partilhados;
create policy partilhados_gerir on public.partilhados for all to authenticated
  using (public.is_nutri()) with check (public.is_nutri());

grant select, insert, update, delete on public.pacientes, public.docs, public.partilhados to authenticated;
grant select on public.equipa to authenticated;
revoke all on public.equipa, public.pacientes, public.docs, public.partilhados from anon;

-- 4. Só emails autorizados conseguem criar conta (o registo está aberto, mas este gatilho recusa os outros) ----------------------------

create or replace function public.so_autorizados() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from public.equipa where email = lower(new.email))
     and not exists (select 1 from public.pacientes where email = lower(new.email) and ativa) then
    raise exception 'Email nao autorizado';
  end if;
  return new;
end $$;
drop trigger if exists so_autorizados on auth.users;
create trigger so_autorizados before insert on auth.users
  for each row execute function public.so_autorizados();

-- 5. Ficheiros: fotos privadas por paciente, materiais públicos -------------

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('fotos', 'fotos', false, 5242880, array['image/jpeg','image/png','image/webp'])
on conflict (id) do nothing;
insert into storage.buckets (id, name, public, file_size_limit)
values ('materiais', 'materiais', true, 26214400)
on conflict (id) do nothing;

drop policy if exists fotos_ler on storage.objects;
create policy fotos_ler on storage.objects for select to authenticated
  using (bucket_id = 'fotos' and (public.is_nutri() or (storage.foldername(name))[1] = public.meu_paciente()::text));
drop policy if exists fotos_inserir on storage.objects;
create policy fotos_inserir on storage.objects for insert to authenticated
  with check (bucket_id = 'fotos' and (public.is_nutri() or (storage.foldername(name))[1] = public.meu_paciente()::text));
drop policy if exists fotos_apagar on storage.objects;
create policy fotos_apagar on storage.objects for delete to authenticated
  using (bucket_id = 'fotos' and (public.is_nutri() or (storage.foldername(name))[1] = public.meu_paciente()::text));

drop policy if exists materiais_ler on storage.objects;
create policy materiais_ler on storage.objects for select to authenticated
  using (bucket_id = 'materiais');
drop policy if exists materiais_gerir on storage.objects;
create policy materiais_gerir on storage.objects for all to authenticated
  using (bucket_id = 'materiais' and public.is_nutri()) with check (bucket_id = 'materiais' and public.is_nutri());

-- 6. Atualização em tempo real ---------------------------------------------

do $$ begin
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and tablename = 'docs') then
    alter publication supabase_realtime add table public.docs;
  end if;
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and tablename = 'partilhados') then
    alter publication supabase_realtime add table public.partilhados;
  end if;
end $$;

-- 7. A nutricionista define uma nova palavra-passe para uma paciente ----------
-- (sem emails automáticos: a paciente recebe a palavra-passe pela nutricionista)

create extension if not exists pgcrypto with schema extensions;

create or replace function public.nutri_define_password(p_email text, p_password text) returns void
language plpgsql security definer set search_path = public, extensions as $$
begin
  if not public.is_nutri() then raise exception 'Sem permissao'; end if;
  if length(coalesce(p_password, '')) < 8 then raise exception 'Palavra-passe curta'; end if;
  if not exists (select 1 from public.pacientes where email = lower(p_email)) then
    raise exception 'Nao e uma paciente';
  end if;
  update auth.users
     set encrypted_password = extensions.crypt(p_password, extensions.gen_salt('bf')),
         email_confirmed_at = coalesce(email_confirmed_at, now()),
         updated_at = now()
   where lower(email) = lower(p_email);
  if not found then raise exception 'Conta ainda nao criada'; end if;
end $$;
revoke all on function public.nutri_define_password(text, text) from public, anon;
grant execute on function public.nutri_define_password(text, text) to authenticated;
