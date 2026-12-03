"use client";
import Link from "next/link";
import { Button } from "@/components/ui/button";
export default function ErrorState({ reset }: { reset: () => void }) {
  return (
    <main id="main" className="wrap market">
      <h1>Appointments couldn’t load</h1>
      <p role="alert">The marketplace is temporarily unavailable.</p>
      <Button onClick={reset}>Try again</Button>{" "}
      <Link href="/">Back to home</Link>
    </main>
  );
}
