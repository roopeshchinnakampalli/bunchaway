-- In-app account deletion, which both app stores require.
-- Deleting the sign-in also deletes the profile, devices and blocks. The person stays in
-- their trips as an anonymous "Former member", so that everyone else's costs still add up.
create function public.delete_my_account() returns void
language plpgsql security definer set search_path = '' as $$
begin
  if (select auth.uid()) is null then raise exception 'not_signed_in'; end if;
  delete from auth.users where id = (select auth.uid());
end;
$$;
revoke execute on function public.delete_my_account() from public, anon, authenticated;
grant execute on function public.delete_my_account() to authenticated;
