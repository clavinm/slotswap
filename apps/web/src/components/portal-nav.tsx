import Link from "next/link";
import {
  LayoutDashboard,
  CalendarDays,
  Ticket,
  Boxes,
  Tags,
  ChartNoAxesCombined,
  UsersRound,
  Settings2,
  Bell,
  ListChecks,
  Building2,
  CircleGauge,
  Receipt,
  History,
  Shapes,
  ChevronDown,
  WalletCards,
  Megaphone,
  ShieldCheck,
  BadgePercent,
} from "lucide-react";
const icons = {
  "Your businesses": Building2,
  "Promotions and coupons": BadgePercent,
  "My personal bookings": Ticket,
  Campaigns: Megaphone,
  "Coupon codes": Ticket,
  "Automatic offers": BadgePercent,
  Redemptions: Receipt,
  "Campaign budgets": WalletCards,
  Analytics: ChartNoAxesCombined,
  Access: ShieldCheck,
  Audit: History,
  Overview: LayoutDashboard,
  Calendar: CalendarDays,
  Bookings: Ticket,
  Resources: Boxes,
  Services: Shapes,
  Deals: Tags,
  "Dynamic pricing": ChartNoAxesCombined,
  Waitlists: ListChecks,
  Customers: UsersRound,
  Revenue: WalletCards,
  Notifications: Bell,
  Settings: Settings2,
  Businesses: Building2,
  Users: UsersRound,
  Categories: Shapes,
  Commission: WalletCards,
  "Bookings and payments": Receipt,
  Disputes: Ticket,
  "Audit log": History,
  "System events": CircleGauge,
};
export function PortalNav({
  label,
  workspace,
  links,
}: {
  label: string;
  workspace: string;
  links: { text: string; href: string; active?: boolean }[];
}) {
  return (
    <aside className="portal-rail">
      <div className="portal-identity">
        <Building2 size={19} />
        <b>{workspace}</b>
      </div>
      {label === "Business dashboard" && (
        <Link className="switch-workspace" href="/workspace/owner">
          Switch business <ChevronDown size={15} />
        </Link>
      )}
      <nav aria-label={label}>
        {links.map((i) => {
          const Icon = icons[i.text as keyof typeof icons] || LayoutDashboard;
          return (
            <Link
              key={i.text}
              href={i.href}
              aria-current={i.active ? "page" : undefined}
            >
              <Icon size={16} />
              {i.text}
            </Link>
          );
        })}
      </nav>
    </aside>
  );
}
