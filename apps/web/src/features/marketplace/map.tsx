"use client";
import { useEffect, useRef, useState } from "react";
import { Map as MapIcon } from "lucide-react";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogTitle,
  DialogTrigger,
} from "@/components/ui/dialog";
import type { Map as LeafletMap } from "leaflet";
import type { Offer } from "@/server/marketplace/search";
import { appointment, detailHref, money } from "./query";
import "leaflet/dist/leaflet.css";
export function ResultsMap({
  items,
  centre,
}: {
  items: Offer[];
  centre: readonly [number, number];
}) {
  const canvas = useRef<HTMLDivElement>(null);
  const [warning, setWarning] = useState("");
  useEffect(() => {
    let map: LeafletMap | undefined,
      disposed = false;
    import("leaflet")
      .then((L) => {
        if (disposed || !canvas.current) return;
        map = L.map(canvas.current, { scrollWheelZoom: false }).setView(
          [centre[0], centre[1]],
          13,
        );
        L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", {
          maxZoom: 19,
          attribution:
            '© <a href="https://www.openstreetmap.org/copyright">OpenStreetMap contributors</a>',
        })
          .on("tileerror", () =>
            setWarning(
              "Some map tiles could not load. Appointment markers and the results list are available.",
            ),
          )
          .addTo(map);
        const groups = new Map<string, Offer[]>();
        for (const o of items) {
          const key = [o.latitude, o.longitude].join(",");
          const group = groups.get(key) ?? [];
          group.push(o);
          groups.set(key, group);
        }
        const bounds = L.latLngBounds([]);
        for (const group of groups.values()) {
          const o = group[0],
            point = L.latLng(o.latitude, o.longitude);
          bounds.extend(point);
          const contents = document.createElement("div");
          for (const slot of group) {
            const a = document.createElement("a");
            a.href = detailHref(slot);
            a.textContent =
              slot.business +
              " · " +
              appointment(slot.startsAt, slot.timezone) +
              " · " +
              money(slot.price);
            const p = document.createElement("p");
            p.append(a);
            contents.append(p);
          }
          const marker = L.marker(point, {
            title: group
              .map((s) => s.branch)
              .filter((s, i, a) => a.indexOf(s) === i)
              .join(", "),
            icon: L.divIcon({
              className: "market-pin",
              html: String(group.length),
              iconSize: [32, 32],
              iconAnchor: [16, 16],
            }),
          })
            .addTo(map)
            .bindPopup(contents, { maxHeight: 190 });
          marker
            .getElement()
            ?.setAttribute("data-slot-ids", group.map((s) => s.id).join(" "));
        }
        if (bounds.isValid())
          map.fitBounds(bounds.pad(0.15), { padding: [28, 28], maxZoom: 16 });
      })
      .catch(() => {
        if (!disposed)
          setWarning(
            "The map could not load. Choose an appointment from the results list.",
          );
      });
    return () => {
      disposed = true;
      map?.remove();
    };
  }, [items, centre]);
  return (
    <section aria-label="Map of matching appointments" className="map-panel">
      <div ref={canvas} className="market-map" />
      {warning && <p role="status">{warning}</p>}
    </section>
  );
}

export function BranchMap({
  items,
  centre,
  name,
}: {
  items: Offer[];
  centre: readonly [number, number];
  name: string;
}) {
  const [lat, lng] = centre;
  return (
    <Dialog>
      <DialogTrigger className="visit-map-trigger">
        <MapIcon size={16} aria-hidden />
        Show branch map
      </DialogTrigger>
      <DialogContent className="visit-map-dialog">
        <DialogTitle>Branch map</DialogTitle>
        <DialogDescription>{name}</DialogDescription>
        <ResultsMap items={items} centre={centre} />
        <a
          href={`https://www.openstreetmap.org/?mlat=${lat}&mlon=${lng}#map=17/${lat}/${lng}`}
        >
          View location on OpenStreetMap
        </a>
      </DialogContent>
    </Dialog>
  );
}
