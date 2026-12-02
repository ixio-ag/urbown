import type { Metadata } from "next";
import Link from "next/link";
import { buttonVariants } from "@/components/ui/button";
import { PageHeader } from "@/components/app/shell";

export const metadata: Metadata = { title: "Seite nicht gefunden – urbown" };

/** Unbekannte Seite innerhalb eines Netzwerks (Status 404, innerhalb der App-Shell). Text wie die 404 der Landingpage. */
export default function NetworkNotFound() {
  return (
    <>
      <PageHeader label="Fehler 404" title="Diese Seite gibt es nicht." />
      <div>
        <Link href="/" className={buttonVariants({ variant: "secondary" })}>
          Zu meinem Netzwerk
        </Link>
      </div>
    </>
  );
}
