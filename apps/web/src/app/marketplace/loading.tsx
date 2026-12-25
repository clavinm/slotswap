import { MARKETPLACE_PAGE_SIZE } from "@/features/marketplace/query";
import { Skeleton } from "@/components/ui/skeleton";

export default function Loading() {
  return (
    <main className="wrap market" id="main" tabIndex={-1}>
      <p role="status" className="loading-label">
        Loading appointments…
      </p>
      <Skeleton className="mb-5 h-24 w-full" />
      <div className="offer-grid" aria-hidden="true">
        {Array.from({ length: MARKETPLACE_PAGE_SIZE }, (_, card) => (
          <div className="offer-card" key={card}>
            <Skeleton className="offer-media mb-3 w-full" />
            <Skeleton className="mb-2 h-8 w-3/4" />
            <Skeleton className="mb-6 h-4 w-1/2" />
            <Skeleton className="h-6 w-1/3" />
          </div>
        ))}
      </div>
    </main>
  );
}
