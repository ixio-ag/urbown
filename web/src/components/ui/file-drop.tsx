"use client";

import { useEffect, useRef, useState, type DragEvent } from "react";
import { cn } from "@/lib/cn";
import { Checkbox, FieldError } from "./form";
import { Icon } from "./icons";

type FileDropProps = {
  id: string;
  name: string;
  label: string;
  /** Erlaubte Typen und Grösse als Text, z. B. «PNG, JPG oder WebP, max. 1,5 MB». */
  hint: string;
  accept: string;
  /** Aktuelle Datei (Vorschau), z. B. das gespeicherte Logo. */
  currentUrl?: string | null;
  currentAlt?: string;
  error?: string;
  /** Feldname für «entfernen» (Wert 1), z. B. logoRemove. */
  removeName?: string;
  removeLabel?: string;
};

/**
 * Datei-Upload als Dropzone (UB02 8.2): gestrichelter Rahmen, upload-Icon, «Datei hierher ziehen oder auswählen»,
 * erlaubte Typen/Grösse darunter; Drag-over border-ink bg-muted. Natives <input type="file"> (per Tastatur bedienbar),
 * Vorschau der gewählten bzw. gespeicherten Datei, Fehler am Feld.
 */
export function FileDrop({ id, name, label, hint, accept, currentUrl, currentAlt = "", error, removeName, removeLabel }: FileDropProps) {
  const inputRef = useRef<HTMLInputElement>(null);
  const [over, setOver] = useState(false);
  const [preview, setPreview] = useState<string | null>(null);
  const [fileName, setFileName] = useState<string | null>(null);
  const [removed, setRemoved] = useState(false);

  useEffect(() => () => {
    if (preview) URL.revokeObjectURL(preview);
  }, [preview]);

  const pick = (files: FileList | null) => {
    const f = files?.[0];
    if (!f) return;
    setFileName(f.name);
    setRemoved(false);
    setPreview((old) => {
      if (old) URL.revokeObjectURL(old);
      return f.type.startsWith("image/") ? URL.createObjectURL(f) : null;
    });
  };

  const onDrop = (e: DragEvent<HTMLLabelElement>) => {
    e.preventDefault();
    setOver(false);
    if (!inputRef.current || !e.dataTransfer.files.length) return;
    const dt = new DataTransfer();
    dt.items.add(e.dataTransfer.files[0]);
    inputRef.current.files = dt.files;
    pick(dt.files);
  };

  const shown = preview ?? (removed ? null : currentUrl ?? null);
  const hintId = `${id}-hinweis`;
  const errorId = `${id}-fehler`;

  return (
    <div className="flex flex-col gap-1.5">
      <span id={`${id}-titel`} className="text-sm font-semibold">
        {label}
      </span>
      <div className="flex flex-col gap-3 sm:flex-row sm:items-stretch">
        <div className="grid size-20 shrink-0 place-items-center overflow-hidden rounded-md border border-line bg-white">
          {shown ? (
            // Vorschau einer lokal gewählten oder gespeicherten Bilddatei
            // eslint-disable-next-line @next/next/no-img-element
            <img src={shown} alt={preview ? "Vorschau der gewählten Datei" : currentAlt} className="max-h-full max-w-full object-contain" />
          ) : (
            <span className="lbl">Kein Bild</span>
          )}
        </div>
        <label
          htmlFor={id}
          onDragOver={(e) => {
            e.preventDefault();
            setOver(true);
          }}
          onDragLeave={() => setOver(false)}
          onDrop={onDrop}
          className={cn(
            "flex min-h-20 flex-1 cursor-pointer flex-col items-center justify-center gap-1 rounded-md border border-dashed border-field bg-white p-4 text-center",
            "has-[:focus-visible]:outline-2 has-[:focus-visible]:outline-ink",
            over && "border-ink bg-muted",
            error && "border-2 border-solid border-ink",
          )}
        >
          <Icon name="upload" size={20} />
          <span className="text-sm">{fileName ? `Gewählt: ${fileName}` : "Datei hierher ziehen oder auswählen"}</span>
          <input
            ref={inputRef}
            id={id}
            name={name}
            type="file"
            accept={accept}
            aria-labelledby={`${id}-titel`}
            aria-describedby={error ? `${hintId} ${errorId}` : hintId}
            aria-invalid={error ? true : undefined}
            onChange={(e) => pick(e.target.files)}
            className="sr-only"
          />
        </label>
      </div>
      <p id={hintId} className="text-sm text-ink-2">
        {hint}
      </p>
      {removeName && currentUrl && !preview ? (
        <Checkbox
          name={removeName}
          value="1"
          checked={removed}
          onChange={(e) => setRemoved(e.target.checked)}
          label={removeLabel ?? "Datei entfernen"}
        />
      ) : null}
      {error ? <FieldError id={errorId}>{error}</FieldError> : null}
    </div>
  );
}
