"use client";
import { useRouter } from "next/navigation";
import { useState } from "react";
import { Button } from "@/components/ui/button";
export function SignOut() {
  const router = useRouter();
  const [error, setError] = useState(false);
  return (
    <>
      <Button
        variant="outline"
        onClick={async () => {
          try {
            const res = await fetch("/api/auth/sign-out", {
              method: "POST",
              headers: { "Content-Type": "application/json" },
              body: "{}",
            });
            if (res.ok) {
              router.replace("/sign-in");
              router.refresh();
              return;
            }
          } catch {
            /* Render a retryable failure. */
          }
          setError(true);
        }}
      >
        Sign out
      </Button>
      {error && <span role="alert">Could not sign out. Try again.</span>}
    </>
  );
}
