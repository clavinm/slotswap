"use client";
import Link from "next/link";
import { Button } from "@/components/ui/button";
export default function ErrorState({ retry }: { retry: () => void }) {
  return (
    <main id="main" tabIndex={-1} className="wrap market">
      <div className="empty-filter">
        <h1>Appointments couldn’t load</h1>
        <p role="alert">
          The marketplace is temporarily unavailable. Try again to refresh the
          openings.
        </p>
        <Button onClick={retry}>Try again</Button>{" "}
        <Link href="/">Back to home</Link>
      </div>
    </main>
  );
}
