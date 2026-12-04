"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useActionState, useEffect, useState, useTransition, type ReactNode } from "react";
import { Badge } from "@/components/ui/badge";
import { Button, buttonVariants } from "@/components/ui/button";
import { Dialog } from "@/components/ui/dialog";
import { FileDrop } from "@/components/ui/file-drop";
import { Checkbox, Disclosure, Field, Input, Radio, Select, describedBy } from "@/components/ui/form";
import { Table, type Column } from "@/components/ui/table";
import { cn } from "@/lib/cn";
import { networkSlug } from "@/lib/slug";
import {
  checkSlugAction,
  cloneNetworkAction,
  createNetworkAction,
  saveBrandingAction,
  setStatusAction,
  type ActionState,
} from "@/app/(app)/app-intern/superadmin/actions";

export type AdminNetwork = {
  id: string;
  slug: string;
  name: string;
  country: "DE" | "CH";
  contract: "pilot" | "lizenz" | "demo";
  status: "in_vorbereitung" | "aktiv" | "gesperrt";
  pilotEndsAt: string | null;
  members: number;
  orgName: string | null;
  websiteUrl: string | null;
  websiteLabel: string;
  logoUrl: string | null;
  coverUrl: string | null;
};

const STATUS_LABEL = { in_vorbereitung: "in Vorbereitung", aktiv: "aktiv", gesperrt: "gesperrt" } as const;
const CONTRACT_LABEL = { pilot: "Pilot", lizenz: "Lizenz", demo: "Demo" } as const;

function formatDate(iso: string | null): string {
  if (!iso) return "–";
  const [y, m, d] = iso.slice(0, 10).split("-");
  return `${d}.${m}.${y}`;
}

type Open = null | { kind: "neu" } | { kind: "klon" | "branding" | "status"; network: AdminNetwork };

