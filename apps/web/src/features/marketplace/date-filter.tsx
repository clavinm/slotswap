"use client";

import { Temporal } from "@js-temporal/polyfill";
import { motion } from "framer-motion";
import { CalendarDays, ChevronLeft, ChevronRight } from "lucide-react";
import { Popover } from "radix-ui";
import { useId, useRef, useState, type KeyboardEvent } from "react";
import { useSurfaceMotion } from "@/components/ui/surface-motion";
import "./date-filter.css";

const weekdays = [
  ["Sun", "Sunday"],
  ["Mon", "Monday"],
  ["Tue", "Tuesday"],
  ["Wed", "Wednesday"],
  ["Thu", "Thursday"],
  ["Fri", "Friday"],
  ["Sat", "Saturday"],
];

function dateStep(event: KeyboardEvent, date: Temporal.PlainDate) {
  switch (event.key) {
    case "ArrowLeft":
      return date.subtract({ days: 1 });
    case "ArrowRight":
      return date.add({ days: 1 });
    case "ArrowUp":
      return date.subtract({ weeks: 1 });
    case "ArrowDown":
      return date.add({ weeks: 1 });
    case "Home":
      return date.subtract({ days: date.dayOfWeek % 7 });
    case "End":
      return date.add({ days: 6 - (date.dayOfWeek % 7) });
    case "PageUp":
      return date.subtract(event.shiftKey ? { years: 1 } : { months: 1 });
    case "PageDown":
      return date.add(event.shiftKey ? { years: 1 } : { months: 1 });
  }
}

export function DateFilter({
  defaultValue,
  modal,
}: {
  defaultValue?: string;
  modal: boolean;
}) {
  const id = useId();
  const [value, setValue] = useState(defaultValue ?? "");
  const [open, setOpen] = useState(false);
  const [today, setToday] = useState<Temporal.PlainDate>();
  const [active, setActive] = useState<Temporal.PlainDate>();
  const dayButton = useRef<HTMLButtonElement>(null);
  const animation = useSurfaceMotion();
  const selected = value ? Temporal.PlainDate.from(value) : undefined;
  const month = active?.with({ day: 1 });
  const offset = month ? month.dayOfWeek % 7 : 0;
  const weeks = month ? Math.ceil((offset + month.daysInMonth) / 7) : 0;

  function changeOpen(next: boolean) {
    if (next) {
      const current = Temporal.Now.plainDateISO();
      setToday(current);
      setActive(selected ?? current);
    }
    setOpen(next);
  }

  function choose(date?: Temporal.PlainDate) {
    setValue(date?.toString() ?? "");
    setOpen(false);
  }

  function moveFocus(event: KeyboardEvent, date: Temporal.PlainDate) {
    const next = dateStep(event, date);
    if (!next) return;
    event.preventDefault();
    if (next.year < 1 || next.year > 9999) return;
    setActive(next);
    requestAnimationFrame(() => dayButton.current?.focus());
  }

  return (
    <div className="date-filter">
      <label htmlFor={id}>Appointment date</label>
      <input type="hidden" name="date" value={value} />
      <Popover.Root open={open} onOpenChange={changeOpen} modal={modal}>
        <Popover.Trigger
          id={id}
          type="button"
          className="date-filter-trigger"
          aria-label={`Appointment date, ${selected?.toLocaleString("en-IN", { dateStyle: "long" }) ?? "any date"}`}
        >
          <span>
            {selected?.toLocaleString("en-IN", {
              day: "numeric",
              month: "short",
              year: "numeric",
            }) ?? "Any date"}
          </span>
          <span className="date-filter-icon">
            <CalendarDays size={16} aria-hidden />
          </span>
        </Popover.Trigger>
        <Popover.Portal>
          {active && month && (
            <Popover.Content
              asChild
              className="choice-panel date-filter-panel"
              aria-label="Choose an appointment date"
              align="start"
              sideOffset={8}
              collisionPadding={10}
              onOpenAutoFocus={(event) => {
                event.preventDefault();
                dayButton.current?.focus();
              }}
            >
              <motion.div {...animation}>
                <div className="date-filter-header">
                  <h2 id={`${id}-month`} aria-live="polite">
                    {month.toLocaleString("en-IN", {
                      month: "long",
                      year: "numeric",
                    })}
                  </h2>
                  <div className="date-filter-navigation">
                    <button
                      type="button"
                      aria-label="Previous month"
                      disabled={month.year === 1 && month.month === 1}
                      onClick={() => setActive(active.subtract({ months: 1 }))}
                    >
                      <ChevronLeft size={17} aria-hidden />
                    </button>
                    <button
                      type="button"
                      aria-label="Next month"
                      disabled={month.year === 9999 && month.month === 12}
                      onClick={() => setActive(active.add({ months: 1 }))}
                    >
                      <ChevronRight size={17} aria-hidden />
                    </button>
                  </div>
                </div>
                <div className="date-filter-days">
                  <table role="grid" aria-labelledby={`${id}-month`}>
                    <thead>
                      <tr>
                        {weekdays.map(([short, full]) => (
                          <th key={full} scope="col" abbr={full}>
                            {short}
                          </th>
                        ))}
                      </tr>
                    </thead>
                    <tbody>
                      {Array.from({ length: weeks }, (_, week) => (
                        <tr key={week}>
                          {weekdays.map(([, weekday], column) => {
                            const day = week * 7 + column - offset + 1;
                            if (day < 1 || day > month.daysInMonth)
                              return <td key={weekday} />;
                            const date = month.with({ day });
                            const focused = day === active.day;
                            return (
                              <td
                                key={weekday}
                                aria-selected={selected?.equals(date) ?? false}
                              >
                                <button
                                  ref={focused ? dayButton : undefined}
                                  type="button"
                                  aria-label={date.toLocaleString("en-IN", {
                                    dateStyle: "full",
                                  })}
                                  aria-current={
                                    today?.equals(date) ? "date" : undefined
                                  }
                                  tabIndex={focused ? 0 : -1}
                                  onKeyDown={(event) => moveFocus(event, date)}
                                  onClick={() => choose(date)}
                                >
                                  {day}
                                </button>
                              </td>
                            );
                          })}
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
                <div className="date-filter-footer">
                  <button type="button" onClick={() => choose()}>
                    Clear date
                  </button>
                  <button type="button" onClick={() => choose(today)}>
                    Today
                  </button>
                </div>
              </motion.div>
            </Popover.Content>
          )}
        </Popover.Portal>
      </Popover.Root>
    </div>
  );
}
