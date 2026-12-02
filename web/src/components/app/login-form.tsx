"use client";

import { useActionState, useEffect, useRef } from "react";
import { Button } from "@/components/ui/button";
import { Checkbox, Field, Input, describedBy } from "@/components/ui/form";
import { loginAction, type LoginState } from "@/app/(app)/app-intern/login-actions";

const INITIAL: LoginState = { step: "email" };

/**
 * Vorläufiger Login in zwei Schritten (UB02 8.17): E-Mail → Passwort. Je Schritt ein Feld und eine Hauptaktion,
 * «Andere E-Mail» als Zurück-Link, Statusmeldungen mit role="status". Wird in UB06 ersetzt.
 */
export function LoginForm({ next }: { next: string | null }) {
  const [state, action, pending] = useActionState(loginAction, INITIAL);
  const headingRef = useRef<HTMLHeadingElement>(null);
  const firstRender = useRef(true);

  // Nach jedem Schrittwechsel den Fokus auf die Überschrift setzen (Bildschirmleser hören den neuen Schritt)
  useEffect(() => {
    if (firstRender.current) {
      firstRender.current = false;
      return;
    }
    const field = document.getElementById(state.step === "passwort" ? "login-password" : "login-email");
    if (state.error && field) field.focus();
    else headingRef.current?.focus();
  }, [state.step, state.nonce, state.error]);

  const nextField = next ? <input type="hidden" name="next" value={next} /> : null;

  if (state.step === "passwort") {
    const err = state.error;
    return (
      <form action={action} className="flex flex-col gap-5" noValidate>
        <div className="flex flex-col gap-2">
          <span className="lbl">Anmelden</span>
          <h1 ref={headingRef} tabIndex={-1} className="text-h1-sm font-extrabold outline-none sm:text-4xl">
            Passwort eingeben
          </h1>
          <p className="font-mono text-sm break-all text-ink-2">{state.email}</p>
        </div>
        <input type="hidden" name="step" value="passwort" />
        <input type="hidden" name="email" value={state.email ?? ""} />
        {nextField}
        <Field id="login-password" label="Passwort" error={err}>
          <Input
            id="login-password"
            name="password"
            type="password"
            autoComplete="current-password"
            required
            aria-invalid={err ? true : undefined}
            aria-describedby={describedBy("login-password", { error: Boolean(err) })}
          />
        </Field>
        <Checkbox name="remember" label="Angemeldet bleiben" defaultChecked />
        <Button type="submit" loading={pending} loadingText="Wird angemeldet …" className="w-full">
          Anmelden
        </Button>
        <div className="flex flex-wrap gap-x-4">
          <Button type="submit" name="back" value="1" variant="link" formNoValidate className="px-0">
            Andere E-Mail
          </Button>
        </div>
      </form>
    );
  }

  const err = state.error;
  return (
    <form action={action} className="flex flex-col gap-5" noValidate>
      <div className="flex flex-col gap-2">
        <span className="lbl">Anmelden</span>
        <h1 ref={headingRef} tabIndex={-1} className="text-h1-sm font-extrabold outline-none sm:text-4xl">
          Willkommen
        </h1>
        <p className="text-ink-2">Ein Login für alle urbown-Netzwerke. Sie landen automatisch in Ihrem Netzwerk.</p>
      </div>
      <input type="hidden" name="step" value="email" />
      {nextField}
      <Field id="login-email" label="E-Mail" error={err}>
        <Input
          id="login-email"
          name="email"
          type="email"
          inputMode="email"
          autoComplete="username"
          required
          defaultValue={state.email}
          aria-invalid={err ? true : undefined}
          aria-describedby={describedBy("login-email", { error: Boolean(err) })}
        />
      </Field>
      <Button type="submit" loading={pending} loadingText="Weiter …" className="w-full">
        Weiter
      </Button>
      <p className="text-sm text-ink-2">Zugang nur auf Einladung. Noch kein Konto? Ein Mitglied oder das Innenstadtbüro kann Sie einladen.</p>
    </form>
  );
}
