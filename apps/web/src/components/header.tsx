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
  const workspace = usePathname().startsWith("/workspace/");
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
            <Link aria-current={!workspace ? "page" : undefined} href="/">
              Explore
            </Link>
            <Link
              aria-current={workspace ? "page" : undefined}
              href="/workspace/customer"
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
        <Link href="/" aria-current={!workspace ? "page" : undefined}>
          <Compass />
          Explore
        </Link>
        <Link
          href="/workspace/customer"
          aria-current={workspace ? "page" : undefined}
        >
          <LayoutGrid />
          Workspaces
        </Link>
      </nav>
    </ThemeProvider>
  );
}
