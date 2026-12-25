"use client";

import { useReducedMotion } from "framer-motion";

export function useSurfaceMotion() {
  const reduced = useReducedMotion();
  return {
    initial: reduced ? (false as const) : { opacity: 0, y: 5, scale: 0.99 },
    animate: { opacity: 1, y: 0, scale: 1 },
    exit: { opacity: 0, y: reduced ? 0 : 3, scale: 1 },
    transition: { duration: reduced ? 0 : 0.16, ease: "easeOut" as const },
  };
}
