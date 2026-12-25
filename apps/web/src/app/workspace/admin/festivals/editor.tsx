"use client";

import Image from "next/image";
import { useState, type CSSProperties, type FormEvent } from "react";
import {
  Check,
  RotateCcw,
  Search,
  Mic,
  Bell,
  CircleUserRound,
} from "lucide-react";
import {
  calendarIssue,
  destinations,
  type Festival,
} from "@/features/festivals/calendar";

function status(event: Festival, today: string) {
  if (!event.enabled) return "Paused";
  if (today < event.start) return "Scheduled";
  return today > event.end ? "Ended" : "Live";
}

function Preview({ event }: { event: Festival }) {
  const [play, setPlay] = useState(0);
  const [first, ...rest] = event.headline.trim().split(/\s+/);
  const lines = rest.length ? [first, rest.join(" ")] : [first];
  const width = (word: string) =>
    Array.from(word).reduce(
      (sum, char) =>
        sum +
        (/[ilI.! ]/.test(char) ? 0.33 : /[MWmw]/.test(char) ? 0.95 : 0.61),
      0,
    );
  const size = Math.min(
    lines.length === 1 ? 14 : 10.65,
    53.3 / Math.max(...lines.map(width)),
  );
  const src = (suffix: string) =>
    "/festivals/" + event.id + "-" + suffix + ".webp";
  return (
    <section className="fest-preview">
      <div className="fest-between">
        <h2>App preview</h2>
        <button type="button" onClick={() => setPlay((n) => n + 1)}>
          <RotateCcw size={15} /> Replay
        </button>
      </div>
      <div
        className="fest-phone"
        style={
          {
            "--sky": event.sky,
            "--gold": event.gold,
          } as CSSProperties
        }
        aria-hidden="true"
      >
        <div className="fest-bar">
          <span>ϟ</span>Mangaluru
          <Bell size={17} />
          <CircleUserRound size={20} />
        </div>
        <div className="fest-search">
          <Search size={16} />
          Find a venue
          <Mic size={17} />
        </div>
        <div key={event.id + play} className="fest-shot">
          <Image
            unoptimized
            src={src("sky")}
            width={1200}
            height={675}
            alt=""
            className="paper-layer"
          />
          <Image
            unoptimized
            src="/festivals/clouds.webp"
            width={1200}
            height={675}
            alt=""
            className="paper-layer paper-clouds"
          />
          {event.id === "christmas" && <div className="paper-snow" />}
          <Image
            unoptimized
            src={src("town")}
            width={1200}
            height={675}
            alt=""
            className="paper-layer paper-town"
          />
          <div className="paper-street">
            <Image
              unoptimized
              src={src("street")}
              width={1200}
              height={675}
              alt=""
            />
            <i />
            <i />
            <i />
          </div>
          {["left", "right"].map((side) => (
            <Image
              key={side}
              unoptimized
              src={src("pendant")}
              width={240}
              height={360}
              alt=""
              className={"paper-hanging paper-" + side}
            />
          ))}
          <div className="fest-title" style={{ fontSize: size + "cqw" }}>
            {lines.map((line, i) => (
              <span key={i}>{line}</span>
            ))}
          </div>
          <span
            className="fest-pill"
            style={{
              fontSize: Math.min(3.85, 42 / width(event.button)) + "cqw",
            }}
          >
            {event.button}
          </span>
          <span className="fest-dots">
            {Array.from({ length: 10 }, (_, i) => (
              <i key={i} />
            ))}
          </span>
        </div>
      </div>
      <div className="fest-icon">
        <Image
          unoptimized
          alt=""
          width={60}
          height={60}
          src={"/festivals/" + event.id + "-icon.png"}
        />
        <div>
          <b>{event.name} icon</b>
          <p>
            {event.icon
              ? "Android switches automatically when the app opens. iPhone users can choose it in Account."
              : "The seasonal launcher icon is turned off."}
          </p>
        </div>
      </div>
    </section>
  );
}

