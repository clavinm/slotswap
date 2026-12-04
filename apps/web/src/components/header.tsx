"use client";
import Link from "next/link";
import { usePathname, useRouter, useSearchParams } from "next/navigation";
import { ThemeProvider, useTheme } from "next-themes";
import { DropdownMenu } from "radix-ui";
import {
  Zap,
  MapPin,
  ChevronDown,
  Check,
  Compass,
  Search,
  Heart,
  Bell,
  UserRound,
  Ticket,
  Menu,
  LayoutDashboard,
  SunMoon,
} from "lucide-react";
import {
  useEffect,
  Suspense,
  useSyncExternalStore,
  type ReactNode,
} from "react";
import { customerHref, isCustomerSection } from "@/lib/customer-sections";
import { places } from "@/features/marketplace/query";
import {
  Dialog,
  DialogContent,
  DialogTrigger,
  DialogTitle,
  DialogDescription,
} from "./ui/dialog";
export function Wordmark() {
  return (
    <Link href="/" className="wordmark" aria-label="SlotSwap home">
      <span className="logomark">
        <Zap fill="currentColor" size={18} />
      </span>
      slotswap
      <span className="brand-period" aria-hidden>
        .
      </span>
    </Link>
  );
}
function Location() {
  const params = useSearchParams();
  const current = params.get("location") || "Mangaluru";
  function locationHref(n: string) {
    const next = new URLSearchParams(params);
    for (const k of ["lat", "lng", "page"]) next.delete(k);
    next.set("location", n);
    next.set("sort", "distance");
    return "/marketplace?" + next;
  }
  return (
    <DropdownMenu.Root modal={false}>
      <DropdownMenu.Trigger className="location-trigger">
        <MapPin size={15} />
        {Object.hasOwn(places, current) ? current : "Custom location"}
        <ChevronDown size={13} />
      </DropdownMenu.Trigger>
      <DropdownMenu.Portal>
        <DropdownMenu.Content
          className="choice-panel header-menu"
          align="start"
          sideOffset={8}
          collisionPadding={10}
        >
          <DropdownMenu.Label className="choice-heading">
            Neighbourhood
          </DropdownMenu.Label>
          {Object.keys(places).map((n) => (
            <DropdownMenu.Item asChild key={n}>
              <Link
                href={locationHref(n)}
                aria-current={n === current ? "true" : undefined}
              >
                <MapPin size={16} aria-hidden />
                <span>{n}</span>
                {n === current && <Check size={16} aria-hidden />}
              </Link>
            </DropdownMenu.Item>
          ))}
        </DropdownMenu.Content>
      </DropdownMenu.Portal>
    </DropdownMenu.Root>
  );
}
function UserMenu() {
  const { resolvedTheme, setTheme } = useTheme();
  return (
    <DropdownMenu.Root modal={false}>
      <DropdownMenu.Trigger
        className="account-trigger"
        aria-label="Account menu"
      >
        <Menu size={16} />
        <UserRound size={19} />
      </DropdownMenu.Trigger>
      <DropdownMenu.Portal>
        <DropdownMenu.Content
          align="end"
          className="choice-panel header-menu"
          sideOffset={8}
          collisionPadding={10}
        >
          <DropdownMenu.Label className="choice-heading">
            Your account
          </DropdownMenu.Label>
          <DropdownMenu.Item asChild>
            <Link href="/workspace">
              <LayoutDashboard size={16} />
              Workspaces
            </Link>
          </DropdownMenu.Item>
          <DropdownMenu.Item asChild>
            <Link href="/workspace/customer?section=profile">
              <UserRound size={16} />
              Account settings
            </Link>
          </DropdownMenu.Item>
          <DropdownMenu.Item
            onSelect={() =>
              setTheme(resolvedTheme === "dark" ? "light" : "dark")
            }
            aria-label="Toggle light or dark theme"
          >
            <SunMoon size={16} />
            Switch theme
          </DropdownMenu.Item>
        </DropdownMenu.Content>
      </DropdownMenu.Portal>
    </DropdownMenu.Root>
  );
}
function SearchAccess() {
  return (
    <Dialog>
      <DialogTrigger className="head-icon" aria-label="Search marketplace">
        <Search size={19} />
      </DialogTrigger>
      <DialogContent>
        <DialogTitle>Find an appointment</DialogTitle>
        <DialogDescription>
          Search by business, service or neighbourhood.
        </DialogDescription>
        <form action="/marketplace" className="quick-search">
          <input
            name="q"
            aria-label="Search marketplace"
            placeholder="What would you like to book?"
            autoComplete="off"
          />
          <button>Search</button>
        </form>
      </DialogContent>
    </Dialog>
  );
}
function observeFragment(update: () => void) {
  window.addEventListener("hashchange", update);
  window.addEventListener("popstate", update);
  return () => {
    window.removeEventListener("hashchange", update);
    window.removeEventListener("popstate", update);
  };
}
function MobileNav({ fragment }: { fragment: string }) {
  const path = usePathname();
  const router = useRouter();
  const params = useSearchParams();
  const section = params.get("section");
  useEffect(() => {
    const oldSection = fragment.slice(1);
    if (path !== customerHref() || section || !isCustomerSection(oldSection))
      return;
    const inbox = oldSection === "notifications" ? params.get("inbox") : null;
    router.replace(
      customerHref(oldSection) +
        (inbox ? "&inbox=" + encodeURIComponent(inbox) : ""),
    );
  }, [fragment, params, path, router, section]);

  const onAccount = path === customerHref();
  const active = onAccount
    ? section === "saved"
      ? "Saved"
      : section === "profile" || section === "partner"
        ? "Profile"
        : section
          ? undefined
          : "Bookings"
    : path === "/" || path.startsWith("/marketplace")
      ? "Explore"
      : undefined;
  return (
    <nav className="mobile-nav" aria-label="Mobile">
      {(
        [
          [Compass, "Explore", "/marketplace"],
          [Heart, "Saved", customerHref("saved")],
          [Ticket, "Bookings", customerHref()],
          [UserRound, "Profile", customerHref("profile")],
        ] as const
      ).map(([Icon, label, url]) => (
        <Link
          key={label}
          href={url}
          aria-current={label === active ? "page" : undefined}
        >
          <Icon size={19} aria-hidden />
          {label}
        </Link>
      ))}
    </nav>
  );
}

