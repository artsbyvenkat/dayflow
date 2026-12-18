-- DAYFLOW sync table. Run this once in your Supabase project: SQL Editor -> New query -> paste -> Run.
create table if not exists public.docs (
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  col text not null,
  id text not null,
  data jsonb not null default '{}'::jsonb,
  updated_at bigint not null,
  deleted boolean not null default false,
  primary key (user_id, col, id)
);
create index if not exists docs_user_updated on public.docs (user_id, updated_at);

alter table public.docs enable row level security;
drop policy if exists "own rows" on public.docs;
create policy "own rows" on public.docs
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- Live updates between devices
alter publication supabase_realtime add table public.docs;
