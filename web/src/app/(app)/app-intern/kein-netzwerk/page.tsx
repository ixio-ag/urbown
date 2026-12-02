import type { Metadata } from "next";
import { LogoutButton, SimplePage } from "@/components/app/simple-page";
import { CONTACT_EMAIL } from "@/lib/site";

export const metadata: Metadata = { title: { absolute: "Kein Netzwerk – urbown" } };

/** Konto ohne zugängliches Netzwerk (UB05 2.3). */
export default function KeinNetzwerkPage() {
  return (
    <SimplePage label="Angemeldet" title="Noch kein Netzwerk">
      <p>
        Ihr Konto ist noch keinem Netzwerk zugeordnet. Bitte wenden Sie sich an die Administration Ihrer Stadt oder an{" "}
        <a href={`mailto:${CONTACT_EMAIL}`} className="underline underline-offset-[3px] hover:decoration-2">
          {CONTACT_EMAIL}
        </a>
        .
      </p>
      <div>
        <LogoutButton />
      </div>
    </SimplePage>
  );
}