/** Superadmin «Netzwerke» (UB05 2.8–2.10): Tabelle (unter 680 px Kartenliste), «Neue Stadt anlegen», Klonen, Branding, Status. */
export function NetworksAdmin({ networks }: { networks: AdminNetwork[] }) {
  const [open, setOpen] = useState<Open>(null);
  const [notice, setNotice] = useState<string | null>(null);
  const router = useRouter();
  const close = () => setOpen(null);
  const done = (message?: string) => {
    setOpen(null);
    if (message) setNotice(message);
    router.refresh();
  };

  const columns: Column<AdminNetwork>[] = [
    {
      key: "name",
      header: "Stadt",
      cell: (n) => <span className="font-semibold">{n.name}</span>,
    },
    // Umbruch nur an sinnvollen Stellen (nach «/» bzw. nach dem Kürzel), nicht mitten im Wort
    {
      key: "adresse",
      header: "Adresse",
      cell: (n) => (
        <span className="font-mono">
          app.urbown.com/
          <wbr />
          {n.slug}
        </span>
      ),
    },
    {
      key: "kurz",
      header: "Kurzadresse",
      cell: (n) => (
        <span className="font-mono">
          {n.slug}.<wbr />
          urbown.com
        </span>
      ),
    },
    { key: "land", header: "Land", cell: (n) => n.country },
    { key: "vertrag", header: "Vertrag", cell: (n) => CONTRACT_LABEL[n.contract] },
    {
      key: "status",
      header: "Status",
      cell: (n) => <Badge variant={n.status === "aktiv" ? "solid" : "outline"}>{STATUS_LABEL[n.status]}</Badge>,
    },
    { key: "pilot", header: "Pilot-Ende", cell: (n) => <span className="num">{formatDate(n.pilotEndsAt)}</span> },
    { key: "mitglieder", header: "Mitglieder", numeric: true, cell: (n) => n.members },
  ];

  return (
    <div className="flex flex-col gap-4">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <p className="text-ink-2">{networks.length === 1 ? "1 Netzwerk" : `${networks.length} Netzwerke`}</p>
        <Button icon="plus" onClick={() => setOpen({ kind: "neu" })} aria-haspopup="dialog" className="w-full sm:w-auto">
          Neue Stadt anlegen
        </Button>
      </div>
      <div role="status" className="empty:hidden">
        {notice ? <p className="rounded-md border-[1.5px] border-ink bg-white px-4 py-3 font-medium">{notice}</p> : null}
      </div>
      <div className="rounded-md border border-line bg-white px-4 py-2">
        <Table
          label="Netzwerke"
          columns={columns}
          rows={networks}
          rowKey={(n) => n.id}
          mobile="cards"
          actions={(n) => (
            // umbrechen statt die Tabelle zu verbreitern (sonst seitliches Scrollen und abgeschnittene Spalte bei 1280 px)
            <div className="flex flex-wrap items-center gap-x-1 gap-y-1">
              <Link href={`/${n.slug}`} className={cn(buttonVariants({ variant: "secondary", size: "sm" }))} aria-label={`${n.name} betreten`}>
                Betreten
              </Link>
              <Button variant="link" size="sm" aria-haspopup="dialog" aria-label={`Logo & Website ${n.name}`} onClick={() => setOpen({ kind: "branding", network: n })}>
                Logo &amp; Website
              </Button>
              <Button variant="link" size="sm" aria-haspopup="dialog" aria-label={`${n.name} klonen`} onClick={() => setOpen({ kind: "klon", network: n })}>
                Klonen
              </Button>
              <Button variant="link" size="sm" aria-haspopup="dialog" aria-label={`Status ändern: ${n.name}`} onClick={() => setOpen({ kind: "status", network: n })}>
                Status ändern
              </Button>
            </div>
          )}
        />
      </div>

      {open?.kind === "neu" ? <NewNetworkDialog onClose={close} onDone={done} /> : null}
      {open?.kind === "klon" ? <CloneDialog network={open.network} onClose={close} onDone={done} /> : null}
      {open?.kind === "branding" ? <BrandingDialog network={open.network} onClose={close} onDone={done} /> : null}
      {open?.kind === "status" ? <StatusDialog network={open.network} onClose={close} onDone={done} /> : null}
    </div>
  );
}

type DialogProps = { onClose: () => void; onDone: (message?: string) => void };

/** Fehler am Feld aus dem Aktionszustand */
function err(state: ActionState, field: string): string | undefined {
  return state.errors?.[field];
}

function aria(id: string, error?: string, hint = false) {
  return { "aria-invalid": error ? (true as const) : undefined, "aria-describedby": describedBy(id, { error: Boolean(error), hint }) };
}

function useDone(state: ActionState, onDone: (message?: string) => void) {
  useEffect(() => {
    if (state.ok) onDone(state.message);
  }, [state.ok, state.nonce, state.message, onDone]);
}

/** Kürzel mit Vorschlag und Live-Prüfung (UB05 2.8) */
function SlugField({ source, error, idPrefix }: { source: string; error?: string; idPrefix: string }) {
  const [slug, setSlug] = useState("");
  const [touched, setTouched] = useState(false);
  const [check, setCheck] = useState<string>("");
  const value = touched ? slug : networkSlug(source);
  const id = `${idPrefix}-slug`;

  useEffect(() => {
    if (value.length < 3) return;
    const t = setTimeout(async () => setCheck(await checkSlugAction(value)), 300);
    return () => clearTimeout(t);
  }, [value]);

  const live =
    value.length < 3
      ? undefined
      : check === "vergeben"
        ? "Dieses Kürzel ist schon vergeben."
        : check === "reserviert"
          ? "Dieses Kürzel ist reserviert."
          : check === "ungueltig"
            ? "Kürzel: 3–40 Zeichen, nur a–z, 0–9 und einzelne Bindestriche."
            : undefined;
  const shownError = error ?? live;

  return (
    <Field id={id} label="Kürzel" hint={value ? `app.urbown.com/${value} · Kurzadresse ${value}.urbown.com` : "Wird aus der Stadt vorgeschlagen."} error={shownError}>
      <Input
        id={id}
        name="slug"
        required
        maxLength={40}
        autoComplete="off"
        spellCheck={false}
        value={value}
        onChange={(e) => {
          // leeres Feld = wieder Vorschlag aus der Stadt
          setTouched(e.target.value !== "");
          setSlug(e.target.value.toLowerCase());
        }}
        className="font-mono"
        {...aria(id, shownError, true)}
      />
    </Field>
  );
}

