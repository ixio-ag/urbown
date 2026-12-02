import { Badge } from "@/components/ui/badge";
import { ButtonLink } from "@/components/ui/button";
import { Hero, HeroCard, Outline, Section, SectionTitle, Note } from "@/components/site/section";
import { NETWORKS, type NetworkRow } from "@/content/networks-public";
import { typo } from "@/components/ui/typo";
import { pageMetadata } from "@/lib/metadata";
import { APP_URL, DEMO_URL } from "@/lib/site";

export const metadata = pageMetadata({
  path: "/netzwerke",
  title: "Netzwerke & Login",
  description: "Ein Login für alle urbown-Netzwerke unter app.urbown.com. Jede Stadt mit eigener Kurzadresse.",
});

export default function NetzwerkePage() {
  return (
    <>
      <Hero
        label="Login"
        title={
          <>
            Ein Login für <Outline>alle</Outline> Netzwerke.
          </>
        }
        lead="Melden Sie sich unter app.urbown.com an. Sie landen automatisch in Ihrem Netzwerk. Sind Sie in mehreren Städten Mitglied, wechseln Sie mit einem Klick."
        actions={
          <>
            <ButtonLink href={APP_URL} size="lg" lift>
              Anmelden
            </ButtonLink>
            <ButtonLink href={DEMO_URL} variant="secondary" size="lg" lift>
              Demo öffnen
            </ButtonLink>
          </>
        }
        aside={
          <HeroCard label="Adresse">
            <p className="border-b-[1.5px] border-ink pb-2.5 font-mono text-addr break-all">app.urbown.com</p>
            <p className="text-sm text-ink-2">Jede Stadt hat zusätzlich eine Kurzadresse, z. B. mannheim.urbown.com. Sie führt direkt zum Login.</p>
          </HeroCard>
        }
      />

      <Section variant="paper" labelledBy="netzwerke" innerClassName="gap-7">
        <SectionTitle label="Netzwerke" title="Diese Städte sind dabei." id="netzwerke" />
        {/* K13: unter 680 px Kartenliste, ab 680 px Tabelle – beide aus NETWORKS */}
        <ul role="list" className="flex flex-col border-t-[1.5px] border-ink md:hidden">
          {NETWORKS.map((n) => (
            <li key={n.city} className="flex flex-col gap-2 border-b border-line py-4">
              <h3 className="text-xl font-bold">{n.city}</h3>
              <dl className="flex flex-col gap-1 text-ui">
                <div className="flex flex-col">
                  <dt className="lbl">Netzwerk</dt>
                  <dd className="font-mono break-all">{n.network}</dd>
                </div>
                <div className="flex flex-col">
                  <dt className="lbl">Kurzadresse</dt>
                  <dd className="font-mono break-all">{n.shortAddress}</dd>
                </div>
              </dl>
              <div className="pt-1">
                <NetworkStatus status={n.status} />
              </div>
            </li>
          ))}
        </ul>
        <div className="hidden border-t-[1.5px] border-ink md:block">
          <table className="w-full border-collapse text-ui">
            <caption className="sr-only">Netzwerke mit Adresse, Kurzadresse und Status</caption>
            <thead>
              <tr>
                {["Stadt", "Netzwerk", "Kurzadresse", "Status"].map((h) => (
                  <th key={h} scope="col" className="lbl border-b border-ink px-3.5 py-3 text-left font-normal whitespace-nowrap">
                    {h}
                  </th>
                ))}
              </tr>
            </thead>
            <tbody>
              {NETWORKS.map((n) => (
                <tr key={n.city}>
                  <th scope="row" className="border-b border-line p-3.5 text-left align-top font-bold">
                    {n.city}
                  </th>
                  <td className="border-b border-line p-3.5 align-top font-mono break-all">{n.network}</td>
                  <td className="border-b border-line p-3.5 align-top font-mono break-all">{n.shortAddress}</td>
                  <td className="border-b border-line px-3.5 py-2.5 align-top whitespace-nowrap">
                    <NetworkStatus status={n.status} />
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
        <Note>
          <p className="font-bold">Erster Login nach der Umstellung?</p>
          <p className="text-ink-2">
            {typo(
              "Geben Sie wie gewohnt Ihre E-Mail-Adresse ein. Sie erhalten dann automatisch eine E-Mail mit einem 6-stelligen Code. Damit bestätigen Sie, dass das Konto Ihnen gehört, und legen einmalig ein neues Passwort fest.",
            )}
          </p>
        </Note>
      </Section>
    </>
  );
}

function NetworkStatus({ status }: { status: NetworkRow["status"] }) {
  if (status.kind === "link") {
    return (
      <ButtonLink href={status.href} variant="secondary" size="sm" className="rounded-sm">
        {status.label}
      </ButtonLink>
    );
  }
  return <Badge variant={status.kind === "badge-solid" ? "solid" : "outline"}>{status.label}</Badge>;
}
