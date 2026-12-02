import { Icon } from "@/components/ui/icons";
import { cn } from "@/lib/cn";

/** Abmelden als POST (UB05 2.3) im Aussehen eines Navigationseintrags. */
export function LogoutForm({ className }: { className?: string }) {
  return (
    <form action="/abmelden" method="post">
      <button
        type="submit"
        className={cn(
          "flex min-h-11 w-full cursor-pointer items-center gap-2.5 rounded-md px-2.5 text-left font-medium text-ink-2 transition-colors duration-150 hover:bg-muted hover:text-ink",
          className,
        )}
      >
        <Icon name="logout" size={18} />
        Abmelden
      </button>
    </form>
  );
}
