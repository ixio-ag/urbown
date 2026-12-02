/** Stadtname → Kürzel für app.urbown.com/… (UB03 3.1): klein, ä→a, ö→o, ü→u, ß→ss, Rest → «-». */
export function citySlug(input: string): string {
  return input
    .toLowerCase()
    .replace(/ß/g, "ss")
    .normalize("NFD")
    .replace(/[̀-ͯ]/g, "")
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "");
}

/**
 * Kürzel-Vorschlag für «Neue Stadt anlegen» (UB05 2.1): klein, «ä/ö/ü» → «ae/oe/ue», «ß» → «ss»,
 * übrige Akzente weg, Leerzeichen und andere Zeichen → «-», höchstens 40 Zeichen
 * («Frankfurt am Main» → «frankfurt-am-main»).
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
