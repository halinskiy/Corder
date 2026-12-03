-- Signed-in users may change only their own name and avatar in `profiles`.
-- Tier and the Paddle link columns are written by the Worker (service role)
-- from verified Paddle webhooks; before this, the "update own" policy let a
-- user point their profile at someone else's subscription id.
-- `updated_at` is set by the profiles_updated_at trigger, which column
-- privileges do not restrict.
revoke update on table public.profiles from anon, authenticated;
grant update (display_name, avatar_variant) on table public.profiles to authenticated;
