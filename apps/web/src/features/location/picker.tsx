"use client";
import {
  createContext,
  useContext,
  useEffect,
  useRef,
  useState,
  type ReactNode,
} from "react";
import { usePathname, useRouter, useSearchParams } from "next/navigation";
import {
  History,
  LocateFixed,
  MapPin,
  MapPinned,
  Search,
  Store,
} from "lucide-react";
import {
  Dialog,
  DialogContent,
  DialogTitle,
  DialogTrigger,
} from "@/components/ui/dialog";
import { Button } from "@/components/ui/button";
import { chooseArea } from "./choose";
import {
  areaFilters,
  defaultCentre,
  placeSchema,
  type Place,
  type Point,
} from "./place";
import {
  addresses,
  recentPlaces,
  remember,
  venuePlace,
  type Venue,
} from "./search";
import { PinMap } from "./pin-map";
import { parseFilters, centre } from "../marketplace/query";

const AreaContext = createContext<Point | null>(null);
export function AreaProvider({
  value,
  children,
}: {
  value: Point | null;
  children: ReactNode;
}) {
  return <AreaContext.Provider value={value}>{children}</AreaContext.Provider>;
}
function coords(p: Point) {
  return p.lat.toFixed(4) + ", " + p.lng.toFixed(4);
}
function Section({ title, children }: { title: string; children: ReactNode }) {
  return (
    <section className="area-group">
      <h3>{title}</h3>
      {children}
    </section>
  );
}
function Choice({
  p,
  onSelect,
  icon = <MapPin size={17} />,
}: {
  p: Place;
  onSelect: (p: Place) => void;
  icon?: ReactNode;
}) {
  return (
    <button className="area-row" type="button" onClick={() => onSelect(p)}>
      {icon}
      <span>
        <strong>{p.tag || p.name}</strong>
        <small>
          {p.tag ? [p.name, p.detail].filter(Boolean).join(" · ") : p.detail}
        </small>
      </span>
    </button>
  );
}
function LocationSearch({
  active,
  onChoose,
  busy,
}: {
  active: Point | null;
  onChoose: (p: Place | null) => void;
  busy: boolean;
}) {
  const [q, setQ] = useState(""),
    [lookup, setLookup] = useState("");
  const [pins, setPins] = useState<Venue[]>([]),
    [streets, setStreets] = useState<Place[]>([]);
  const [loading, setLoading] = useState(false),
    [addressLoading, setAddressLoading] = useState(false);
  const [error, setError] = useState(""),
    [venueError, setVenueError] = useState(false),
    [streetError, setStreetError] = useState(false),
    [retry, setRetry] = useState(0);
  const [history] = useState(recentPlaces);
  const [mapStart, setMapStart] = useState<Place | null>(null),
    [point, setPoint] = useState<Place | null>(null),
    [tag, setTag] = useState<Place["tag"]>(""),
    [detail, setDetail] = useState("");
  const [locating, setLocating] = useState(false);
  const life = useRef<AbortController | null>(null);
  useEffect(() => {
    life.current = new AbortController();
    return () => life.current?.abort();
  }, []);
  useEffect(() => {
    const timer = setTimeout(() => setLookup(q.trim()), 350);
    return () => clearTimeout(timer);
  }, [q]);
  const biasLat = active?.lat,
    biasLng = active?.lng;
  useEffect(() => {
    const controller = new AbortController();
    async function find() {
      setStreets([]);
      setStreetError(false);
      setAddressLoading(lookup.length >= 2);
      if (lookup.length < 2) return;
      try {
        const hits = await addresses(
          lookup,
          biasLat !== undefined && biasLng !== undefined
            ? { lat: biasLat, lng: biasLng }
            : null,
          controller.signal,
        );
        if (!controller.signal.aborted) setStreets(hits);
      } catch {
        if (!controller.signal.aborted) setStreetError(true);
      } finally {
        if (!controller.signal.aborted) setAddressLoading(false);
      }
    }
    void find();
    return () => controller.abort();
  }, [lookup, biasLat, biasLng, retry]);
  const city = streets.find(
    (p) => p.city && p.name.toLowerCase() === lookup.toLowerCase(),
  );
  const lat = city?.lat ?? biasLat,
    lng = city?.lng ?? biasLng,
    term = city ? "" : lookup;
  useEffect(() => {
    const controller = new AbortController();
    async function find() {
      setLoading(true);
      setVenueError(false);
      setPins([]);
      const params = new URLSearchParams({ q: term });
      if (lat !== undefined && lng !== undefined) {
        params.set("lat", String(lat));
        params.set("lng", String(lng));
      }
      try {
        const res = await fetch("/api/marketplace/locations?" + params, {
          signal: controller.signal,
        });
        if (!res.ok) throw new Error();
        const data = await res.json();
        if (!controller.signal.aborted) setPins(data.items);
      } catch {
        if (!controller.signal.aborted) setVenueError(true);
      } finally {
        if (!controller.signal.aborted) setLoading(false);
      }
    }
    void find();
    return () => controller.abort();
  }, [term, lat, lng, retry]);
  async function resolved(p: Place, signal: AbortSignal) {
    if (!["Pinned location", "Current location"].includes(p.name)) return p;
    try {
      const [hit] = await addresses("", p, signal, true);
      if (hit) return { ...p, name: hit.name, detail: hit.detail };
    } catch {
      /* Keep the device coordinates when no street address is available. */
    }
    return { ...p, detail: coords(p) };
  }
  async function locate() {
    if (!navigator.geolocation) {
      setError(
        "Device location is unavailable. Search for a place or choose on the map.",
      );
      return;
    }
    const signal = life.current!.signal;
    setError("");
    setLocating(true);
    try {
      const pos = await new Promise<GeolocationPosition>((ok, fail) =>
        navigator.geolocation.getCurrentPosition(ok, fail, { timeout: 10000 }),
      );
      if (signal.aborted) return;
      const p = await resolved(
        {
          name: "Current location",
          lat: pos.coords.latitude,
          lng: pos.coords.longitude,
          detail: "",
          tag: "",
          city: false,
        },
        signal,
      );
      if (!signal.aborted) {
        if (mapStart) openMap(p);
        else onChoose(p);
      }
    } catch {
      if (!signal.aborted)
        setError(
          "Could not get your current location. Search for a place or choose on the map.",
        );
    } finally {
      if (!signal.aborted) setLocating(false);
    }
  }
  function openMap(p: Place) {
    setPoint(p);
    setMapStart(p);
    setTag(p.tag);
    setDetail("");
    setError("");
  }
  async function confirmPin() {
    if (!point) return;
    const signal = life.current!.signal;
    setLocating(true);
    const p = await resolved(point, signal);
    if (!signal.aborted) {
      onChoose({
        ...p,
        tag,
        detail: [tag && detail.trim(), p.detail]
          .filter(Boolean)
          .join(" · ")
          .slice(0, 600),
      });
      setLocating(false);
    }
  }
  const pending = busy || locating;
  const groups = new Map<string, Venue[]>();
  for (const pin of pins) {
    if (
      !pin.locality ||
      (!city && !pin.locality.toLowerCase().includes(lookup.toLowerCase()))
    )
      continue;
    const group = groups.get(pin.locality) ?? [];
    group.push(pin);
    groups.set(pin.locality, group);
  }
  const matches = history.filter((p) =>
    [p.tag, p.name, p.detail]
      .join(" ")
      .toLowerCase()
      .includes(q.trim().toLowerCase()),
  );
  const pair = q.trim().match(/^(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)$/);
  const entered =
    pair &&
    placeSchema.safeParse({
      name: "Pinned location",
      lat: Number(pair[1]),
      lng: Number(pair[2]),
      detail: q.trim(),
    });
  const options = (list: Place[], select = onChoose) =>
    list.map((p, i) => (
      <Choice key={p.tag + p.name + coords(p) + i} p={p} onSelect={select} />
    ));
  return (
    <fieldset className="area-picker-body" disabled={pending}>
      {mapStart && point ? (
        <>
          <button
            type="button"
            className="area-back"
            onClick={() => setMapStart(null)}
          >
            Back to location search
          </button>
          <PinMap initial={mapStart} onMove={setPoint} />
          <strong>{point.name}</strong>
          <small>
            {coords(point)} · Tap or click the map to position the pin
          </small>
          <button type="button" className="area-row" onClick={locate}>
            <LocateFixed />
            Use current location
          </button>
          <div className="area-tags" aria-label="Save address as">
            {(["Home", "Work", "Other"] as const).map((label) => (
              <button
                type="button"
                key={label}
                aria-pressed={tag === label}
                onClick={() => setTag(tag === label ? "" : label)}
              >
                {label}
              </button>
            ))}
          </div>
          {tag && (
            <label>
              Address details (optional)
              <input
                value={detail}
                maxLength={100}
                onChange={(e) => setDetail(e.target.value)}
              />
            </label>
          )}
          <Button type="button" onClick={confirmPin}>
            {tag ? "Save and use location" : "Use this location"}
          </Button>
        </>
      ) : (
        <>
          <label className="area-search">
            <Search size={18} />
            <input
              type="search"
              aria-label="Search area, street or venue"
              placeholder="Search area, street or venue"
              autoComplete="off"
              maxLength={100}
              value={q}
              onChange={(e) => {
                setQ(e.target.value);
                setError("");
              }}
            />
          </label>
          {!q.trim() && (
            <Section title="Location options">
              <button type="button" className="area-row" onClick={locate}>
                <LocateFixed />
                <span>
                  <strong>Use current location</strong>
                  <small>Find openings around you</small>
                </span>
              </button>
              <button
                type="button"
                className="area-row"
                onClick={() =>
                  openMap(
                    active
                      ? { ...active, tag: "", detail: "" }
                      : pins[0]
                        ? venuePlace(pins[0])
                        : {
                            name: "Pinned location",
                            lat: defaultCentre[0],
                            lng: defaultCentre[1],
                            tag: "",
                            detail: "",
                            city: false,
                          },
                  )
                }
              >
                <MapPinned />
                <span>
                  <strong>Choose on map</strong>
                  <small>Drop a pin or save an address</small>
                </span>
              </button>
            </Section>
          )}
          {entered?.success && <Choice p={entered.data} onSelect={openMap} />}
          {matches.some((p) => p.tag) && (
            <Section title="Saved addresses">
              {options(matches.filter((p) => p.tag))}
            </Section>
          )}
          {matches.some((p) => !p.tag) && (
            <Section title="Recent locations">
              {matches
                .filter((p) => !p.tag)
                .map((p) => (
                  <Choice
                    key={p.name + coords(p)}
                    icon={<History size={17} />}
                    p={p}
                    onSelect={onChoose}
                  />
                ))}
            </Section>
          )}
          {lookup === q.trim() && streets.length > 0 && (
            <Section title="Areas and streets">
              {options(streets)}
              <small>
                ©{" "}
                <a
                  href="https://www.openstreetmap.org/copyright"
                  target="_blank"
                  rel="noreferrer"
                >
                  OpenStreetMap contributors
                </a>
              </small>
            </Section>
          )}
          {lookup === q.trim() && groups.size > 0 && (
            <Section title={city ? "Around " + city.name : "Neighbourhoods"}>
              {Array.from(groups, ([name, rows]) => (
                <Choice
                  key={name}
                  p={{
                    name,
                    lat: rows.reduce((s, v) => s + v.latitude, 0) / rows.length,
                    lng:
                      rows.reduce((s, v) => s + v.longitude, 0) / rows.length,
                    detail:
                      rows.length +
                      " listed " +
                      (rows.length === 1 ? "venue" : "venues"),
                    city: false,
                    tag: "",
                  }}
                  onSelect={onChoose}
                />
              ))}
            </Section>
          )}
          {lookup === q.trim() && pins.length > 0 && (
            <Section
              title={active && !lookup ? "Nearby venues" : "SlotSwap venues"}
            >
              {pins.map((v) => (
                <Choice
                  key={v.id}
                  icon={<Store size={17} />}
                  p={venuePlace(v)}
                  onSelect={openMap}
                />
              ))}
            </Section>
          )}
          {(loading || addressLoading || lookup !== q.trim()) && (
            <p role="status">Searching locations…</p>
          )}
          {venueError && (
            <button
              className="area-back"
              type="button"
              onClick={() => setRetry((n) => n + 1)}
            >
              Reload venue locations
            </button>
          )}
          {streetError && (
            <p role="status">
              Street search is unavailable. Choose on the map or search listed
              venues.
            </p>
          )}
          {!loading &&
            !addressLoading &&
            !pins.length &&
            !streets.length &&
            lookup === q.trim() &&
            !venueError && (
              <p>
                {lookup
                  ? "No matching places. Try another area or choose on the map."
                  : "No SlotSwap venues in this area yet."}
              </p>
            )}
          {q.trim() && (
            <button
              type="button"
              className="area-back"
              onClick={() =>
                openMap({
                  ...active,
                  name: active?.name ?? "Pinned location",
                  lat: biasLat ?? defaultCentre[0],
                  lng: biasLng ?? defaultCentre[1],
                  detail: "",
                  tag: "",
                  city: false,
                })
              }
            >
              Choose on map
            </button>
          )}
          {active && !q.trim() && (
            <button
              type="button"
              className="area-back"
              onClick={() => onChoose(null)}
            >
              Clear selected location
            </button>
          )}
        </>
      )}
      {error && <p role="alert">{error}</p>}
      {pending && (
        <p role="status">
          {locating ? "Finding location…" : "Updating location…"}
        </p>
      )}
    </fieldset>
  );
}
export function AreaPicker({
  variant = "header",
}: {
  variant?: "header" | "hero" | "filter" | "profile";
}) {
  const saved = useContext(AreaContext),
    path = usePathname(),
    params = useSearchParams(),
    router = useRouter();
  const [open, setOpen] = useState(false),
    [busy, setBusy] = useState(false),
    [error, setError] = useState("");
  const trigger = useRef<HTMLButtonElement>(null);
  let active = saved;
  if (
    path === "/marketplace" &&
    (params.has("location") || params.has("lat"))
  ) {
    const parsed = parseFilters(Object.fromEntries(params));
    if (parsed.success) {
      const f = parsed.data;
      const [lat, lng] = centre(f);
      active = {
        name:
          f.location === "Custom"
            ? "Pinned location"
            : f.location || "Pinned location",
        lat,
        lng,
        city:
          saved?.lat === lat && saved?.lng === lng
            ? saved.city
            : f.radius === 15,
      };
    }
  }
  async function select(p: Place | null) {
    if (busy) return;
    setBusy(true);
    setError("");
    try {
      const next =
        variant === "filter" && trigger.current?.form
          ? new URLSearchParams(
              Array.from(new FormData(trigger.current.form), ([key, v]) => [
                key,
                String(v),
              ]),
            )
          : new URLSearchParams(params);
      const oldRadius = Number(next.get("radius"));
      for (const k of ["page", "location", "lat", "lng", "radius"])
        next.delete(k);
      if (p) {
        const f = areaFilters(p);
        const radius =
          oldRadius > 0 && oldRadius !== (active?.city ? 15 : 8)
            ? oldRadius
            : f.radius;
        for (const [k, v] of Object.entries({ ...f, radius }))
          next.set(k, String(v));
      }
      await chooseArea(p);
      if (p) remember(p);
      setOpen(false);
      if (path === "/marketplace")
        router.replace("/marketplace" + (next.size ? "?" + next : ""), {
          scroll: false,
        });
    } catch {
      setError("Could not update your location. Try again.");
    } finally {
      setBusy(false);
    }
  }
  return (
    <Dialog
      open={open}
      onOpenChange={(v) => {
        if (!busy) {
          setOpen(v);
          setError("");
        }
      }}
    >
      <DialogTrigger
        ref={trigger}
        type="button"
        className={"location-trigger area-trigger area-" + variant}
        aria-label={
          (variant === "filter" ? "Search from" : "Select location") +
          (active ? ", " + active.name : "")
        }
      >
        <MapPin size={16} />
        <span>{active?.name || "Choose location"}</span>
      </DialogTrigger>
      <DialogContent className="area-dialog" aria-describedby={undefined}>
        <DialogTitle>Select a location</DialogTitle>
        <div className="area-scroll">
          {open && (
            <LocationSearch active={active} busy={busy} onChoose={select} />
          )}
          {error && <p role="alert">{error}</p>}
        </div>
      </DialogContent>
    </Dialog>
  );
}
