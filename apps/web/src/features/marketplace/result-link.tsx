"use client";

import Link from "next/link";
import { trackSearchEvent } from "./submit-search";

export function ResultLink({
  href,
  business,
  track,
}: {
  href: string;
  business: string;
  track: boolean;
}) {
  return (
    <Link
      href={href}
      aria-label={"View slot at " + business}
      onClick={() => {
        if (track)
          trackSearchEvent(
            "resultOpened",
            new URL(href, location.origin).searchParams.get("slot") ??
              undefined,
          );
      }}
    >
      {business}
    </Link>
  );
}