export function Frame({ children }: { children: ReactNode }) {
  const path = usePathname();
  const fragment = useSyncExternalStore(
    observeFragment,
    () => window.location.hash,
    () => "",
  );
  useEffect(() => {
    if (fragment !== "#main") return;
    // A streamed route replaces the initially focusable loading landmark.
    let main = document.getElementById("main");
    const restore = () => {
      const next = document.getElementById("main");
      if (next && document.activeElement === document.body)
        next.focus({ preventScroll: true });
      main = next;
    };
    restore();
    const observer = new MutationObserver(() => {
      if (!main?.isConnected) restore();
    });
    observer.observe(document.body, { childList: true, subtree: true });
    return () => observer.disconnect();
  }, [fragment, path]);
  const operator =
    path.startsWith("/workspace/admin") || path.startsWith("/workspace/owner");
  return (
    <ThemeProvider
      attribute="class"
      defaultTheme="system"
      enableSystem
      disableTransitionOnChange
    >
      <a className="skip" href="#main">
        Skip to content
      </a>
      <header className={"site-header" + (operator ? " operator-header" : "")}>
        <div className="bar">
          <Wordmark />
          {operator ? (
            <span className="workspace-type">
              {path.includes("/admin")
                ? "Platform administration"
                : "Business workspace"}
            </span>
          ) : (
            <Suspense>
              <Location />
            </Suspense>
          )}
          <nav className="main-nav" aria-label="Primary">
            <Link
              href="/marketplace"
              aria-current={path === "/marketplace" ? "page" : undefined}
            >
              Explore
            </Link>
            <Link href="/#categories">Categories</Link>
            <Link
              className="partner-nav-link"
              href="/workspace/customer?section=partner"
            >
              Become a partner
            </Link>
          </nav>
          <div className="tools">
            <SearchAccess />
            <Link
              href="/workspace/customer?section=saved"
              className="head-icon desktop-tool"
              aria-label="Saved businesses"
            >
              <Heart size={18} />
            </Link>
            <Link
              href="/workspace/customer?section=notifications"
              className="head-icon"
              aria-label="Notifications"
            >
              <Bell size={18} />
            </Link>
            <UserMenu />
          </div>
        </div>
      </header>
      {children}
      <Suspense>
        <MobileNav fragment={fragment} />
      </Suspense>
    </ThemeProvider>
  );
}
