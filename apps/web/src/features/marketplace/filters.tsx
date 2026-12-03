"use client";
import { useState } from "react";
import Link from "next/link";
import { LocateFixed, Search, SlidersHorizontal } from "lucide-react";
import { Button } from "@/components/ui/button";
import { places, type Filters } from "./query";
export function FilterForm({
  f,
  categories,
}: {
  f: Filters;
  categories: string[];
}) {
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
  return (
    <form
      action="/marketplace"
      className="market-filters"
      aria-label="Marketplace filters"
    >
      <div className="search-line">
        <label>
          <Search size={18} />
          <span className="sr-only">Search appointments</span>
          <input
            name="q"
            type="search"
            placeholder="Search a business, service or neighbourhood"
            maxLength={100}
            defaultValue={f.q}
          />
        </label>
        <Button type="submit">Search</Button>
      </div>
      <input type="hidden" name="view" value={f.view} />
      <div className="market-controls">
        <label>
          Category
          <select name="category" defaultValue={f.category}>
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
        <Link href="/marketplace">Reset filters</Link>
      </div>
    </form>
  );
}
