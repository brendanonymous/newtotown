begin;
insert into auth.users(id) values
    ('00000000-0000-0000-0000-000000000071'),
    ('00000000-0000-0000-0000-000000000072');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000071',true);
-- May precede a profile or agreement; only valid adult pilot answers are accepted.
do $$ begin
    begin
        insert into public.signup_details(user_id,gender,is_adult,city)
            values(auth.uid(),'f',false,'Scottsdale');
        raise exception 'Underage accepted';
    exception when check_violation then null; end;
    begin
        insert into public.signup_details(user_id,gender,is_adult,city)
            values(auth.uid(),'f',true,'Phoenix');
        raise exception 'Outside city accepted';
    exception when check_violation then null; end;
    begin
        insert into public.signup_details(user_id,gender,is_adult,city)
            values(auth.uid(),'unknown',true,'Scottsdale');
        raise exception 'Invalid gender accepted';
    exception when check_violation then null; end;
    begin
        insert into public.signup_details(user_id,gender,is_adult,city)
            values('00000000-0000-0000-0000-000000000072','f',true,'Scottsdale');
        raise exception 'Another account writable';
    exception when insufficient_privilege then null; end;
end $$;
insert into public.signup_details(user_id,gender,is_adult,city)
    values(auth.uid(),'f',true,'Scottsdale');
-- Lost-response retry or a second device must not change the first saved answer.
insert into public.signup_details(user_id,gender,is_adult,city)
    values(auth.uid(),'m',true,'Scottsdale') on conflict(user_id) do nothing;
do $$ begin
    if (select gender from public.signup_details where user_id=auth.uid()) <> 'f' then
        raise exception 'Retry changed gender'; end if;
    begin
        update public.signup_details set gender='m' where user_id=auth.uid();
        raise exception 'Member can change gender';
    exception when insufficient_privilege then null; end;
    begin
        delete from public.signup_details where user_id=auth.uid();
        raise exception 'Member can delete answers';
    exception when insufficient_privilege then null; end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000072',true);
do $$ begin
    if exists(select 1 from public.signup_details) then raise exception 'Other answers exposed'; end if;
end $$;
set local role anon;
do $$ begin
    begin
        perform 1 from public.signup_details;
        raise exception 'Anonymous read allowed';
    exception when insufficient_privilege then null; end;
end $$;
reset role;
delete from auth.users where id='00000000-0000-0000-0000-000000000071';
do $$ begin
    if exists(select 1 from public.signup_details where user_id='00000000-0000-0000-0000-000000000071') then
        raise exception 'Deleted account left answers'; end if;
end $$;
rollback;
