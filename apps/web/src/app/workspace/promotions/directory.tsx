"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useRef, type ReactNode } from "react";
import { Plus, TicketPercent } from "lucide-react";
import { Dialog, DialogContent, DialogTitle } from "@/components/ui/dialog";
import { StatusBadge } from "@/components/ui/status-badge";

type CampaignRow = {
  id: string;
  title: string;
  state: string;
  subtitle: string;
  saving: string;
};

export function CampaignDirectory({
  tab,
  rows,
  selection,
  title,
  children,
}: {
  tab: string;
  rows: CampaignRow[];
  selection?: string;
  title: string;
  children: ReactNode;
}) {
  const router = useRouter();
  const opener = useRef<HTMLElement | null>(null);
  const heading = useRef<HTMLHeadingElement>(null);
  const base = "/workspace/promotions?tab=" + encodeURIComponent(tab);
  const href = (id: string) => base + "&id=" + encodeURIComponent(id);
  function rememberOpener(id: string) {
    opener.current = document.getElementById("open-campaign-" + id);
  }
  function close(open: boolean) {
    if (open) return;
    if (opener.current) router.back();
    else router.replace(base, { scroll: false });
  }

  return (
    <>
      {tab === "Campaigns" && (
        <Link
          className="campaign-create"
          id="open-campaign-new"
          href={href("new")}
          scroll={false}
          aria-haspopup="dialog"
          onNavigate={() => rememberOpener("new")}
        >
          <Plus size={17} aria-hidden />
          Create a campaign
        </Link>
      )}
      <div className="campaign-register">
        {rows.map((row) => (
          <Link
            className="campaign-record"
            key={row.id}
            id={"open-campaign-" + row.id}
            href={href(row.id)}
            scroll={false}
            aria-haspopup="dialog"
            onNavigate={() => rememberOpener(row.id)}
            aria-label={
              row.title +
              " · " +
              row.state +
              (tab === "Coupon codes" && row.subtitle
                ? " · " + row.subtitle
                : "")
            }
            aria-current={row.id === selection ? "true" : undefined}
          >
            <span className="business-icon">
              <TicketPercent size={18} aria-hidden />
            </span>
            <span>
              <strong>{row.title}</strong>
              <small>{row.subtitle}</small>
            </span>
            <b className="campaign-saving">{row.saving}</b>
            <StatusBadge status={row.state} />
          </Link>
        ))}
      </div>
      <Dialog open={Boolean(selection)} onOpenChange={close}>
        <DialogContent
          className="campaign-dialog"
          aria-describedby={undefined}
          onOpenAutoFocus={(event) => {
            event.preventDefault();
            heading.current?.focus({ preventScroll: true });
          }}
          onCloseAutoFocus={(event) => {
            event.preventDefault();
            const target =
              opener.current ??
              document.getElementById("open-campaign-" + selection);
            target?.focus({ preventScroll: true });
            opener.current = null;
          }}
        >
          <div className="campaign-dialog-heading">
            <DialogTitle ref={heading} tabIndex={-1}>
              {title}
            </DialogTitle>
          </div>
          <div className="campaign-dialog-scroll workspace promotion-desk">
            {children}
          </div>
        </DialogContent>
      </Dialog>
    </>
  );
}