export function FestivalEditor({
  initial,
  today,
}: {
  initial: { revision: number; events: Festival[] };
  today: string;
}) {
  const [calendar, setCalendar] = useState(initial);
  const [draft, setDraft] = useState(
    initial.events.find((event) => status(event, today) === "Live") ??
      initial.events[0],
  );
  const [pending, setPending] = useState(false);
  const [notice, setNotice] = useState("");
  const original = calendar.events.find((item) => item.id === draft.id)!;
  const dirty = draft !== original;
  const events = calendar.events.map((event) =>
    event.id === draft.id ? draft : event,
  );
  const issue = calendarIssue(events);
  function update(patch: Partial<Festival>) {
    setDraft({ ...draft, ...patch });
    setNotice("");
  }
  async function save(e: FormEvent) {
    e.preventDefault();
    if (pending || issue || !dirty) return;
    setPending(true);
    setNotice("");
    const { id, headline, button, start, end, enabled, icon, destination } =
      draft;
    const fields = {
      headline: headline.trim(),
      button: button.trim(),
      start,
      end,
      enabled,
      icon,
      destination,
    };
    try {
      const response = await fetch("/api/workspace/admin/festivals", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "Idempotency-Key": crypto.randomUUID(),
        },
        body: JSON.stringify({ revision: calendar.revision, id, fields }),
      });
      const data = await response.json();
      if (!response.ok) {
        setNotice(data.error || "Could not save. Please try again.");
        return;
      }
      const saved = { ...draft, ...fields };
      setCalendar({
        revision: data.count,
        events: events.map((event) => (event.id === id ? saved : event)),
      });
      setDraft(saved);
      setNotice(data.message);
    } catch {
      setNotice("Could not reach the server. Please try again.");
    } finally {
      setPending(false);
    }
  }
  return (
    <div className="fest-grid">
      <nav aria-label="Festivals">
        {calendar.events.map((event) => (
          <button
            key={event.id}
            type="button"
            aria-current={draft.id === event.id ? "true" : undefined}
            disabled={pending || dirty}
            onClick={() => {
              setDraft(event);
              setNotice("");
            }}
          >
            <Image
              alt=""
              width={44}
              height={44}
              unoptimized
              src={"/festivals/" + event.id + ".webp"}
            />
            <span>
              {event.name}
              <small data-state={status(event, today)}>
                {status(event, today)}
              </small>
            </span>
            {draft.id === event.id && <Check size={17} />}
          </button>
        ))}
      </nav>
      <form onSubmit={save}>
        <fieldset disabled={pending}>
          <div className="fest-between">
            <h2>{draft.name}</h2>
            <label className="fest-switch">
              <input
                type="checkbox"
                checked={draft.enabled}
                onChange={(e) => update({ enabled: e.target.checked })}
              />
              Enabled
            </label>
          </div>
          <div>
            <div className="fest-dates">
              <label>
                Start date
                <input
                  required
                  type="date"
                  value={draft.start}
                  onChange={(e) => update({ start: e.target.value })}
                />
              </label>
              <label>
                End date
                <input
                  required
                  type="date"
                  value={draft.end}
                  onChange={(e) => update({ end: e.target.value })}
                />
              </label>
            </div>
            <p>Both dates are included, in India time (IST).</p>
            <p>
              The {draft.name} theme applies to the app launch, all home
              banners, navigation and colours. The launcher icon is optional.
            </p>
          </div>
          <label>
            Banner headline
            <input
              required
              maxLength={32}
              value={draft.headline}
              onChange={(e) => update({ headline: e.target.value })}
            />
          </label>
          <label>
            Button text
            <input
              required
              maxLength={26}
              value={draft.button}
              onChange={(e) => update({ button: e.target.value })}
            />
          </label>
          <label>
            Button opens
            <select
              value={draft.destination}
              onChange={(e) => update({ destination: e.target.value })}
            >
              {destinations.map((d) => (
                <option key={d}>{d}</option>
              ))}
            </select>
          </label>
          <label className="fest-switch">
            <input
              type="checkbox"
              checked={draft.icon}
              onChange={(e) => update({ icon: e.target.checked })}
            />
            Use festival app icon
          </label>
          <div className="fest-actions">
            <button
              className="fest-save"
              disabled={
                !dirty ||
                !!issue ||
                !draft.headline.trim() ||
                !draft.button.trim()
              }
            >
              {pending ? "Saving…" : "Save changes"}
            </button>
            {dirty && (
              <button
                type="button"
                onClick={() => {
                  setDraft(original);
                  setNotice("");
                }}
              >
                Discard
              </button>
            )}
          </div>
          <span role="status">
            {issue ||
              notice ||
              (dirty ? "Save or discard before switching festivals." : "")}
          </span>
        </fieldset>
      </form>
      <Preview event={draft} />
    </div>
  );
}
