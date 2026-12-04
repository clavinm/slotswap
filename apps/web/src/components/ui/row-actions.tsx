"use client";

import { Ellipsis } from "lucide-react";
import { Popover } from "radix-ui";
import type { ReactNode } from "react";

export function RowActions({ children }: { children: ReactNode }) {
  return (
    <Popover.Root>
      <Popover.Trigger className="row-menu-trigger">
        <Ellipsis size={17} aria-hidden />
        Manage
      </Popover.Trigger>
      <Popover.Portal>
        <Popover.Content
          className="choice-panel row-menu-panel"
          aria-label="Record actions"
          align="end"
          sideOffset={6}
          collisionPadding={10}
        >
          {children}
        </Popover.Content>
      </Popover.Portal>
    </Popover.Root>
  );
}
