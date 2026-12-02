import type { Metadata } from "next";

// Netzwerk-App (app.urbown.com, UB05). Nur über den App-Host erreichbar: proxy.ts schreibt dorthin um,
// prüft vorher Sitzung und Zugang und liefert «Kein Zugang» mit Status 404. Kein Archivo 900 (UB02 11).
// Kein Suspense hier: notFound() von /kein-zugang muss ausserhalb jeder Suspense-Grenze bleiben (echter 404 mit Inhalt).
// Dynamische Seiten (Sitzung, params) haben ihre eigene Suspense-Grenze.
export const metadata: Metadata = {
  title: { absolute: "urbown" },
  robots: { index: false, follow: false },
};

export default function AppLayout({ children }: LayoutProps<"/app-intern">) {
  return (
    <div className="min-h-dvh bg-paper text-base lg:text-ui">
      {children}
    </div>
  );
}
