"use client";
import { useState, useEffect, useSyncExternalStore } from "react";
import Link from "next/link";
import { LocateFixed, Search, SlidersHorizontal } from "lucide-react";
import { Button } from "@/components/ui/button";
import {
  Dialog,
  DialogTrigger,
  DialogContent,
  DialogTitle,
  DialogDescription,
} from "@/components/ui/dialog";
import { places, marketHref, detailHref, type Filters } from "./query";
function subscribe(notify: () => void) {
  const m = window.matchMedia("(max-width:700px)");
  m.addEventListener("change", notify);
  return () => m.removeEventListener("change", notify);
}
export function FilterForm({
  f,
  categories,
}: {
  f: Filters;
  categories: string[];
}) {
  const narrow = useSyncExternalStore(
    subscribe,
    () => window.matchMedia("(max-width:700px)").matches,
    () => false,
  );
  const [query, setQuery] = useState(f.q),
    [focused, setFocused] = useState(false);
  const [matches, setMatches] = useState<
    { id: string; branchId: string; businessId: string; business: string }[]
  >([]);
  useEffect(() => {
    const controller = new AbortController();
    if (!focused || query.trim().length < 2 || query.trim() === f.q) return;
    const timer = setTimeout(async () => {
      try {
        const r = await fetch(
          marketHref(f, { q: query.trim(), page: 1 }).replace(
            "/marketplace",
            "/api/marketplace",
          ),
          { signal: controller.signal },
        );
        if (r.ok) {
          const res = await r.json();
          if (!controller.signal.aborted) setMatches(res.items.slice(0, 3));
        }
      } catch {
        /* The standard search form remains available. */
      }
    }, 350);
    return () => {
      clearTimeout(timer);
      controller.abort();
    };
  }, [f, query, focused]);
  const [location, setLocation] = useState(f.location);
  const [lat, setLat] = useState(f.lat?.toString() ?? ""),
    [lng, setLng] = useState(f.lng?.toString() ?? "");
  const [message, setMessage] = useState("");
  function locate() {
    if (!navigator.geolocation) {
      setMessage(
        "Location is unavailable. Choose a neighbourhood or enter coordinates.",
      );
      return;
    }
    setMessage("Finding your approximate location…");
    navigator.geolocation.getCurrentPosition(
      ({ coords }) => {
        setLocation("Custom");
        setLat(coords.latitude.toFixed(3));
        setLng(coords.longitude.toFixed(3));
        setMessage("Approximate location ready. Apply filters to search.");
      },
      () =>
        setMessage(
          "Location unavailable. Choose a neighbourhood or enter coordinates.",
        ),
      { enableHighAccuracy: false, timeout: 8000 },
    );
  }
  const searchBox = (
    <div
      className="search-line"
      onBlur={(e) => {
        if (!e.currentTarget.contains(e.relatedTarget)) setFocused(false);
      }}
    >
      <label>
        <Search size={18} />
        <span className="sr-only">Search appointments</span>
        <input
          id="search-appointments"
          type="search"
          name="q"
          value={query}
          onFocus={() => setFocused(true)}
          onKeyDown={(e) => {
            if (e.key === "Escape") setFocused(false);
          }}
          onChange={(e) => {
            setQuery(e.target.value);
            setMatches([]);
            setFocused(true);
          }}
          placeholder="Find a venue"
          maxLength={100}
        />
      </label>
      <Button type="submit" className="search-submit" aria-label="Search">
        <Search size={17} aria-hidden /> <span>Search</span>
      </Button>
      {focused && matches.length > 0 && (
        <ul className="suggestions" aria-label="Matching appointments">
          {matches.map((m) => (
            <li key={m.id}>
              <Link href={detailHref(m)}>{m.business}</Link>
            </li>
          ))}
        </ul>
      )}
    </div>
  );
  const controls = (
    <>
      <input type="hidden" name="view" value={f.view} />
      <div className="market-controls">
        <label>
          <span id="market-category-label">Category</span>
          <select
            aria-labelledby="market-category-label"
            name="category"
            defaultValue={f.category}
          >
            <option value="">All categories</option>
            {categories.map((n) => (
              <option key={n}>{n}</option>
            ))}
          </select>
        </label>
        <label>
          Appointment date
          <input type="date" name="date" defaultValue={f.date} />
        </label>
        <label>
          Sort by
          <select name="sort" defaultValue={f.sort}>
            <option value="soonest">Soonest first</option>
            <option value="price">Lowest price</option>
            <option value="discount">Biggest discount</option>
            <option value="distance">Nearest first</option>
          </select>
        </label>
      </div>
      <details
        className="advanced-filters"
        open={
          Boolean(
            f.min !== undefined ||
            f.max !== undefined ||
            f.discount ||
            f.radius ||
            f.location !== "Mangaluru",
          ) || undefined
        }
      >
        <summary>
          <SlidersHorizontal size={16} /> Price, discount and location
        </summary>
        <div className="market-controls">
          <label>
            Minimum price (₹)
            <input
              type="number"
              min="0"
              step=".01"
              name="min"
              defaultValue={f.min}
            />
          </label>
          <label>
            Maximum price (₹)
            <input
              type="number"
              min="0"
              step=".01"
              name="max"
              defaultValue={f.max}
            />
          </label>
          <label>
            Minimum discount (%)
            <input
              name="discount"
              type="number"
              min="0"
              max="100"
              defaultValue={f.discount}
            />
          </label>
          <label>
            Search from
            <select
              name="location"
              value={location}
              onChange={(e) =>
                setLocation(e.target.value as Filters["location"])
              }
            >
              {Object.keys(places).map((p) => (
                <option key={p}>{p}</option>
              ))}
              <option value="Custom">Enter coordinates</option>
            </select>
          </label>
          <label>
            Radius (km)
            <input
              type="number"
              name="radius"
              min=".01"
              max="500"
              step=".01"
              defaultValue={f.radius}
              placeholder="Any distance"
            />
          </label>
          {location === "Custom" && (
            <>
              <label>
                Latitude
                <input
                  required
                  name="lat"
                  type="number"
                  min="-90"
                  max="90"
                  step="any"
                  value={lat}
                  onChange={(e) => setLat(e.target.value)}
                />
              </label>
              <label>
                Longitude
                <input
                  required
                  name="lng"
                  type="number"
                  min="-180"
                  max="180"
                  step="any"
                  value={lng}
                  onChange={(e) => setLng(e.target.value)}
                />
              </label>
            </>
          )}
        </div>
        <button type="button" className="market-text" onClick={locate}>
          <LocateFixed size={16} />
          Use my location
        </button>
        {message && <p role="status">{message}</p>}
      </details>
      <div className="market-controls-end">
        <Button type="submit" variant="outline">
          Apply filters
        </Button>
        <Link className="action-link muted-action" href="/marketplace">
          Reset filters
        </Link>
      </div>
    </>
  );
  const params = new URL(marketHref(f), "http://local").searchParams;
  return (
    <Dialog>
      <form
        action="/marketplace"
        className="market-filters responsive-filters"
        aria-label="Marketplace filters"
      >
        {narrow &&
          Array.from(params)
            .filter(([k]) => k !== "q" && k !== "page")
            .map(([k, v]) => (
              <input type="hidden" key={k} name={k} value={v} />
            ))}
        {searchBox}
        {!narrow && <div className="desktop-filter-controls">{controls}</div>}
        <DialogTrigger className="filter-launch" type="button">
          <SlidersHorizontal size={18} /> Filters
        </DialogTrigger>
      </form>
      {narrow && (
        <DialogContent className="filter-sheet">
          <DialogTitle>Filter appointments</DialogTitle>
          <DialogDescription>
            Choose the time, price and neighbourhood that work for you.
          </DialogDescription>
          <form action="/marketplace" className="market-filters">
            <input name="q" type="hidden" value={query} />
            {controls}
          </form>
        </DialogContent>
      )}
    </Dialog>
  );
}
