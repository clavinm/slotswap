import type { Metadata } from "next";
import "@fontsource-variable/geist";
import "./globals.css";
import "./marketplace.css";
import "./product.css";
import "./dropx.css";
import { selectedArea } from "@/features/location/preference";
import { AreaProvider } from "@/features/location/picker";
import "./location.css";
import { Frame } from "@/components/header";
export const metadata: Metadata = {
  title: {
    default: "SlotSwap | Last-minute openings near you",
    template: "%s | SlotSwap",
  },
  description:
    "Discover discounted openings at local courts, salons and gaming centres.",
};
export default async function RootLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    <html lang="en-IN" suppressHydrationWarning>
      <body>
        <AreaProvider value={await selectedArea()}>
          <Frame>{children}</Frame>
        </AreaProvider>
      </body>
    </html>
  );
}
