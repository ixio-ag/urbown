// Daten für Navigation und Netzwerk-Wechsel (vom Server berechnet, an Client-Bausteine übergeben)

export type SwitchOption = {
  slug: string;
  name: string;
  /** Person ist dort Admin (Ziel «admin» erlaubt). */
  isAdmin: boolean;
};

export type AppNavProps = {
  slug: string;
  networkName: string;
  /** Zugängliche Netzwerke der Person (für den Wechsel). Das aktuelle ist enthalten, ausser beim Superadmin-Besuch. */
  options: SwitchOption[];
  /** Eintrag «Admin [Stadt]» (Admin des Netzwerks oder Superadmin). */
  showAdmin: boolean;
  /** Eintrag «urbown.com» (Superadmin). */
  showSuperadmin: boolean;
  personName: string;
};
