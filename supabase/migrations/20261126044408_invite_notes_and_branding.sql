begin;

create table if not exists private.invite_notes (
    user_id uuid primary key references public.profiles(id) on delete cascade,
    body text not null check (char_length(body) between 1 and 120),
    retry_id uuid not null,
    updated_at timestamptz not null,
    expires_at timestamptz not null,
    constraint invite_note_not_blank check (body !~ U&'^[\0009-\000D\0020\00A0\1680\2000-\200A\2028\2029\202F\205F\3000\FEFF]*$'),
    constraint invite_note_lifetime check (expires_at = updated_at + interval '24 hours')
);
alter table private.invite_notes enable row level security;
revoke all on private.invite_notes from public, anon, authenticated, service_role;
grant select, insert, update, delete on private.invite_notes to service_role;

-- The verified Auth caller is injected only by the Edge Function.
create or replace function public.pilot_invite_notes(person uuid, operation text, content text default null, retry_id uuid default null)
returns jsonb language plpgsql volatile security invoker set search_path = '' as $$
declare existing private.invite_notes; stamp timestamptz := clock_timestamp();
begin
    if operation is null or operation not in ('list','save','remove') then
        raise exception 'Invalid invitation request' using errcode = '22023';
    end if;
    -- Serializes this owner's replacements, removals and account deletion.
    perform 1 from public.profiles where id = person for update;
    if not found then raise exception 'Invitations unavailable' using errcode = 'P0001'; end if;
    if operation = 'save' then
        if content is null or char_length(content) not between 1 and 120 or retry_id is null
            or content ~ U&'^[\0009-\000D\0020\00A0\1680\2000-\200A\2028\2029\202F\205F\3000\FEFF]*$' then
            raise exception 'Invalid invitation' using errcode = '22023';
        end if;
        if private.discovery_state(person) <> 'ready' then
            raise exception 'Invitations unavailable' using errcode = 'P0001';
        end if;
        select * into existing from private.invite_notes where user_id = person;
        if found and existing.retry_id = pilot_invite_notes.retry_id then
            if existing.body <> content then
                raise exception 'Invitation retry conflict' using errcode = 'P0002';
            end if;
            -- A lost response retry must not extend the original expiry.
        else
            insert into private.invite_notes(user_id,body,retry_id,updated_at,expires_at)
                values(person,content,retry_id,stamp,stamp + interval '24 hours')
                on conflict(user_id) do update set body=excluded.body, retry_id=excluded.retry_id,
                    updated_at=excluded.updated_at, expires_at=excluded.expires_at;
        end if;
    elsif operation = 'remove' then
        delete from private.invite_notes where user_id = person;
    end if;
    return jsonb_build_object(
        'own', (select jsonb_build_object('author_id', n.user_id, 'first_name', p.first_name,
            'body',n.body,'updated_at',n.updated_at,'expires_at',n.expires_at)
            from private.invite_notes n join public.profiles p on p.id=n.user_id
            where n.user_id=person and n.expires_at > stamp),
        'notes', coalesce((select jsonb_agg(to_jsonb(candidate) order by candidate.updated_at desc, candidate.author_id)
            from (select n.user_id as author_id, p.first_name, n.body, n.updated_at, n.expires_at
                from private.invite_notes n join public.profiles p on p.id=n.user_id
                where n.user_id <> person and n.expires_at > stamp
                    and private.messaging_pair_allowed(person,n.user_id)
                order by n.updated_at desc, n.user_id limit 100) candidate), '[]'::jsonb)
    );
end;
$$;
revoke all on function public.pilot_invite_notes(uuid,text,text,uuid) from public, anon, authenticated;
grant execute on function public.pilot_invite_notes(uuid,text,text,uuid) to service_role;

commit;
