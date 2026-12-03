"use client";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { ThemeProvider, useTheme } from "next-themes";
import {
  ArrowLeftRight,
  Compass,
  LayoutGrid,
  MapPin,
  Moon,
  Sun,
} from "lucide-react";
import type { ReactNode } from "react";
import { Button } from "@/components/ui/button";

function ThemeSwitch() {
  const { resolvedTheme, setTheme } = useTheme();
  return (
    <Button
      variant="ghost"
      size="icon"
      aria-label="Toggle light or dark theme"
      onClick={() => setTheme(resolvedTheme === "dark" ? "light" : "dark")}
    >
      <Moon className="dark:hidden" />
      <Sun className="hidden dark:block" />
    </Button>
  );
}
export function Frame({ children }: { children: ReactNode }) {
  const path = usePathname();
  const workspace = path.startsWith("/workspace");
  const marketplace = path.startsWith("/marketplace");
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
      <header>
        <div className="bar">
          <Link className="wordmark" href="/">
            <span className="logomark">
              <ArrowLeftRight />
            </span>
            SlotSwap
          </Link>
          <nav className="main-nav" aria-label="Primary">
            <Link aria-current={path === "/" ? "page" : undefined} href="/">
              Explore
            </Link>
            <Link
              href="/marketplace"
              aria-current={marketplace ? "page" : undefined}
            >
              Marketplace
            </Link>
            <Link
              aria-current={workspace ? "page" : undefined}
              href="/workspace"
            >
              Workspaces
            </Link>
          </nav>
          <div className="tools">
            <span className="place">
              <MapPin size={16} /> Mangaluru
            </span>
            <ThemeSwitch />
          </div>
        </div>
      </header>
      {children}
      <nav className="mobile-nav" aria-label="Mobile">
        <Link href="/" aria-current={path === "/" ? "page" : undefined}>
          <Compass />
          Explore
        </Link>
        <Link
          href="/marketplace"
          aria-current={marketplace ? "page" : undefined}
        >
          <MapPin />
          Marketplace
        </Link>
        <Link href="/workspace" aria-current={workspace ? "page" : undefined}>
          <LayoutGrid />
          Workspaces
        </Link>
      </nav>
    </ThemeProvider>
  );
}
