"use client";

import { useLayoutEffect, useRef, type ReactNode } from "react";
import { gsap } from "gsap";

export function Hero({ children }: { children: ReactNode }) {
  const section = useRef<HTMLElement>(null);
  useLayoutEffect(() => {
    const motion = gsap.matchMedia();
    motion.add("(prefers-reduced-motion: no-preference)", () => {
      const elements = section.current?.querySelectorAll(
        ".intro h1, .intro p, .hero-search, .hero-browse, figcaption",
      );
      if (elements?.length)
        gsap.from(elements, {
          y: 12,
          opacity: 0.65,
          duration: 0.42,
          stagger: 0.055,
          ease: "power2.out",
          clearProps: "opacity,transform",
        });
    });
    return () => motion.revert();
  }, []);
  return (
    <section className="hero" ref={section}>
      {children}
    </section>
  );
}
