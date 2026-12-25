"use client";

import { motion } from "framer-motion";
import { useSurfaceMotion } from "./surface-motion";
import { Ellipsis } from "lucide-react";
import { Popover } from "radix-ui";
import type { ReactNode } from "react";

export function RowActions({ children }: { children: ReactNode }) {
  const animation = useSurfaceMotion();
  return (
    <Popover.Root>
      <Popover.Trigger className="row-menu-trigger">
        <Ellipsis size={17} aria-hidden />
        Manage
      </Popover.Trigger>
      <Popover.Portal>
        <Popover.Content
          asChild
          className="choice-panel row-menu-panel"
          aria-label="Record actions"
          align="end"
          sideOffset={6}
          collisionPadding={10}
        >
          <motion.div {...animation}>{children}</motion.div>
        </Popover.Content>
      </Popover.Portal>
    </Popover.Root>
  );
}
