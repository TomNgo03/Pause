-- Apply to a staging project and verify with two authorized test users.
begin;

drop policy "owners add membership" on public.circle_members;
create policy "circle owners approve membership" on public.circle_members for insert to authenticated
with check (
  exists (
    select 1 from public.circles
    where id = circle_id and owner_id = (select auth.uid())
      and (role = 'member' or user_id = owner_id)
  )
);

drop policy "members manage rooms" on public.focus_rooms;
create policy "members read rooms" on public.focus_rooms for select to authenticated
using (public.is_circle_member(circle_id));
create policy "members create their rooms" on public.focus_rooms for insert to authenticated
with check (public.is_circle_member(circle_id) and creator_id = (select auth.uid()));
create policy "creators update their rooms" on public.focus_rooms for update to authenticated
using (public.is_circle_member(circle_id) and creator_id = (select auth.uid()))
with check (public.is_circle_member(circle_id) and creator_id = (select auth.uid()));
create policy "creators delete their rooms" on public.focus_rooms for delete to authenticated
using (public.is_circle_member(circle_id) and creator_id = (select auth.uid()));

drop policy "join as self" on public.room_participants;
create policy "circle members join rooms as themselves" on public.room_participants for insert to authenticated
with check (
  user_id = (select auth.uid())
  and exists (
    select 1 from public.focus_rooms
    where id = room_id and public.is_circle_member(circle_id)
  )
);
commit;
