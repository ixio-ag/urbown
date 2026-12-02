import { notFound } from "next/navigation";

/** Ziel der Umschreibung «Kein Zugang» aus proxy.ts: notFound() → app-intern/not-found.tsx mit echtem Status 404. */
export default function KeinZugangPage() {
  notFound();
}
