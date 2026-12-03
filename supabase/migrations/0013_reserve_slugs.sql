-- 0013 – Weitere reservierte Kürzel (Entscheid Marc, 03.12.2026): später für Teilen-Links und Flächengesuche gebraucht.
insert into private.reserved_slugs (slug, reason) values
  ('teilen', 'Route (Teilen-Links)'),
  ('gesuch', 'Route (Flächengesuche)'),
  ('gesuche', 'Route (Flächengesuche)')
on conflict (slug) do nothing;
