import { LiveUpdates } from "@/components/live-updates";
import { Recovery } from "./recovery";
import { RedeemTicket } from "@/features/payment/controls";
import Link from "next/link";
import type { Dashboard } from "@/server/management/dashboard";
import { BranchEditor, Catalog } from "./catalog";
import { Schedule, Inventory } from "./schedule";
export function BusinessDesk({ data }: { data: Dashboard }) {
  const { business, branch, date, categories, slots } = data;
  const endpoint = "/api/businesses/" + business.id + "/manage";
  return (
    <main id="main" className="wrap workspace business-desk">
      <LiveUpdates scope="business" businessId={business.id} />
      <Link className="back" href="/workspace/owner">
        ← Your businesses
      </Link>
      <p className="context">Business workspace</p>
      <h1>{business.name}</h1>
      {business.status !== "APPROVED" ? (
        <section className="desk-panel">
          <h2>Registration {business.status.toLowerCase()}</h2>
          {business.status === "PENDING" && (
            <p>Your registration is awaiting administrator review.</p>
          )}
        </section>
      ) : (
        <>
          <section className="desk-panel">
            <h2>Branches</h2>
            <nav aria-label="Choose branch">
              {business.branches.map((b) => (
                <Link
                  aria-current={b.id === branch?.id ? "page" : undefined}
                  key={b.id}
                  href={"?branch=" + b.id + "&day=" + date}
                >
                  {b.name}
                </Link>
              ))}
            </nav>
            <BranchEditor businessId={business.id} />
            {branch && (
              <BranchEditor
                key={branch.id}
                businessId={business.id}
                branch={branch}
              />
            )}
          </section>
          <Recovery
            key={business.id}
            {...{ business, branch, slots, endpoint }}
          />
          <section className="desk-panel">
            <h2>Waitlist demand</h2>
            <p>
              {data.interested} active waitlists requesting this business or one
              of its resources.
            </p>
          </section>
          <RedeemTicket businessId={business.id} />
          {branch && (
            <div key={branch.id}>
              <div className="desk-heading">
                <h2>{branch.name}</h2>
                <span>{branch.locality}</span>
              </div>
              <nav aria-label="Branch tools">
                <a href="#inventory">Slot calendar</a>
                <a href="#catalog">Catalog</a>
                <a href="#hours">Operating schedule</a>
              </nav>
              <Inventory key={date} {...{ branch, endpoint, date, slots }} />
              <Catalog {...{ branch, endpoint, categories }} />
              <Schedule {...{ branch, endpoint }} />
            </div>
          )}
        </>
      )}
    </main>
  );
}
