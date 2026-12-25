"use client";
import { useEffect, useRef, useState } from "react";
import type { Map as LeafletMap } from "leaflet";
import "leaflet/dist/leaflet.css";
import { MapPin } from "lucide-react";
import { venuePlace, type Venue } from "./search";
import type { Place } from "./place";
export function PinMap({
  initial,
  onMove,
}: {
  initial: Place;
  onMove: (p: Place) => void;
}) {
  const canvas = useRef<HTMLDivElement>(null);
  const [warning, setWarning] = useState("");
  useEffect(() => {
    let map: LeafletMap | undefined,
      disposed = false;
    let request: AbortController | undefined;
    let timer: ReturnType<typeof setTimeout> | undefined;
    import("leaflet")
      .then((L) => {
        if (disposed || !canvas.current) return;
        const view = L.map(canvas.current, {
          scrollWheelZoom: false,
          dragging: !window.matchMedia("(pointer: coarse)").matches,
        }).setView([initial.lat, initial.lng], 15);
        map = view;
        L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", {
          attribution:
            '© <a href="https://www.openstreetmap.org/copyright">OpenStreetMap contributors</a>',
          maxZoom: 19,
        })
          .on("tileerror", () =>
            setWarning(
              "Map tiles could not load. Search for a place or enter coordinates.",
            ),
          )
          .addTo(view);
        let chosen: Place | null = null;
        function publish() {
          const point = view.getCenter().wrap();
          onMove(
            chosen ?? {
              name: "Pinned location",
              lat: Math.max(-90, Math.min(90, point.lat)),
              lng: point.lng,
              city: false,
              detail: "",
              tag: "",
            },
          );
          chosen = null;
        }
        view.on("moveend", () => {
          publish();
          nearby();
        });
        view.on("click", (e) => view.panTo(e.latlng, { animate: false }));
        const layer = L.layerGroup().addTo(view);
        function nearby() {
          clearTimeout(timer);
          request?.abort();
          const controller = new AbortController();
          request = controller;
          timer = setTimeout(async () => {
            const point = view.getCenter().wrap();
            try {
              const result = await fetch(
                "/api/marketplace/locations?" +
                  new URLSearchParams({
                    lat: String(point.lat),
                    lng: String(point.lng),
                  }),
                { signal: controller.signal },
              );
              if (!result.ok) return;
              const { items } = (await result.json()) as { items: Venue[] };
              if (controller.signal.aborted) return;
              layer.clearLayers();
              for (const v of items)
                L.circleMarker([v.latitude, v.longitude], {
                  radius: 7,
                  color: "#fff",
                  weight: 2,
                  fillColor: "#594ae2",
                  fillOpacity: 1,
                  bubblingMouseEvents: false,
                })
                  .addTo(layer)
                  .bindTooltip(() => {
                    const span = document.createElement("span");
                    span.textContent = v.business;
                    return span;
                  })
                  .on("click", () => {
                    chosen = venuePlace(v);
                    view.panTo([v.latitude, v.longitude], { animate: false });
                    if (chosen) publish();
                  });
            } catch {
              /* The pin can still be positioned when venue search is offline. */
            }
          }, 300);
        }
        nearby();
        requestAnimationFrame(() => {
          if (!disposed) view.invalidateSize({ pan: false });
        });
      })
      .catch(() => {
        if (!disposed)
          setWarning(
            "Map unavailable. Search for a place or enter coordinates.",
          );
      });
    return () => {
      disposed = true;
      clearTimeout(timer);
      request?.abort();
      map?.remove();
    };
  }, [initial, onMove]);
  return (
    <>
      <div className="area-map-wrap">
        <div
          ref={canvas}
          className="area-map"
          aria-label="Location map. Pan with the arrow keys to move the pin."
        />
        <MapPin aria-hidden className="area-map-pin" fill="currentColor" />
      </div>
      {warning && <p role="status">{warning}</p>}
    </>
  );
}
