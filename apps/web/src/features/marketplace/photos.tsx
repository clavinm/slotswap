"use client";
import Image from "next/image";
import { useState } from "react";

const collections: Record<string, string[]> = {
  "Sports courts": ["tennis", "football", "clay-court"],
  Salons: ["salon-cut", "salon-wash"],
  "Gaming centres": ["gaming-desk", "gaming-keys"],
};
export function Photo({
  category,
  identity,
  src,
  alt,
  priority = false,
  sizes = "(max-width: 570px) 94vw, (max-width: 1024px) 45vw, 25vw",
}: {
  category: string;
  identity: string;
  src?: string | null;
  alt?: string;
  priority?: boolean;
  sizes?: string;
}) {
  const [failed, setFailed] = useState<string | null>(null);
  const photos = collections[category];
  const choice = Array.from(identity).reduce((n, c) => n + c.charCodeAt(0), 0);
  const remote = src?.startsWith("https://") && failed !== src ? src : null;
  if (!remote && !photos)
    return <div className="photo-fallback">Facility photo unavailable</div>;
  return (
    <Image
      fill
      src={remote || "/images/" + photos[choice % photos.length] + ".webp"}
      alt={
        remote
          ? alt || "Facility photograph"
          : category + " category photograph"
      }
      sizes={sizes}
      priority={priority}
      unoptimized={!!remote}
      onError={remote ? () => setFailed(remote) : undefined}
      referrerPolicy="no-referrer"
    />
  );
}
