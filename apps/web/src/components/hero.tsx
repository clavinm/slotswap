"use client";

import { useEffect, type ReactNode } from "react";
import { useAnimate, useReducedMotion } from "framer-motion";

export function Hero({ children }: { children: ReactNode }) {
  const [scope, animate] = useAnimate();
  const reduced = useReducedMotion();
  useEffect(() => {
    if (reduced) return;
    const entrance = animate(
      ".intro",
      { y: [6, 0], opacity: [0.88, 1] },
      { duration: 0.24, ease: "easeOut" },
    );
    return () => entrance.stop();
  }, [animate, reduced]);
  return (
    <section className="hero" ref={scope}>
      {children}
    </section>
  );
}
