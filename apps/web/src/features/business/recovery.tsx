"use client";
import { useState } from "react";
import type { Dashboard } from "@/server/management/dashboard";
import { ActionForm, Field, Select } from "./forms";
import { Button } from "@/components/ui/button";
import { appointment, money } from "../marketplace/query";

const hundredths = (v: string) => Math.round(Number(v) * 100);
export function Recovery({
  business,
  branch,
  slots,
  endpoint,
}: {
  business: Dashboard["business"];
  branch: Dashboard["branch"];
  slots: Dashboard["slots"];
  endpoint: string;
}) {
  const [rules, setRules] = useState(business.pricingRules);
  const openings = slots.filter(
    (s) => s.upcoming && s.status === "AVAILABLE" && !s.deals.length,
  );
  return (
    <section className="desk-panel" id="recovery">
      <h2>Cancellation recovery</h2>
      <section className="pricing-timeline" id="pricing">
        <h3>Pricing timeline</h3>
        <p>
          {business.dynamicPricing ? "Automatic pricing" : "Default pricing"} ·
          Maximum discount {business.maxDiscountBps / 100}% · Floor{" "}
          {money(business.minimumPaise)}
        </p>
        <ol tabIndex={0} aria-label="Saved pricing thresholds">
          <li>
            <b>Default</b>
            <span>{business.defaultDiscountBps / 100}% off</span>
          </li>
          {business.pricingRules.map((rule) => (
            <li key={rule.id}>
              <b>{rule.minutesBefore} min before</b>
              <span>
                {rule.discountBps / 100}% off · floor {money(rule.floorPaise)}
              </span>
            </li>
          ))}
        </ol>
      </section>
      <details className="desk-details">
        <summary>Recovery settings and pricing rules</summary>
        <ActionForm
          endpoint={endpoint}
          submit="Save recovery settings"
          build={(v) => ({
            action: "policy.save",
            autoPublish: v.auto === "on",
            dynamicPricing: v.dynamic === "on",
            defaultDiscountBps: hundredths(v.discount),
            maxDiscountBps: hundredths(v.cap),
            minimumPaise: hundredths(v.floor),
            minLeadMinutes: Number(v.lead),
            maxWindowMinutes: Number(v.window),
            cancelLeadMinutes: v.deadline === "" ? null : Number(v.deadline),
            refundBps: hundredths(v.refund),
            rules: rules.map((r) => ({
              minutesBefore: Number(v["m" + r.id]),
              discountBps: hundredths(v["d" + r.id]),
              floorPaise: hundredths(v["f" + r.id]),
            })),
          })}
        >
          <label>
            <input
              type="checkbox"
              name="auto"
              defaultChecked={business.autoPublish}
            />{" "}
            Publish eligible cancelled appointments automatically
          </label>
          <label>
            <input
              type="checkbox"
              name="dynamic"
              defaultChecked={business.dynamicPricing}
            />{" "}
            Adjust offer prices as appointments approach
          </label>
          <Field
            label="Default discount (%)"
            name="discount"
            type="number"
            min={0}
            max={100}
            step=".01"
            defaultValue={business.defaultDiscountBps / 100}
          />
          <Field
            label="Maximum discount (%)"
            name="cap"
            type="number"
            min={0}
            max={100}
            step=".01"
            defaultValue={business.maxDiscountBps / 100}
          />
          <Field
            label="Minimum offer price (₹)"
            name="floor"
            type="number"
            min={0}
            step=".01"
            defaultValue={business.minimumPaise / 100}
          />
          <Field
            label="Automatic offer cutoff (minutes before start)"
            name="lead"
            type="number"
            min={0}
            defaultValue={business.minLeadMinutes}
          />
          <Field
            label="Maximum recovery window (minutes before start)"
            name="window"
            type="number"
            min={1}
            defaultValue={business.maxWindowMinutes}
          />
          <Field
            label="Cancellation deadline (minutes before start)"
            required={false}
            placeholder="Platform default"
            name="deadline"
            type="number"
            min={0}
            defaultValue={business.cancelLeadMinutes ?? ""}
          />
          <Field
            label="Refund on eligible cancellation (%)"
            name="refund"
            type="number"
            min={0}
            max={100}
            step=".01"
            defaultValue={business.refundBps / 100}
          />
          <h3>Time-based discounts</h3>
          {rules.map((r, i) => (
            <fieldset key={r.id} className="desk-form">
              <legend>Threshold {i + 1}</legend>
              <Field
                label="Within this many minutes"
                name={"m" + r.id}
                type="number"
                min={0}
                defaultValue={r.minutesBefore}
              />
              <Field
                label="Discount (%)"
                name={"d" + r.id}
                type="number"
                min={0}
                max={100}
                step=".01"
                defaultValue={r.discountBps / 100}
              />
              <Field
                label="Threshold minimum (₹)"
                name={"f" + r.id}
                type="number"
                min={0}
                step=".01"
                defaultValue={r.floorPaise / 100}
              />
              <Button
                type="button"
                variant="outline"
                onClick={() =>
                  setRules(rules.filter((other) => other.id !== r.id))
                }
              >
                Remove threshold
              </Button>
            </fieldset>
          ))}
          <Button
            type="button"
            variant="outline"
            disabled={rules.length >= 32}
            onClick={() =>
              setRules([
                ...rules,
                {
                  id: crypto.randomUUID(),
                  businessId: business.id,
                  minutesBefore: 60,
                  discountBps: 1000,
                  floorPaise: 0,
                },
              ])
            }
          >
            Add threshold
          </Button>
        </ActionForm>
      </details>
      <details className="desk-details">
        <summary>Pricing simulator</summary>
        <ActionForm
          endpoint={endpoint}
          submit="Calculate price"
          build={(v) => ({
            action: "price.preview",
            original: hundredths(v.original),
            remaining: Number(v.minutes),
            fixed: v.fixed === "" ? null : hundredths(v.fixed),
          })}
        >
          <Field
            label="Regular listing price (₹)"
            name="original"
            min={0}
            type="number"
            step=".01"
          />
          <Field
            label="Minutes until appointment"
            name="minutes"
            min={0}
            type="number"
          />
          <Field
            label="Fixed price to preview (₹)"
            name="fixed"
            type="number"
            step=".01"
            min={0}
            required={false}
            placeholder="Use saved pricing rules"
          />
        </ActionForm>
      </details>
      {branch && (
        <details className="desk-details">
          <summary>Manage offers for the selected calendar day</summary>
          {openings.length > 0 ? (
            <ActionForm
              endpoint={endpoint}
              submit="Publish offer"
              build={(v) => ({
                action: "deal.publish",
                slotId: v.slot,
                fixed: v.fixed === "" ? null : hundredths(v.fixed),
                cutoffBefore: Number(v.cutoff),
              })}
            >
              <Select
                label="Available appointment"
                name="slot"
                options={openings.map((s) => ({
                  value: s.id,
                  label: [
                    appointment(s.startsAt.toISOString(), branch.timezone),
                    s.service.name,
                    s.resource.name,
                    money(s.resource.pricePaise ?? s.service.pricePaise),
                  ].join(" · "),
                }))}
              />
              <Field
                label="Fixed offer price (₹)"
                name="fixed"
                type="number"
                step=".01"
                min={0}
                required={false}
                placeholder="Use saved pricing rules"
              />
              <Field
                label="Offer cutoff (minutes before start)"
                name="cutoff"
                type="number"
                min={0}
                defaultValue={business.minLeadMinutes}
              />
            </ActionForm>
          ) : (
            <p>No available appointments to publish on this day.</p>
          )}
          {slots.flatMap((s) =>
            s.deals.map((d) => (
              <div key={d.id} className="desk-row">
                <span>
                  {s.service.name} · {s.resource.name} · Offer closes{" "}
                  {appointment(d.cutoffAt.toISOString(), branch.timezone)}
                </span>
                {s.status === "AVAILABLE" ? (
                  <ActionForm
                    endpoint={endpoint}
                    confirmation="The discount will be withdrawn from the marketplace."
                    submit="Withdraw offer"
                    build={() => ({ action: "deal.withdraw", dealId: d.id })}
                  />
                ) : (
                  <span>Reserved</span>
                )}
              </div>
            )),
          )}
        </details>
      )}
    </section>
  );
}
