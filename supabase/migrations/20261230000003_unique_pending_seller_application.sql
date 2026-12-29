create unique index if not exists seller_applications_one_pending_per_user
on public.seller_applications (user_id) where status = 'pending';