-- 0011 – Tabellenrechte der API-Rollen einschränken
-- Die Supabase-Standardrechte geben anon/authenticated auch TRUNCATE (umgeht RLS), REFERENCES und TRIGGER.
-- Die App braucht nur SELECT, INSERT, UPDATE, DELETE (jeweils durch RLS begrenzt). Gilt auch für künftige Tabellen.

revoke truncate, references, trigger on all tables in schema public from anon, authenticated;

alter default privileges in schema public revoke truncate, references, trigger on tables from anon, authenticated;
alter default privileges for role postgres in schema public revoke truncate, references, trigger on tables from anon, authenticated;
