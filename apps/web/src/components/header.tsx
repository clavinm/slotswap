"use client";
import Link from "next/link";
import { SignOut } from "./sign-out";
import { VoiceSearch } from "@/features/marketplace/voice-search";
import { prepareSearch } from "@/features/marketplace/submit-search";
import { usePathname, useRouter, useSearchParams } from "next/navigation";
import { ThemeProvider, useTheme } from "next-themes";
import { motion, useReducedMotion } from "framer-motion";
import { useSurfaceMotion } from "./ui/surface-motion";
import { DropdownMenu } from "radix-ui";
import {
  Zap,
  Compass,
  Search,
  Heart,
  Bell,
  UserRound,
  Ticket,
  Menu,
  LayoutDashboard,
  SunMoon,
  X,
} from "lucide-react";
import {
  useCallback,
  useEffect,
  useId,
  useRef,
  useState,
  Suspense,
  useSyncExternalStore,
  type ReactNode,
} from "react";
import { customerHref, isCustomerSection } from "@/lib/customer-sections";
import { AreaPicker } from "@/features/location/picker";
export function Wordmark({ signature = false }: { signature?: boolean } = {}) {
  return (
    <Link
      href="/"
      className={signature ? "wordmark brand-signature" : "wordmark"}
      aria-label={signature ? "Back to SlotSwap home" : "SlotSwap home"}
    >
      <span className="logomark">
        <Zap aria-hidden fill="currentColor" size={18} />
      </span>
      slotswap
      <span className="brand-period" aria-hidden>
        .
      </span>
    </Link>
  );
}
function UserMenu() {
  const animation = useSurfaceMotion();
  const { resolvedTheme, setTheme } = useTheme();
  const [open, setOpen] = useState(false);
  const [signedIn, setSignedIn] = useState<boolean | null>(null);
  useEffect(() => {
    if (!open) return;
    const controller = new AbortController();
    async function checkSession() {
      try {
        const response = await fetch("/api/auth/get-session", {
          cache: "no-store",
          signal: controller.signal,
        });
        if (response.ok) {
          const session = await response.json();
          if (!controller.signal.aborted) setSignedIn(Boolean(session?.user));
        }
      } catch {
        /* The rest of the menu remains available offline. */
      }
    }
    void checkSession();
    return () => controller.abort();
  }, [open]);
  return (
    <DropdownMenu.Root modal={false} open={open} onOpenChange={setOpen}>
      <DropdownMenu.Trigger
        className="account-trigger"
        aria-label="Account menu"
      >
        <Menu size={16} />
        <UserRound size={19} />
      </DropdownMenu.Trigger>
      <DropdownMenu.Portal>
        <DropdownMenu.Content
          asChild
          align="end"
          className="choice-panel header-menu"
          sideOffset={8}
          collisionPadding={10}
        >
          <motion.div {...animation}>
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
              <Link href={customerHref()}>
                <Ticket size={16} />
                My bookings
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
            {signedIn !== null && (
              <DropdownMenu.Separator className="account-menu-divider" />
            )}
            {signedIn === true && <SignOut menu />}
            {signedIn === false && (
              <DropdownMenu.Item asChild>
                <Link href="/sign-in">
                  <UserRound size={16} aria-hidden />
                  Sign in
                </Link>
              </DropdownMenu.Item>
            )}
          </motion.div>
        </DropdownMenu.Content>
      </DropdownMenu.Portal>
    </DropdownMenu.Root>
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

function SiteHeader({ path }: { path: string }) {
  const [searchOpen, setSearchOpen] = useState(false);
  const [initialQuery, setInitialQuery] = useState("");
  const searchToggle = useRef<HTMLButtonElement>(null);
  const searchInput = useRef<HTMLInputElement>(null);
  const focusSearchInput = useCallback((input: HTMLInputElement | null) => {
    searchInput.current = input;
    input?.focus({ preventScroll: true });
  }, []);
  const searchTimer = useRef<ReturnType<typeof setTimeout> | undefined>(
    undefined,
  );
  const composing = useRef(false);
  const searchId = useId();
  const router = useRouter();
  const reduced = useReducedMotion();

  useEffect(() => () => clearTimeout(searchTimer.current), []);

  function search(value: string) {
    clearTimeout(searchTimer.current);
    const query = value.trim();
    const onMarketplace = window.location.pathname === "/marketplace";
    if (!query && !onMarketplace) return;
    const params = new URLSearchParams(
      onMarketplace ? window.location.search : "",
    );
    if (query) params.set("q", query);
    else params.delete("q");
    params.delete("page");
    const href = "/marketplace" + (params.size ? "?" + params : "");
    if (onMarketplace) router.replace(href, { scroll: false });
    else router.push(href);
  }

  function scheduleSearch(value: string) {
    clearTimeout(searchTimer.current);
    const origin = window.location.pathname;
    searchTimer.current = setTimeout(() => {
      const current = window.location.pathname;
      if (current === origin || current === "/marketplace") search(value);
    }, 300);
  }

  function closeSearch() {
    clearTimeout(searchTimer.current);
    composing.current = false;
    setSearchOpen(false);
    searchToggle.current?.focus();
  }

  function toggleSearch() {
    if (searchOpen) {
      closeSearch();
      return;
    }
    setInitialQuery(
      path === "/marketplace"
        ? (new URLSearchParams(window.location.search).get("q") ?? "")
        : "",
    );
    setSearchOpen(true);
  }

  const operator =
    path.startsWith("/workspace/admin") ||
    path.startsWith("/workspace/owner") ||
    path.startsWith("/workspace/promotions");
  return (
    <header className={"site-header" + (operator ? " operator-header" : "")}>
      <div className="bar">
        <Wordmark />
        {operator && (
          <span className="workspace-type">
            {path.includes("/admin")
              ? "Platform administration"
              : path.includes("/promotions")
                ? "Promotion management"
                : "Business workspace"}
          </span>
        )}
        <Suspense>
          <AreaPicker />
        </Suspense>
        <nav className="main-nav" aria-label="Primary">
          <Link
            href="/marketplace"
            aria-current={path === "/marketplace" ? "page" : undefined}
          >
            Explore
          </Link>
          {operator ? (
            <Link href="/workspace">Workspace</Link>
          ) : (
            <Link href="/#categories">Categories</Link>
          )}
          {!operator && (
            <Link
              className="partner-nav-link"
              href="/workspace/customer?section=partner"
            >
              Become a partner
            </Link>
          )}
        </nav>
        <div className="tools">
          {searchOpen && (
            <motion.form
              id={searchId}
              className="header-search"
              role="search"
              aria-label="Marketplace"
              initial={reduced ? false : { opacity: 0, x: 6 }}
              animate={{ opacity: 1, x: 0 }}
              transition={{ duration: reduced ? 0 : 0.16 }}
              onSubmit={(event) => {
                event.preventDefault();
                if (!composing.current && searchInput.current)
                  search(searchInput.current.value);
              }}
              onKeyDown={(event) => {
                if (event.key === "Escape" && !event.nativeEvent.isComposing) {
                  event.preventDefault();
                  closeSearch();
                }
              }}
            >
              <label className="quick-query">
                <Search size={17} aria-hidden />
                <input
                  ref={focusSearchInput}
                  type="search"
                  name="q"
                  aria-label="Search marketplace"
                  placeholder="Find a venue"
                  defaultValue={initialQuery}
                  maxLength={100}
                  autoComplete="off"
                  onChange={(event) => {
                    if (!composing.current)
                      scheduleSearch(event.currentTarget.value);
                  }}
                  onCompositionStart={() => {
                    composing.current = true;
                    clearTimeout(searchTimer.current);
                  }}
                  onCompositionEnd={(event) => {
                    composing.current = false;
                    scheduleSearch(event.currentTarget.value);
                  }}
                />
              </label>
              <VoiceSearch
                onSearch={(q) => {
                  clearTimeout(searchTimer.current);
                  if (searchInput.current) searchInput.current.value = q;
                  void prepareSearch(q, "voice").then(() => search(q));
                }}
              />
            </motion.form>
          )}
          <button
            ref={searchToggle}
            className="head-icon header-search-toggle"
            type="button"
            aria-label={searchOpen ? "Close search" : "Search marketplace"}
            aria-expanded={searchOpen}
            aria-controls={searchOpen ? searchId : undefined}
            onClick={toggleSearch}
          >
            {searchOpen ? (
              <X size={19} aria-hidden />
            ) : (
              <Search size={19} aria-hidden />
            )}
          </button>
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
  );
}

export function Frame({ children }: { children: ReactNode }) {
  const path = usePathname();
  const reduced = useReducedMotion();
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
      <div className="site-frame">
        <div className="frame-content">
          <SiteHeader path={path} />
          <motion.div
            key={path}
            initial={reduced ? false : { opacity: 0.92 }}
            animate={{ opacity: 1 }}
            transition={{ duration: reduced ? 0 : 0.18 }}
          >
            {children}
          </motion.div>
          <footer className="signature-footer">
            <Wordmark signature />
            <Link href="/credits" className="footer-credits">
              Credits
            </Link>
          </footer>
        </div>
      </div>
      <Suspense>
        <MobileNav fragment={fragment} />
      </Suspense>
    </ThemeProvider>
  );
}