function FormFooter({ onClose, pending, label, pendingLabel, formId }: { onClose: () => void; pending: boolean; label: string; pendingLabel: string; formId: string }) {
  return (
    <>
      <Button variant="secondary" onClick={onClose} className="w-full md:w-auto">
        Abbrechen
      </Button>
      <Button type="submit" form={formId} loading={pending} loadingText={pendingLabel} className="w-full md:w-auto">
        {label}
      </Button>
    </>
  );
}

function FormMessage({ state }: { state: ActionState }) {
  return (
    <div role="alert" className="empty:hidden">
      {!state.ok && state.message ? <p className="border-2 border-ink p-3 font-medium">{state.message}</p> : null}
    </div>
  );
}

function NewNetworkDialog({ onClose, onDone }: DialogProps) {
  const [state, action, pending] = useActionState(createNetworkAction, {} as ActionState);
  const [city, setCity] = useState("");
  const [country, setCountry] = useState<"DE" | "CH">("DE");
  const [contract, setContract] = useState("pilot");
  useDone(state, onDone);
  const formId = "neue-stadt";
  return (
    <Dialog open onClose={onClose} title="Neue Stadt anlegen" wide dirty={city !== ""} footer={<FormFooter onClose={onClose} pending={pending} label="Anlegen" pendingLabel="Wird angelegt …" formId={formId} />}>
      <form id={formId} action={action} noValidate className="grid grid-cols-1 gap-3.5 md:grid-cols-2">
        <FormMessage state={state} />
        <Field id="nn-name" label="Stadt" error={err(state, "name")} className="md:col-span-2">
          <Input id="nn-name" name="name" required maxLength={80} placeholder="z. B. Heidelberg" value={city} onChange={(e) => setCity(e.target.value)} {...aria("nn-name", err(state, "name"))} />
        </Field>
        <div className="md:col-span-2">
          <SlugField source={city} error={err(state, "slug")} idPrefix="nn" />
        </div>
        <Field id="nn-country" label="Land" error={err(state, "country")}>
          <Select id="nn-country" name="country" value={country} onChange={(e) => setCountry(e.target.value as "DE" | "CH")}>
            <option value="DE">Deutschland (EUR)</option>
            <option value="CH">Schweiz (CHF)</option>
          </Select>
        </Field>
        <Field id="nn-contract" label="Vertrag" error={err(state, "contract")}>
          <Select id="nn-contract" name="contract" value={contract} onChange={(e) => setContract(e.target.value)}>
            <option value="pilot">Pilot</option>
            <option value="lizenz">Lizenz</option>
          </Select>
        </Field>
        <Field id="nn-email" label="E-Mail Stadt-Admin" error={err(state, "adminEmail")} className="md:col-span-2">
          <Input id="nn-email" name="adminEmail" type="email" required maxLength={200} autoComplete="off" {...aria("nn-email", err(state, "adminEmail"))} />
        </Field>
        <div className="md:col-span-2">
          <Checkbox key={contract} name="pilot" defaultChecked={contract === "pilot"} label="Pilot: 6 Monate kostenlos, danach Angebot" />
        </div>
        <Disclosure className="md:col-span-2">
          <div className="grid grid-cols-1 gap-3.5 pt-2 md:grid-cols-2">
            <Field id="nn-currency" label="Währung" optional>
              <Select id="nn-currency" name="currency" key={country} defaultValue={country === "CH" ? "CHF" : "EUR"}>
                <option value="EUR">EUR</option>
                <option value="CHF">CHF</option>
              </Select>
            </Field>
            <Field id="nn-year" label="Seit (Jahr)" optional error={err(state, "startedYear")}>
              <Input id="nn-year" name="startedYear" inputMode="numeric" maxLength={4} placeholder="z. B. 2026" {...aria("nn-year", err(state, "startedYear"))} />
            </Field>
            <Field id="nn-org" label="Name der Organisation" optional className="md:col-span-2">
              <Input id="nn-org" name="orgName" maxLength={160} placeholder="z. B. Stadt Heidelberg, Amt für Wirtschaftsförderung" />
            </Field>
          </div>
        </Disclosure>
        <p className="text-sm text-ink-2 md:col-span-2">
          Das Netzwerk startet «in Vorbereitung». Die Person erhält ein Konto ohne Passwort; eine E-Mail geht noch nicht raus.
        </p>
      </form>
    </Dialog>
  );
}

