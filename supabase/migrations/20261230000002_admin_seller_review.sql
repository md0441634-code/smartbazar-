-- Only admins can review applications. Approval synchronizes seller role.
grant update (status, reviewed_by, reviewed_at) on public.seller_applications to authenticated;
create policy "admins_read_all_seller_applications" on public.seller_applications for select to authenticated
using (exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.account_role = 'admin'));
create policy "admins_review_seller_applications" on public.seller_applications for update to authenticated
using (exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.account_role = 'admin'))
with check (exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.account_role = 'admin'));
create or replace function public.sync_seller_role_after_review()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
 if new.status = 'approved' then
   update public.profiles set account_role = 'seller' where id = new.user_id;
 elsif new.status = 'rejected' then
   update public.profiles set account_role = 'customer' where id = new.user_id;
 end if;
 return new;
end;
$$;
revoke all on function public.sync_seller_role_after_review() from public, anon, authenticated;
drop trigger if exists on_seller_application_reviewed on public.seller_applications;
create trigger on_seller_application_reviewed after update of status on public.seller_applications
for each row when (old.status is distinct from new.status)
execute function public.sync_seller_role_after_review();