"use client";
import { useRouter } from "next/navigation";
import { useState, type FormEvent } from "react";
import { Input } from "@/components/ui/input";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";

export default function SignIn() {
  const router = useRouter();
  const [register, setRegister] = useState(false),
    [error, setError] = useState(""),
    [busy, setBusy] = useState(false);
  async function submit(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    if (busy) return;
    const values = Object.fromEntries(new FormData(e.currentTarget));
    setBusy(true);
    setError("");
    try {
      const res = await fetch(
        "/api/auth/" + (register ? "sign-up" : "sign-in") + "/email",
        {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify(values),
        },
      );
      if (!res.ok) {
        setError(
          res.status === 429
            ? "Too many attempts. Try again shortly."
            : register
              ? "Could not create your account. Check the details or sign in."
              : "Could not sign in. Check your email and password.",
        );
        return;
      }
      const back = new URLSearchParams(window.location.search).get("returnTo");
      // Resume only recognized internal routes.
      const listing =
        /^\/marketplace\/[a-f0-9-]{36}(?:\?(?:branch|slot)=[a-f0-9-]{36}(?:&slot=[a-f0-9-]{36})?)?$/i;
      router.replace(
        back &&
          (/^\/workspace\/customer(?:\?section=|#)(?:saved|partner|profile|notifications|waitlists)$/.test(
            back,
          ) ||
            listing.test(back) ||
            /^\/checkout\/[a-f0-9-]{36}$/i.test(back))
          ? back
          : "/workspace",
      );
      router.refresh();
    } catch {
      setError("Could not reach SlotSwap. Try again.");
    } finally {
      setBusy(false);
    }
  }
  return (
    <main className="wrap auth-layout" id="main" tabIndex={-1}>
      <aside className="auth-art">
        <p>Good things come last minute.</p>
      </aside>
      <Card className="auth-form gap-5 p-7">
        <h1 className="text-4xl!">{register ? "Create account" : "Sign in"}</h1>
        <form onSubmit={submit} className="grid gap-4">
          {register && (
            <label>
              Name
              <Input name="name" autoComplete="name" required maxLength={100} />
            </label>
          )}
          <label>
            Email
            <Input name="email" type="email" autoComplete="email" required />
          </label>
          <label>
            Password
            <Input
              name="password"
              type="password"
              autoComplete={register ? "new-password" : "current-password"}
              minLength={register ? 12 : undefined}
              maxLength={128}
              required
            />
          </label>
          {register && <small>Use at least 12 characters.</small>}
          {error && <p role="alert">{error}</p>}
          <Button disabled={busy}>
            {register ? "Create account" : "Sign in"}
          </Button>
        </form>
        <Button
          variant="outline"
          disabled={busy}
          onClick={() => {
            setError("");
            setRegister(!register);
          }}
        >
          {register ? "Use an existing account" : "Create a customer account"}
        </Button>
      </Card>
    </main>
  );
}