function CloneDialog({ network, onClose, onDone }: DialogProps & { network: AdminNetwork }) {
  const [state, action, pending] = useActionState(cloneNetworkAction, {} as ActionState);
  const [name, setName] = useState("");
  useDone(state, onDone);
  const formId = "netzwerk-klonen";
  return (
    <Dialog open onClose={onClose} title="Netzwerk klonen" dirty={name !== ""} footer={<FormFooter onClose={onClose} pending={pending} label="Klonen" pendingLabel="Wird geklont …" formId={formId} />}>
      <form id={formId} action={action} noValidate className="flex flex-col gap-3.5">
        <FormMessage state={state} />
        <p>
          Kopiert Aufbau, Einstellungen und Kategorien von <span className="font-mono">app.urbown.com/{network.slug}</span>. Personendaten werden nicht kopiert.
        </p>
        <input type="hidden" name="sourceId" value={network.id} />
        <Field id="kl-name" label="Name" error={err(state, "name")}>
          <Input id="kl-name" name="name" required maxLength={80} value={name} onChange={(e) => setName(e.target.value)} placeholder="z. B. Demo" {...aria("kl-name", err(state, "name"))} />
        </Field>
        <SlugField source={name} error={err(state, "slug")} idPrefix="kl" />
        <Field id="kl-contract" label="Vertrag" error={err(state, "contract")}>
          <Select id="kl-contract" name="contract" key={networkSlug(name) === "demo" ? "demo" : "x"} defaultValue={networkSlug(name) === "demo" ? "demo" : "pilot"}>
            <option value="pilot">Pilot</option>
            <option value="lizenz">Lizenz</option>
            <option value="demo">Demo</option>
          </Select>
        </Field>
        <Checkbox name="withBranding" label="Logo und Website übernehmen" />
      </form>
    </Dialog>
  );
}

