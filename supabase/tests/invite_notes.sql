begin;
insert into auth.users(id) values ('00000000-0000-0000-0000-000000000081'),('00000000-0000-0000-0000-000000000082'),('00000000-0000-0000-0000-000000000083');
insert into public.profiles(id,first_name,job_title,goal,date_of_birth,city,platonic_agreement)
select id,'Alex','Designer','Find a hiking buddy.','1990-01-01','Scottsdale',true from auth.users where id::text like '00000000-0000-0000-0000-00000000008%';
insert into storage.objects(bucket_id,name)
select 'private-photos',id::text || '/profile.jpg' from public.profiles where id::text like '00000000-0000-0000-0000-00000000008%';
update public.pilot_features set photo_review_required=false;
set local role service_role;
do $$
declare a uuid := '00000000-0000-0000-0000-000000000081';
    b uuid := '00000000-0000-0000-0000-000000000082';
    c uuid := '00000000-0000-0000-0000-000000000083';
    retry uuid := '00000000-0000-0000-0000-000000000091';
    first_expiry timestamptz; result jsonb;
begin
    perform public.pilot_discovery_visibility(a,true);
    perform public.pilot_discovery_visibility(b,true);
    perform public.pilot_discovery_visibility(c,true);
    perform public.pilot_invite_notes(b,'save','Golf Saturday?',retry);
    select expires_at into first_expiry from private.invite_notes where user_id=b;
    perform public.pilot_invite_notes(b,'save','Golf Saturday?',retry);
    if (select expires_at from private.invite_notes where user_id=b) <> first_expiry then raise exception 'Retry extends expiry'; end if;
    if jsonb_array_length(public.pilot_invite_notes(a,'list')->'notes') <> 0 then raise exception 'Stranger sees invitation'; end if;
    perform public.pilot_discovery_decide(a,b,'connect');
    if jsonb_array_length(public.pilot_invite_notes(a,'list')->'notes') <> 0 then raise exception 'One-sided connection sees invitation'; end if;
    perform public.pilot_discovery_decide(b,a,'connect');
    result := public.pilot_invite_notes(a,'list');
    if jsonb_array_length(result->'notes') <> 1 then raise exception 'Mutual connection missing invitation'; end if;
    if (result->'notes'->0) ? 'gender' or (result->'notes'->0) ? 'date_of_birth' then raise exception 'Private fields exposed'; end if;
    if (public.pilot_discovery_feed(c)->'candidates'->0) ? 'gender' then raise exception 'Discovery exposes gender'; end if;
    if (select count(*) from private.invite_notes where user_id=b) <> 1 then raise exception 'Multiple current invitations'; end if;
    begin
        perform public.pilot_invite_notes(b,'save','Changed',retry);
        raise exception 'Reused retry accepted';
    exception when sqlstate 'P0002' then null; end;
    begin
        perform public.pilot_invite_notes(b,'save',repeat('x',121),gen_random_uuid());
        raise exception 'Oversize accepted';
    exception when sqlstate '22023' then null; end;
    begin
        perform public.pilot_invite_notes(b,'save',U&'\2003\FEFF',gen_random_uuid());
        raise exception 'Blank accepted';
    exception when sqlstate '22023' then null; end;
    perform public.pilot_discovery_visibility(b,false);
    if jsonb_array_length(public.pilot_invite_notes(a,'list')->'notes') <> 0 then raise exception 'Hidden invitation visible'; end if;
    perform public.pilot_discovery_visibility(b,true);
    update private.invite_notes set updated_at=now()-interval '25 hours',expires_at=now()-interval '1 hour' where user_id=b;
    if jsonb_array_length(public.pilot_invite_notes(a,'list')->'notes') <> 0 then raise exception 'Expired invitation visible'; end if;
    if public.pilot_invite_notes(b,'list')->'own' <> 'null'::jsonb then raise exception 'Expired own invitation visible'; end if;
    perform public.pilot_invite_notes(b,'save','Concert tonight?',gen_random_uuid());
    perform public.pilot_discovery_block(b,a);
    if jsonb_array_length(public.pilot_invite_notes(a,'list')->'notes') <> 0 then raise exception 'Reverse block ignored'; end if;
    perform public.pilot_invite_notes(b,'remove');
    perform public.pilot_invite_notes(b,'remove');
    if exists(select 1 from private.invite_notes where user_id=b) then raise exception 'Remove failed'; end if;
    perform public.pilot_invite_notes(c,'save','Hike?',gen_random_uuid());
end;
$$;
reset role;
-- Other profiles and raw notes remain inaccessible.
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000081',true);
do $$ begin
    if exists(select 1 from public.profiles where id='00000000-0000-0000-0000-000000000082') then raise exception 'Other profile visible'; end if;
    begin
        perform public.pilot_invite_notes('00000000-0000-0000-0000-000000000082','list');
        raise exception 'Client RPC granted';
    exception when insufficient_privilege then null; end;
    begin
        perform 1 from private.invite_notes;
        raise exception 'Client table read granted';
    exception when insufficient_privilege then null; end;
end $$;
reset role;
delete from auth.users where id='00000000-0000-0000-0000-000000000083';
do $$ begin
    if exists(select 1 from private.invite_notes where user_id='00000000-0000-0000-0000-000000000083') then raise exception 'Deleted account left invitation'; end if;
end $$;
rollback;
