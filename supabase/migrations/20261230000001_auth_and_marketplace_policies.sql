-- Auth profile trigger and safe client access policies.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  insert into public.profiles (id, display_name)
  values (new.id, coalesce(new.raw_user_meta_data ->> 'display_name', new.raw_user_meta_data ->> 'name'))
  on conflict (id) do nothing;
  return new;
end;
$$;
revoke all on function public.handle_new_user() from public, anon, authenticated;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
for each row execute function public.handle_new_user();

grant select on public.profiles to authenticated;
grant update (display_name, phone) on public.profiles to authenticated;
grant select on public.seller_applications to authenticated;
grant insert (user_id, shop_name, contact_phone) on public.seller_applications to authenticated;
grant select on public.products to anon, authenticated;
grant insert (seller_id, name, description, price_bdt, stock, is_active) on public.products to authenticated;
grant update (name, description, price_bdt, stock, is_active) on public.products to authenticated;
grant delete on public.products to authenticated;
grant select on public.orders to authenticated;
grant select on public.order_items to authenticated;

create policy "profile_select_own" on public.profiles for select to authenticated using ((select auth.uid()) = id);
create policy "profile_update_own" on public.profiles for update to authenticated using ((select auth.uid()) = id) with check ((select auth.uid()) = id);
create policy "seller_application_select_own" on public.seller_applications for select to authenticated using ((select auth.uid()) = user_id);
create policy "seller_application_insert_own" on public.seller_applications for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "products_public_read_active" on public.products for select to anon, authenticated using (is_active = true);
create policy "approved_sellers_insert_products" on public.products for insert to authenticated with check (
 seller_id = (select auth.uid())
 and exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.account_role = 'seller')
 and exists (select 1 from public.seller_applications a where a.user_id = (select auth.uid()) and a.status = 'approved')
);
create policy "approved_sellers_update_own_products" on public.products for update to authenticated
using (seller_id = (select auth.uid()) and exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.account_role = 'seller') and exists (select 1 from public.seller_applications a where a.user_id = (select auth.uid()) and a.status = 'approved'))
with check (seller_id = (select auth.uid()) and exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.account_role = 'seller') and exists (select 1 from public.seller_applications a where a.user_id = (select auth.uid()) and a.status = 'approved'));
create policy "approved_sellers_delete_own_products" on public.products for delete to authenticated
using (seller_id = (select auth.uid()) and exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.account_role = 'seller') and exists (select 1 from public.seller_applications a where a.user_id = (select auth.uid()) and a.status = 'approved'));
create policy "customers_read_own_orders" on public.orders for select to authenticated using (customer_id = (select auth.uid()));
create policy "customers_and_sellers_read_relevant_order_items" on public.order_items for select to authenticated using (
 exists (select 1 from public.orders o where o.id = order_id and o.customer_id = (select auth.uid()))
 or seller_id = (select auth.uid())
);