"use client";
import type { Dashboard } from "@/server/management/dashboard";
import { ActionForm, Field, Select } from "./forms";
type Branch = NonNullable<Dashboard["branch"]>;
export function BranchEditor({
  businessId,
  branch,
}: {
  businessId: string;
  branch?: Dashboard["business"]["branches"][number];
}) {
  return (
    <details className="desk-details">
      <summary>{branch ? "Edit branch" : "Add branch"}</summary>
      <ActionForm
        endpoint={"/api/businesses/" + businessId + "/manage"}
        submit={branch ? "Save branch" : "Create branch"}
        build={(v) => ({
          action: "branch.save",
          id: branch?.id,
          name: v.name,
          locality: v.locality,city:v.city||null,
          latitude: Number(v.latitude),
          longitude: Number(v.longitude),
        })}
        go={(id) => "/workspace/owner/" + businessId + "?branch=" + id}
        reset={!branch}
      >
        <Field label="Branch name" name="name" defaultValue={branch?.name} />
        <Field
          label="Locality"
          name="locality"
          defaultValue={branch?.locality}
        />
        <Field label="City" name="city" required={false} defaultValue={branch?.city??""}/>
        <Field
          label="Latitude"
          name="latitude"
          type="number"
          min="-90"
          max="90"
          step="any"
          defaultValue={branch?.latitude}
        />
        <Field
          label="Longitude"
          name="longitude"
          type="number"
          min="-180"
          max="180"
          step="any"
          defaultValue={branch?.longitude}
        />
      </ActionForm>
    </details>
  );
}

function paise(value: string) {
  if (!/^\d+(\.\d{1,2})?$/.test(value))
    throw new Error("Enter a rupee amount with at most two decimal places.");
  const [whole, fraction = ""] = value.split(".");
  return Number(whole) * 100 + Number(fraction.padEnd(2, "0"));
}
type CatalogProps = {
  branch: Branch;
  categories: Dashboard["categories"];
  endpoint: string;
};
function Editor({
  branch,
  categories,
  endpoint,
  kind,
  resource,
  service,
}: {
  kind: "resource" | "service";
  resource?: Branch["resources"][number];
  service?: Branch["services"][number];
} & CatalogProps) {
  const item = resource ?? service;
  return (
    <details className="desk-details">
      <summary>
        {item
          ? item.name + (item.archivedAt ? " · Inactive" : "")
          : "Add " + kind}
      </summary>
      <ActionForm
        endpoint={endpoint}
        submit={"Save " + kind}
        reset={!item}
        build={(v) => {
          const common = {
            id: item?.id,
            name: v.name,
            branchId: branch.id,
            active: v.active === "on",
            categoryId: v.category || null,
          };
          return kind === "service"
            ? {
                ...common,
                action: "service.save",
                durationMinutes: Number(v.duration),
                pricePaise: paise(v.price),
              }
            : {
                ...common,
                action: "resource.save",
                capacity: Number(v.capacity),
                pricePaise: v.price ? paise(v.price) : null,
                imageUrls: v.images
                  .split("\n")
                  .map((s) => s.trim())
                  .filter(Boolean),
              };
        }}
      >
        <Field
          name="name"
          label={kind === "resource" ? "Resource name" : "Service name"}
          defaultValue={item?.name}
        />
        <Select
          label="Category"
          name="category"
          required={kind === "service"}
          defaultValue={item?.categoryId ?? ""}
          options={[
            {
              value: "",
              label:
                kind === "resource"
                  ? "All branch categories"
                  : "Choose category",
            },
            ...categories.map((c) => ({ value: c.id, label: c.name })),
          ]}
        />
        {kind === "resource" ? (
          <Field
            label="Capacity"
            name="capacity"
            type="number"
            min="1"
            max="10000"
            defaultValue={resource?.capacity ?? 1}
          />
        ) : (
          <Field
            label="Duration (minutes)"
            name="duration"
            type="number"
            min="1"
            max="1440"
            defaultValue={service?.durationMinutes ?? 60}
          />
        )}
        <Field
          name="price"
          label={
            kind === "service" ? "Price (₹)" : "Price override (₹, optional)"
          }
          type="number"
          min="0"
          step=".01"
          required={kind === "service"}
          defaultValue={item?.pricePaise != null ? item.pricePaise / 100 : ""}
        />
        {kind === "resource" && (
          <label className="desk-field">
            Image URLs (one HTTPS link per line)
            <textarea
              rows={2}
              name="images"
              defaultValue={resource?.imageUrls.join("\n")}
            />
          </label>
        )}
        <label>
          <input
            type="checkbox"
            name="active"
            defaultChecked={!item?.archivedAt}
          />{" "}
          Active
        </label>
      </ActionForm>
    </details>
  );
}
export function Catalog(props: CatalogProps) {
  return (
    <section id="catalog" className="desk-panel">
      <h2>Branch catalog</h2>
      <div className="desk-columns">
        <div>
          <h3 id="services">Services</h3>
          {props.branch.services.map((item) => (
            <Editor key={item.id} {...props} kind="service" service={item} />
          ))}
          <Editor {...props} kind="service" />
        </div>
        <div>
          <h3 id="resources">Resources</h3>
          {props.branch.resources.map((item) => (
            <Editor key={item.id} {...props} kind="resource" resource={item} />
          ))}
          <Editor {...props} kind="resource" />
        </div>
      </div>
    </section>
  );
}
