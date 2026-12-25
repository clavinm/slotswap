import "./promotions.css";
import { Analytics, Audit, Redemptions, ReportDialog } from "./reports";
import { ShieldMinus, UsersRound } from "lucide-react";
import { CampaignDirectory } from "./directory";
import { StatusBadge } from "@/components/ui/status-badge";
import { PortalNav } from "@/components/portal-nav";
import { Select } from "@/features/business/forms";
import Link from "next/link";
import { headers } from "next/headers";
import { redirect } from "next/navigation";
import { viewer } from "@/server/auth";
import { campaignDesk } from "@slotswap/domain/campaigns";
import { CampaignForm } from "./form";
type Desk = Awaited<ReturnType<typeof campaignDesk>>;
type Campaign = Desk["campaigns"][number];
const tabs = [
  "Overview",
  "Campaigns",
  "Coupon codes",
  "Automatic offers",
  "Redemptions",
  "Campaign budgets",
  "Analytics",
  "Access",
  "Audit",
];
const money = (v: number) =>
  new Intl.NumberFormat("en-IN", { style: "currency", currency: "INR" }).format(
    v / 100,
  );
function Settings({ desk, p }: { desk: Desk; p?: Campaign }) {
  function field(
    key: keyof Campaign,
    label: string,
    type = "text",
    required = false,
  ) {
    const v = p?.[key];
    const value =
      v instanceof Date
        ? v.toISOString()
        : Array.isArray(v)
          ? v.join(",")
          : String(v ?? "");
    return (
      <label key={key}>
        {label}
        <input
          name={key}
          type={type}
          required={required}
          defaultValue={value}
          min={type === "number" ? 0 : undefined}
        />
      </label>
    );
  }
  function choice(key: keyof Campaign, label: string, values: string[]) {
    return (
      <Select
        label={label}
        name={key}
        defaultValue={String(p?.[key] ?? values[0])}
        options={values.map((value) => ({
          value,
          label: value.toLowerCase().replaceAll("_", " "),
        }))}
      />
    );
  }
  function flag(key: keyof Campaign, label: string) {
    return (
      <label key={key}>
        <input
          type="checkbox"
          name={key}
          value="true"
          defaultChecked={Boolean(p?.[key] ?? key === "listed")}
        />{" "}
        {label}
      </label>
    );
  }
  return (
    <CampaignForm
      action={p ? "edit" : "create"}
      id={p?.id}
      version={p?.version}
      confirm={!!p}
      label={p ? "Save campaign changes" : "Create draft"}
    >
      {field("name", "Campaign name", "text", true)}
      {field("title", "Customer-facing title", "text", true)}
      {field("description", "Description")}
      {field("terms", "Terms")}
      {!p && (
        <label>
          Coupon code (blank to generate)
          <input name="code" maxLength={32} />
        </label>
      )}
      <Select
        label="Business"
        name="businessId"
        defaultValue={p?.businessId ?? ""}
        required={!desk.admin}
        options={[
          ...(desk.admin ? [{ value: "", label: "Platform-wide" }] : []),
          ...desk.businesses.map((b) => ({ value: b.id, label: b.name })),
        ]}
      />
      {choice(
        "funding",
        "Funded by",
        desk.admin ? ["PLATFORM", "MERCHANT", "SHARED"] : ["MERCHANT"],
      )}
      {field("value", "Discount value (paise or basis points)", "number", true)}
      {flag("percent", "Percentage discount (100 basis points = 1%)")}
      {field("minimum", "Minimum booking value in paise", "number")}
      {field("cap", "Maximum discount in paise", "number")}
      {field("startsAt", "Start time (ISO with timezone)", "text", true)}
      {field("endsAt", "End time (ISO with timezone)", "text", true)}
      {choice("access", "Access", [
        "PUBLIC",
        "HIDDEN",
        "PRIVATE",
        "FIRST_TIME_CUSTOMERS",
        "SELECTED_CUSTOMERS",
      ])}
      {flag("listed", "List this offer")}
      {flag("automatic", "Automatic offer")}
      {flag("firstOnly", "First booking only")}
      <details>
        <summary>Budget, limits and compatibility</summary>
        {field("budget", "Budget in paise", "number")}
        {field("merchantBudget", "Merchant funding budget in paise", "number")}
        {field("platformBudget", "Platform funding budget in paise", "number")}
        {field("perUser", "Limit per customer", "number")}
        {field("totalLimit", "Campaign limit", "number")}
        {field("daily", "Daily limit", "number")}
        {field("weekly", "Weekly limit", "number")}
        {field("monthly", "Monthly limit", "number")}
        {desk.admin && (
          <Select
            label="Usage group"
            name="groupId"
            required={false}
            defaultValue={p?.groupId ?? ""}
            options={[
              { value: "", label: "None" },
              ...desk.groups.map((g) => ({ value: g.id, label: g.name })),
            ]}
          />
        )}
        {field(
          "merchantBps",
          "Merchant share in basis points (shared funding)",
          "number",
        )}
        {field("priority", "Priority", "number")}
        {flag("stackDeal", "Allow a slot deal")}
        {flag("stackAuto", "Allow compatible automatic offers")}
        {flag("originalBase", "Calculate percentage on original price")}
        {field("exclusiveGroup", "Exclusive offer group")}
      </details>
      <details>
        <summary>Appointment eligibility and restoration</summary>
        {field("branchId", "Branch ID")}
        {field("categoryId", "Category ID")}
        {field("serviceId", "Service ID")}
        {field("resourceId", "Resource ID")}
        {field("locality", "Locality")}
        {field("city", "City")}
        {field("appointmentFrom", "Appointment window starts (ISO)")}
        {field("appointmentUntil", "Appointment window ends (ISO)")}
        {field(
          "weekdays",
          "Weekdays (0 Sunday to 6 Saturday, comma-separated)",
        )}
        {field("minuteFrom", "Local start minute", "number")}
        {field("minuteUntil", "Local end minute", "number")}
        {choice("restoration", "Coupon restoration", [
          "NEVER_RESTORE",
          "RESTORE_ON_MERCHANT_CANCELLATION",
          "RESTORE_ON_ELIGIBLE_CUSTOMER_CANCELLATION",
          "RESTORE_BEFORE_APPOINTMENT_CUTOFF",
        ])}
        {field("cutoffMinutes", "Restoration cutoff in minutes", "number")}
      </details>
    </CampaignForm>
  );
}
function RestrictAccess({
  campaignId,
  groups = [],
}: {
  campaignId?: string;
  groups?: Desk["groups"];
}) {
  return (
    <CampaignForm action="block" id={campaignId} label="Restrict access">
      <label>
        Customer ID
        <input required name="customerId" />
      </label>
      {!campaignId && (
        <Select
          label="Restriction scope"
          name="groupId"
          required={false}
          options={[
            { value: "", label: "All promotions" },
            ...groups.map((group) => ({ value: group.id, label: group.name })),
          ]}
        />
      )}
      <label>
        Reason
        <input required name="reason" />
      </label>
      <label>
        Expiry (IST, optional)
        <input type="datetime-local" name="until" />
      </label>
    </CampaignForm>
  );
}
export default async function Page({
  searchParams,
}: {
  searchParams: Promise<{ tab?: string; id?: string }>;
}) {
  const actor = await viewer(await headers());
  if (!actor) redirect("/sign-in");
  if (actor.role === "CUSTOMER") redirect("/workspace");
  const d = await campaignDesk(actor.id),
    query = await searchParams,
    tab = tabs.includes(query.tab ?? "") ? query.tab : "Overview",
    p = d.campaigns.find((x) => x.id === query.id);
  return (
    <main id="main" tabIndex={-1} className="wrap workspace promotion-desk">
      <Link href="/workspace">Workspace</Link>
      <h1>Promotions and coupons</h1>
      <div className="portal-shell">
        <PortalNav
          label="Promotion sections"
          workspace="Promotions"
          links={tabs.map((text) => ({
            text,
            active: text === tab,
            href: "?tab=" + encodeURIComponent(text),
          }))}
        />
        <section className="portal-body promotion-content">
          <h2>{tab}</h2>
          {tab === "Overview" && (
            <>
              <dl className="report-metrics">
                <div>
                  <dt>Campaigns</dt>
                  <dd>{d.campaigns.length}</dd>
                </div>
                <div>
                  <dt>Active campaigns</dt>
                  <dd>
                    {d.campaigns.filter((c) => c.state === "ACTIVE").length}
                  </dd>
                </div>
                <div>
                  <dt>Automatic offers</dt>
                  <dd>{d.campaigns.filter((c) => c.automatic).length}</dd>
                </div>
              </dl>
              <div className="desk-actions">
                <Link className="action-link" href="?tab=Campaigns">
                  Manage campaigns
                </Link>
                <a
                  className="action-link"
                  href="/api/promotions?export=1"
                  download
                >
                  Export authorized report
                </a>
              </div>
            </>
          )}
          {tab === "Access" && (
            <>
              {d.admin && (
                <div className="access-tools">
                  <div>
                    <ShieldMinus aria-hidden />
                    <h3>Customer restrictions</h3>
                    <p>
                      Limit a customer’s access across promotions or within a
                      usage group.
                    </p>
                    <ReportDialog
                      title="Restrict access"
                      trigger="Restrict access"
                    >
                      <RestrictAccess groups={d.groups} />
                    </ReportDialog>
                  </div>
                  <div>
                    <UsersRound aria-hidden />
                    <h3>Usage groups</h3>
                    <p>
                      Set a shared redemption limit per customer for a group of
                      promotions.
                    </p>
                    <ReportDialog
                      title="Create usage group"
                      trigger="Create usage group"
                    >
                      <CampaignForm action="group" label="Create usage group">
                        <label>
                          Group name
                          <input required name="name" />
                        </label>
                        <label>
                          Limit per customer
                          <input
                            required
                            type="number"
                            name="perCustomer"
                            min="1"
                          />
                        </label>
                      </CampaignForm>
                    </ReportDialog>
                  </div>
                </div>
              )}
              <h3 className="campaign-access-heading">Campaign access</h3>
            </>
          )}
          {["Campaigns", "Automatic offers", "Coupon codes", "Access"].includes(
            tab!,
          ) && (
            <CampaignDirectory
              tab={tab!}
              selection={
                p?.id ??
                (tab === "Campaigns" && query.id === "new" ? "new" : undefined)
              }
              title={p?.title ?? "Create a campaign"}
              rows={d.campaigns
                .filter((c) => tab !== "Automatic offers" || c.automatic)
                .map((c) => ({
                  id: c.id,
                  title: c.title,
                  state: c.state,
                  subtitle:
                    tab === "Coupon codes"
                      ? c.codes.map((x) => x.code).join(", ")
                      : c.automatic
                        ? "Automatic offer"
                        : "Coupon campaign",
                  saving:
                    (c.percent ? c.value / 100 + "%" : money(c.value)) + " off",
                }))}
            >
              {tab === "Campaigns" && query.id === "new" && (
                <Settings desk={d} />
              )}
              {p && (
                <div className="campaign-details">
                  <div className="campaign-summary">
                    <StatusBadge status={p.state} />
                    {p.name !== p.title && <strong>{p.name}</strong>}
                    <p>
                      Campaign spending ceiling ·{" "}
                      {p.budget !== null
                        ? money(p.budget)
                        : p.totalLimit && (!p.percent || p.cap !== null)
                          ? money(
                              p.totalLimit *
                                (p.percent
                                  ? p.cap!
                                  : Math.min(p.value, p.cap ?? p.value)),
                            )
                          : "Uncapped"}
                    </p>
                  </div>
                  {tab === "Campaigns" && (
                    <>
                      <details>
                        <summary>Edit configuration</summary>
                        <Settings desk={d} p={p} />
                      </details>
                      <div className="campaign-state-actions">
                        <CampaignForm
                          action="duplicate"
                          id={p.id}
                          label="Duplicate as draft"
                        />
                        {(["DRAFT", "PAUSED"].includes(p.state)
                          ? ["ACTIVE", "ARCHIVED"]
                          : ["ACTIVE", "SCHEDULED", "EXHAUSTED"].includes(
                                p.state,
                              )
                            ? ["PAUSED", "ARCHIVED"]
                            : p.state === "EXPIRED"
                              ? ["ARCHIVED"]
                              : []
                        ).map((state) => (
                          <CampaignForm
                            key={state}
                            action="state"
                            id={p.id}
                            confirm
                            label={
                              {
                                ACTIVE: "Activate campaign",
                                PAUSED: "Pause campaign",
                                ARCHIVED: "Archive campaign",
                              }[state]!
                            }
                          >
                            <input type="hidden" name="state" value={state} />
                          </CampaignForm>
                        ))}
                      </div>
                      <details>
                        <summary>Additional eligible targets</summary>
                        {p.targets.map((t) => (
                          <p key={t.id}>
                            {t.businessId ??
                              t.branchId ??
                              t.serviceId ??
                              t.categoryId ??
                              t.resourceId}
                          </p>
                        ))}
                        <CampaignForm
                          action="target"
                          id={p.id}
                          label="Update targets"
                        >
                          <Select
                            label="Target type"
                            name="field"
                            options={[
                              "business",
                              "branch",
                              "service",
                              "category",
                              "resource",
                            ].map((label) => ({ label, value: label + "Id" }))}
                          />
                          <label>
                            Target ID
                            <input name="targetId" required />
                          </label>
                          <label>
                            <input type="checkbox" name="remove" value="true" />{" "}
                            Remove target
                          </label>
                        </CampaignForm>
                      </details>
                      <details>
                        <summary>Slot pricing preview</summary>
                        <CampaignForm
                          action="preview"
                          id={p.id}
                          label="Preview slot pricing"
                        >
                          <label>
                            Slot ID
                            <input required name="slotId" />
                          </label>
                          <label>
                            Optional deal ID
                            <input name="dealId" />
                          </label>
                          {d.admin && (
                            <label>
                              Customer ID for eligibility simulation
                              <input name="customerId" />
                            </label>
                          )}
                        </CampaignForm>
                      </details>
                    </>
                  )}
                  {tab === "Coupon codes" && !p.automatic && (
                    <CampaignForm action="code" id={p.id} label="Add code">
                      <label>
                        Code (blank to generate)
                        <input name="code" />
                      </label>
                      <label>
                        Optional expiry (ISO)
                        <input name="expiresAt" />
                      </label>
                    </CampaignForm>
                  )}
                  {tab === "Access" && (
                    <>
                      <CampaignForm
                        action="assign"
                        id={p.id}
                        label="Update assignment"
                      >
                        <label>
                          Customer ID
                          <input required name="customerId" />
                        </label>
                        <Select
                          label="Assignment"
                          name="assigned"
                          options={[
                            { value: "true", label: "Assign" },
                            { value: "false", label: "Remove assignment" },
                          ]}
                        />
                      </CampaignForm>
                      <p>
                        Assigned customers ·{" "}
                        {p.assignments.map((a) => a.customerId).join(", ") ||
                          "None"}
                      </p>
                    </>
                  )}
                  {tab === "Access" && <RestrictAccess campaignId={p.id} />}
                </div>
              )}
            </CampaignDirectory>
          )}
          {tab === "Access" && d.restrictions.some((r) => !r.revokedAt) && (
            <div className="promotion-sheet restriction-list">
              <h3>Customer restrictions</h3>
              {d.restrictions
                .filter((r) => !r.revokedAt)
                .map((r) => (
                  <CampaignForm
                    key={r.id}
                    action="unblock"
                    label="Remove restriction"
                  >
                    <p>
                      <strong>{r.reason}</strong>
                      <small>Customer {r.customerId}</small>
                    </p>
                    <input type="hidden" name="restrictionId" value={r.id} />
                  </CampaignForm>
                ))}
            </div>
          )}
          {tab === "Redemptions" && <Redemptions desk={d} />}
          {tab === "Audit" && <Audit desk={d} />}
          {tab === "Analytics" && <Analytics desk={d} />}
          {tab === "Campaign budgets" &&
            d.campaigns.map((c) => {
              const rows = d.redemptions.filter((r) => r.promotionId === c.id),
                sum = (status: string) =>
                  rows
                    .filter((r) => r.status === status)
                    .reduce((a, r) => a + r.amount, 0),
                spent = sum("REDEEMED"),
                held = sum("RESERVED");
              return (
                <article key={c.id}>
                  <h3>{c.title}</h3>
                  <p>
                    Reserved {money(held)} · Consumed {money(spent)} · Released{" "}
                    {money(sum("RELEASED") + sum("EXPIRED") + sum("REVERSED"))}{" "}
                    · Remaining{" "}
                    {c.budget === null
                      ? "Uncapped"
                      : money(c.budget - held - spent)}
                    {c.budget
                      ? " · " +
                        Math.round((100 * (held + spent)) / c.budget) +
                        "% allocated"
                      : ""}
                  </p>
                </article>
              );
            })}
        </section>
      </div>
    </main>
  );
}
