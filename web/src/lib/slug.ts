/**
 * Stadtname → Kürzel für app.urbown.com/… und [kürzel].urbown.com (UB05 2.1, Entscheid Marc 03.12.2026: gilt überall –
 * Adress-Kasten der Landingpage und «Neue Stadt anlegen»): klein, «ä/ö/ü» → «ae/oe/ue», «ß» → «ss», übrige Akzente weg,
 * Leerzeichen und andere Zeichen → «-», höchstens 40 Zeichen («Frankfurt am Main» → «frankfurt-am-main»).
 */
export function networkSlug(input: string): string {
  return input
    .toLowerCase()
    .replace(/ä/g, "ae")
    .replace(/ö/g, "oe")
    .replace(/ü/g, "ue")
    .replace(/ß/g, "ss")
    .normalize("NFD")
    .replace(/[̀-ͯ]/g, "")
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "")
    .slice(0, 40)
    .replace(/-+$/g, "");
}
