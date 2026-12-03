import type { Metadata } from "next";
import "@fontsource-variable/dm-sans";
import "@fontsource/barlow-condensed/700.css";
import "./globals.css";
import "./marketplace.css";
import { Frame } from "@/components/header";
export const metadata: Metadata = {
  title: {
    default: "SlotSwap | Last-minute openings in Mangaluru",
    template: "%s | SlotSwap",
  },
  description:
    "Discover discounted openings at local courts, salons and gaming centres.",
};
export default function RootLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    <html lang="en-IN" suppressHydrationWarning>
      <body>
        <Frame>{children}</Frame>
      </body>
    </html>
  );
}