function BrandingDialog({ network, onClose, onDone }: DialogProps & { network: AdminNetwork }) {
  const [state, action, pending] = useActionState(saveBrandingAction, {} as ActionState);
  const [dirty, setDirty] = useState(false);
  useDone(state, onDone);
  const formId = "logo-website";
  return (
    <Dialog
      open
      onClose={onClose}
      title={`Logo & Website · ${network.name}`}
      wide
      dirty={dirty}
      footer={<FormFooter onClose={onClose} pending={pending} label="Speichern" pendingLabel="Wird gespeichert …" formId={formId} />}
    >
      <form id={formId} action={action} noValidate onChange={() => setDirty(true)} className="grid grid-cols-1 gap-3.5 md:grid-cols-2">
        <FormMessage state={state} />
        <input type="hidden" name="networkId" value={network.id} />
        <Field id="br-org" label="Name von Netzwerk, Verein oder Organisation" optional className="md:col-span-2">
          <Input id="br-org" name="orgName" maxLength={160} defaultValue={network.orgName ?? ""} placeholder="z. B. Innenstadt Mannheim e. V." />
        </Field>
        <div className="md:col-span-2">
          <FileDrop
            id="br-logo"
            name="logo"
            label="Logo (optional)"
            hint="PNG, JPG oder WebP, max. 1,5 MB."
            accept="image/png,image/jpeg,image/webp"
            currentUrl={network.logoUrl}
            currentAlt={`Aktuelles Logo ${network.name}`}
            error={err(state, "logo")}
            removeName="logoRemove"
            removeLabel="Logo entfernen"
          />
        </div>
        <Field id="br-web" label="Website" optional error={err(state, "website")} hint="https:// wird ergänzt.">
          <Input id="br-web" name="website" type="url" inputMode="url" maxLength={500} defaultValue={network.websiteUrl ?? ""} placeholder="https://" {...aria("br-web", err(state, "website"), true)} />
        </Field>
        <Field id="br-label" label="Text auf dem Button" error={err(state, "websiteLabel")} hint="Höchstens 30 Zeichen.">
          <Input id="br-label" name="websiteLabel" maxLength={30} defaultValue={network.websiteLabel} {...aria("br-label", err(state, "websiteLabel"), true)} />
        </Field>
        <div className="md:col-span-2">
          <FileDrop
            id="br-cover"
            name="cover"
            label="Titelbild (optional)"
            hint="JPG oder WebP, max. 5 MB."
            accept="image/jpeg,image/webp"
            currentUrl={network.coverUrl}
            currentAlt={`Aktuelles Titelbild ${network.name}`}
            error={err(state, "cover")}
            removeName="coverRemove"
            removeLabel="Titelbild entfernen"
          />
        </div>
        <p className="text-sm text-ink-2 md:col-span-2">Logo und Button erscheinen oben im Dashboard aller Mitglieder dieses Netzwerks.</p>
      </form>
    </Dialog>
  );
}

const STATUS_TEXT: Record<AdminNetwork["status"], ReactNode> = {
  in_vorbereitung: "Nur Admins des Netzwerks haben Zugang (Netzwerk einrichten).",
  aktiv: "Mitglieder haben Zugang. Das Kürzel ist danach nicht mehr änderbar.",
  gesperrt: "Niemand ausser urbown.com hat Zugang.",
};

function StatusDialog({ network, onClose, onDone }: DialogProps & { network: AdminNetwork }) {
  const [value, setValue] = useState<AdminNetwork["status"]>(network.status);
  const [message, setMessage] = useState<string | null>(null);
  const [pending, start] = useTransition();
  const changed = value !== network.status;
  return (
    <Dialog
      open
      onClose={onClose}
      title={`Status von ${network.name} ändern?`}
      role="alertdialog"
      footer={
        <>
          <Button variant="secondary" onClick={onClose} data-autofocus className="w-full md:w-auto">
            Abbrechen
          </Button>
          <Button
            disabled={!changed}
            loading={pending}
            loadingText="Wird gespeichert …"
            onClick={() =>
              start(async () => {
                const res = await setStatusAction(network.id, value);
                if (res.ok) onDone(`Status von ${network.name}: ${STATUS_LABEL[value]}.`);
                else setMessage(res.message ?? "Das hat leider nicht geklappt.");
              })
            }
            className="w-full md:w-auto"
          >
            Status speichern
          </Button>
        </>
      }
    >
      <fieldset className="flex flex-col gap-1">
        <legend className="mb-1 text-sm font-semibold">Neuer Status</legend>
        {(Object.keys(STATUS_LABEL) as AdminNetwork["status"][]).map((st) => (
          <Radio
            key={st}
            name="status"
            value={st}
            checked={value === st}
            onChange={() => setValue(st)}
            label={STATUS_LABEL[st]}
            description={STATUS_TEXT[st]}
          />
        ))}
      </fieldset>
      <div role="alert" className="empty:hidden">
        {message ? <p className="border-2 border-ink p-3 font-medium">{message}</p> : null}
      </div>
    </Dialog>
  );
}
