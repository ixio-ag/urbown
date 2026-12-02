import type { IconName } from "@/components/ui/icons";

// Module der Netzwerk-App (UB05 2.1, UB02 8.13). Schlüssel = Pfad unter /[netzwerk]/ (Typ-Schlüssel des Prototyps).
export type ModuleKey =
  | "flaechen"
  | "immobilien"
  | "forum"
  | "news"
  | "events"
  | "dokumente"
  | "gruppen"
  | "karte"
  | "mitglieder"
  | "nachrichten"
  | "portfolio"
  | "einladen";

export type AppModule = { key: ModuleKey; label: string; icon: IconName; group: "netzwerk" | "persoenlich" };

export const MODULES: AppModule[] = [
  { key: "flaechen", label: "Vakante Flächen", icon: "store", group: "netzwerk" },
  { key: "immobilien", label: "Immobilien", icon: "building", group: "netzwerk" },
  { key: "forum", label: "Forum", icon: "forum", group: "netzwerk" },
  { key: "news", label: "City News", icon: "news", group: "netzwerk" },
  { key: "events", label: "Events", icon: "cal", group: "netzwerk" },
  { key: "dokumente", label: "Dokumente", icon: "folder", group: "netzwerk" },
  { key: "gruppen", label: "Gruppen", icon: "group", group: "netzwerk" },
  { key: "karte", label: "Karte", icon: "map", group: "netzwerk" },
  { key: "mitglieder", label: "Mitglieder", icon: "users", group: "netzwerk" },
  { key: "nachrichten", label: "Nachrichten", icon: "msg", group: "persoenlich" },
  { key: "portfolio", label: "Mein Portfolio", icon: "user", group: "persoenlich" },
  { key: "einladen", label: "Personen einladen", icon: "invite", group: "persoenlich" },
];

export function findModule(key: string): AppModule | undefined {
  return MODULES.find((m) => m.key === key);
}

// Kacheln im Sheet «Erstellen» (UB02 8.13): 9 Ziele, je eine Platzhalterseite unter /[netzwerk]/erstellen/[typ]
export type CreateType = { key: string; label: string; icon: IconName; title: string };

export const CREATE_TYPES: CreateType[] = [
  { key: "post", label: "Post", icon: "text", title: "Post schreiben" },
  { key: "bild", label: "Bild", icon: "img", title: "Bild teilen" },
  { key: "umfrage", label: "Umfrage", icon: "poll", title: "Umfrage starten" },
  { key: "flaeche", label: "Vakante Fläche", icon: "store", title: "Fläche inserieren" },
  { key: "immobilie", label: "Immobilie", icon: "building", title: "Immobilie inserieren" },
  { key: "event", label: "Event", icon: "cal", title: "Event erstellen" },
  { key: "news", label: "City News", icon: "news", title: "City News schreiben" },
  { key: "thema", label: "Forenthema", icon: "forum", title: "Thema eröffnen" },
  { key: "punkt", label: "Kartenpunkt", icon: "location", title: "Ort eintragen" },
];

export function findCreateType(key: string): CreateType | undefined {
  return CREATE_TYPES.find((t) => t.key === key);
}

/** Bereich eines App-Pfads (für den Netzwerk-Wechsel): «» = Dashboard, sonst Modul, «admin» oder «erstellen». */
export function areaOfPath(pathname: string): string {
  return pathname.split("/").filter(Boolean)[1] ?? "";
}

/**
 * Ziel beim Netzwerk-Wechsel (UB05 2.4): gleiches Modul im neuen Netzwerk, nie eine Detailseite;
 * «admin» nur mit Recht im Zielnetzwerk, sonst Dashboard.
 */
export function switchTarget(pathname: string, targetSlug: string, targetIsAdmin: boolean): string {
  const area = areaOfPath(pathname);
  if (area === "admin") return targetIsAdmin ? `/${targetSlug}/admin` : `/${targetSlug}`;
  if (findModule(area)) return `/${targetSlug}/${area}`;
  return `/${targetSlug}`;
}
