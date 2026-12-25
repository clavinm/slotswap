import { describe, expect, it } from "vitest";
import { calendarIssue, indiaDate, templates } from "./calendar";

describe("festival schedule", () => {
  it("uses India midnight even when the server runs in UTC", () => {
    expect(indiaDate(new Date("2026-12-31T18:29:59Z"))).toBe("2026-12-31");
    expect(indiaDate(new Date("2026-12-31T18:30:00Z"))).toBe("2027-01-01");
  });

  it("allows a one-day event but keeps the end date exclusive to its campaign", () => {
    expect(calendarIssue(templates)).toBeNull();
    const [first, second] = templates;
    const clash = { ...second, start: first.end, end: first.end };
    expect(calendarIssue([clash])).toBeNull();
    expect(calendarIssue([clash, first])).toMatch(/overlap/);
    expect(calendarIssue([clash, { ...first, enabled: false }])).toBeNull();
    expect(calendarIssue([{ ...second, end: first.start }])).toMatch(
      /end date/,
    );
  });
});
