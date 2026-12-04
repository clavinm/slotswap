import { Skeleton } from "@/components/ui/skeleton";
export default function Loading() {
  return (
    <main
      className="wrap py-12"
      id="main"
      tabIndex={-1}
      role="status"
      aria-label="Loading page"
    >
      <Skeleton className="mb-8 h-12 w-1/2" />
      <Skeleton className="h-56 w-full" />
    </main>
  );
}
