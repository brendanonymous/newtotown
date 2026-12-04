begin;

-- Persist eligibility before a profile exists. Members cannot edit these answers
-- to change branding; administrative corrections use the service role.
create table public.signup_details (
    user_id uuid primary key references auth.users(id) on delete cascade,
    gender text not null check (gender in ('m', 'f')),
    is_adult boolean not null check (is_adult),
    city text not null check (city = 'Scottsdale'),
    recorded_at timestamptz not null default now()
);
alter table public.signup_details enable row level security;
revoke all on public.signup_details from public, anon, authenticated;
grant select on public.signup_details to authenticated;
grant insert (user_id, gender, is_adult, city) on public.signup_details to authenticated;
grant all on public.signup_details to service_role;
create policy "Owners read signup details" on public.signup_details
    for select to authenticated using ((select auth.uid()) = user_id);
create policy "Owners record signup details" on public.signup_details
    for insert to authenticated with check ((select auth.uid()) = user_id);

commit;
