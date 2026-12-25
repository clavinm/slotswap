"use client";
import { useState } from "react";
import { Button } from "@/components/ui/button";
import { DropdownMenu } from "radix-ui";
import { LogOut } from "lucide-react";

export function SignOut({ menu = false }: { menu?: boolean }) {
  const [pending, setPending] = useState(false);
  const [error, setError] = useState(false);
  async function logout() {
    if (pending) return;
    setPending(true);
    setError(false);
    try {
      const res = await fetch("/api/auth/sign-out", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: "{}",
      });
      if (!res.ok) throw new Error();
      window.location.replace("/sign-in");
    } catch {
      setError(true);
      setPending(false);
    }
  }
  return (
    <>
      {menu ? (
        <DropdownMenu.Item
          disabled={pending}
          onSelect={(event) => {
            event.preventDefault();
            void logout();
          }}
        >
          <LogOut size={16} aria-hidden />
          {pending ? "Logging out…" : "Log out"}
        </DropdownMenu.Item>
      ) : (
        <Button variant="outline" disabled={pending} onClick={logout}>
          {pending ? "Signing out…" : "Sign out"}
        </Button>
      )}
      {error && <span role="alert">Could not sign out. Try again.</span>}
    </>
  );
}
