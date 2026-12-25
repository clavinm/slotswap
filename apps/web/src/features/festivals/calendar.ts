import catalogue from "./catalogue.json";

export const destinations = [
  "All openings",
  "Sports courts",
  "Salons",
  "Gaming centres",
  "Studios",
  "Coworking",
  "Fitness",
  "Restaurants",
  "Hotels",
] as const;

export const templates = catalogue.map((entry) => ({
  ...entry,
  enabled: true,
  icon: true,
  destination: "All openings",
}));
export type Festival = (typeof templates)[number];

export function indiaDate(date = new Date()) {
  return new Intl.DateTimeFormat("sv-SE", {
    timeZone: "Asia/Kolkata",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).format(date);
}

export function calendarIssue(events: Festival[]) {
  const enabled = events
    .filter((event) => event.enabled)
    .sort((a, b) => a.start.localeCompare(b.start));
  for (const event of events) {
    if (!event.start || !event.end || event.start > event.end)
      return "Choose an end date on or after the start date.";
  }
  for (let i = 1; i < enabled.length; i++) {
    if (enabled[i - 1].end >= enabled[i].start)
      return (
        enabled[i - 1].name +
        " and " +
        enabled[i].name +
        " overlap. Choose separate dates or turn one off."
      );
  }
  return null;
}
