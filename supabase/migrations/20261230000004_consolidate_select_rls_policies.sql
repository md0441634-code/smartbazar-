-- Consolidate read policies to avoid redundant permissive SELECT policies.
drop policy if exists "products_public_read_active" on public.products;
drop policy if exists "approved_sellers_read_own_products" on public.products;
create policy "products_public_or_seller_read" on public.products for select to anon, authenticated
using (
 is_active = true
 or ((select auth.uid()) is not null and seller_id = (select auth.uid())
     and exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.account_role = 'seller'))
);
drop policy if exists "seller_application_select_own" on public.seller_applications;
drop policy if exists "admins_read_all_seller_applications" on public.seller_applications;
create policy "seller_applications_owner_or_admin_read" on public.seller_applications for select to authenticated
using (
 user_id = (select auth.uid())
 or exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.account_role = 'admin')
);