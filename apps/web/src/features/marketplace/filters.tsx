"use client";
import { Picker } from "@/components/ui/picker";
import { useState, useEffect, useRef, useSyncExternalStore } from "react";
import { useRouter } from "next/navigation";
import Link from "next/link";
import { AreaPicker } from "../location/picker";
import { DateFilter } from "./date-filter";
import { Search, SlidersHorizontal } from "lucide-react";
import { Button } from "@/components/ui/button";
import {
  Dialog,
  DialogTrigger,
  DialogContent,
  DialogTitle,
  DialogDescription,
} from "@/components/ui/dialog";
import { marketHref, type Filters } from "./query";
import { Photo } from "./photos";
import { VoiceSearch } from "./voice-search";
import { prepareSearch, trackSearchEvent } from "./submit-search";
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
  const router = useRouter();
  const narrow = useSyncExternalStore(
    subscribe,
    () => window.matchMedia("(max-width:700px)").matches,
    () => false,
  );
  const [query, setQuery] = useState(f.q),
    [focused, setFocused] = useState(false);
  const [matches, setMatches] = useState<
    { group: string; label: string; category?: string | null }[]
  >([]);
  const [active, setActive] = useState(-1);
  const choseSort = useRef(false);
  const form = useRef<HTMLFormElement>(null);
  const submission = useRef(0);
  async function submit(value: string, source: "text" | "voice" = "text") {
    const token = ++submission.current;
    setFocused(false);
    setQuery(value);
    const params = new URLSearchParams();
    if (form.current)
      for (const [k, v] of new FormData(form.current))
        if (typeof v === "string" && v) params.set(k, v);
    if (
      value.trim() &&
      !choseSort.current &&
      !new URLSearchParams(location.search).has("sort") &&
      params.get("sort") === "soonest"
    )
      params.set("sort", "relevance");
    if (value !== f.q) params.delete("omit");
    if (value.trim()) params.set("q", value.trim());
    else params.delete("q");
    await prepareSearch(value, source);
    if (submission.current === token)
      router.push("/marketplace?" + params, { scroll: false });
  }
  function chooseSuggestion(label: string) {
    trackSearchEvent("suggestionSelected");
    void submit(label);
  }
  useEffect(
    () => () => {
      submission.current++;
    },
    [],
  );
  useEffect(() => {
    if (!focused) return;
    const controller = new AbortController();
    const timer = setTimeout(async () => {
      try {
        const r = await fetch(
          "/api/search/suggestions?q=" + encodeURIComponent(query.trim()),
          { signal: controller.signal },
        );
        if (!r.ok) return;
        const data = await r.json();
        if (!controller.signal.aborted)
          setMatches(data.suggestions.slice(0, 8));
      } catch {}
    }, 200);
    return () => {
      clearTimeout(timer);
      controller.abort();
    };
  }, [query, focused]);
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
          role="combobox"
          aria-autocomplete="list"
          aria-expanded={focused && matches.length > 0}
          aria-controls="catalogue-suggestions"
          aria-activedescendant={
            focused && active >= 0 ? "catalogue-option-" + active : undefined
          }
          autoComplete="off"
          type="search"
          name="q"
          value={query}
          onFocus={() => setFocused(true)}
          onKeyDown={(e) => {
            if (e.nativeEvent.isComposing) return;
            if (e.key === "Escape") {
              setFocused(false);
              setActive(-1);
            }
            if (matches.length && focused) {
              if (e.key === "ArrowDown" || e.key === "ArrowUp") {
                e.preventDefault();
                setActive(
                  (i) =>
                    (i + (e.key === "ArrowDown" ? 1 : -1) + matches.length) %
                    matches.length,
                );
              }
              if (e.key === "Enter" && active >= 0) {
                e.preventDefault();
                chooseSuggestion(matches[active].label);
              }
            }
          }}
          onChange={(e) => {
            submission.current++;
            setActive(-1);
            setQuery(e.target.value);
            setMatches([]);
            setFocused(true);
          }}
          placeholder="Find a venue"
          maxLength={100}
        />
      </label>
      <VoiceSearch onSearch={(q) => submit(q, "voice")} />
      <Button type="submit" className="search-submit" aria-label="Search">
        <Search size={17} aria-hidden /> <span>Search</span>
      </Button>
      {focused && matches.length > 0 && (
        <ul
          id="catalogue-suggestions"
          role="listbox"
          className="suggestions"
          aria-label="Matching appointments"
        >
          {matches.map((m, i) => {
            const start = m.label.toLowerCase().indexOf(query.toLowerCase());
            return (
              <li
                key={m.group + m.label}
                id={"catalogue-option-" + i}
                role="option"
                aria-selected={i === active}
                onMouseDown={(e) => e.preventDefault()}
                onClick={() => chooseSuggestion(m.label)}
              >
                <span className="suggestion-art" aria-hidden>
                  {m.category &&
                  ["Sports courts", "Salons", "Gaming centres"].includes(
                    m.category,
                  ) ? (
                    <Photo
                      category={m.category}
                      identity={m.label}
                      sizes="40px"
                    />
                  ) : (
                    <Search size={17} />
                  )}
                </span>
                <span className="suggestion-caption">
                  {start < 0 || !query ? (
                    m.label
                  ) : (
                    <>
                      {m.label.slice(0, start)}
                      <strong>
                        {m.label.slice(start, start + query.length)}
                      </strong>
                      {m.label.slice(start + query.length)}
                    </>
                  )}
                  <small>{m.group}</small>
                </span>
                <Search size={16} aria-hidden />
              </li>
            );
          })}
        </ul>
      )}
    </div>
  );
  const controls = (
    <>
      {f.omit && query === f.q && (
        <input type="hidden" name="omit" value={f.omit} />
      )}
      <input type="hidden" name="view" value={f.view} />
      <div className="market-controls">
        <label>
          Category
          <Picker
            label="Category"
            name="category"
            defaultValue={f.category}
            options={[
              { value: "", label: "All categories" },
              ...categories.map((name) => ({ value: name, label: name })),
            ]}
          />
        </label>
        <DateFilter defaultValue={f.date} modal={narrow} />
        <label>
          Sort by
          <Picker
            label="Sort by"
            name="sort"
            onValueChange={() => {
              choseSort.current = true;
            }}
            defaultValue={f.sort}
            options={[
              { value: "relevance", label: "Most relevant" },
              { value: "rating", label: "Top rated" },
              { value: "popular", label: "Most booked" },
              { value: "soonest", label: "Soonest first" },
              { value: "price", label: "Lowest price" },
              { value: "discount", label: "Biggest discount" },
              { value: "distance", label: "Nearest first" },
            ]}
          />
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
            f.location,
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
            Minimum capacity
            <input
              type="number"
              min="1"
              max="10000"
              name="capacity"
              defaultValue={f.capacity}
            />
          </label>
          <label>
            Minimum rating
            <input
              type="number"
              min="0"
              max="5"
              step=".1"
              name="minRating"
              defaultValue={f.minRating}
            />
          </label>
          <div className="area-filter-field">
            <span>Search from</span>
            <AreaPicker variant="filter" />
            <input name="location" type="hidden" value={f.location} />
            <input name="lat" type="hidden" value={f.lat ?? ""} />
            <input name="lng" type="hidden" value={f.lng ?? ""} />
          </div>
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
        </div>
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
        ref={form}
        onSubmit={(e) => {
          e.preventDefault();
          void submit(query);
        }}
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
