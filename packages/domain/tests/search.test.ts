import { expect, it } from "vitest";
import {
  correctWord,
  intentSchema,
  normalize,
  parseIntent,
  reciprocalRank,
  spokenQuery,
  termsFor,
} from "../search/intent";
import {
  allowedModels,
  selectedModel,
  settingsSchema,
} from "../search/settings";
it("keeps the explicit constraints of a compound booking request", () => {
  const result = parseIntent(
    "Find an indoor badminton court for four people tonight within 5 km under ₹500 with at least 20% discount",
  );
  expect(result).toMatchObject({
    keywords: "indoor badminton court",
    minimumCapacity: 4,
    day: "today",
    afterMinute: 1080,
    radiusKm: 5,
    maxPricePaise: 50000,
    minDiscountBps: 2000,
    nearMe: true,
  });
  expect(intentSchema.safeParse(result).success).toBe(true);
});
it.each([
  ["badmintn", "badminton"],
  ["badmiton", "badminton"],
  ["footbal", "football"],
  ["futbal", "football"],
  ["saloon", "salon"],
  ["hairct", "haircut"],
  ["manglore", "mangalore"],
  ["swming", "swimming"],
  ["turff", "turf"],
])("corrects %s without a provider", (q, expected) =>
  expect(parseIntent(q).keywords).toBe(expected),
);
it("preserves Indian-script text and normalizes full-width input", () => {
  expect(normalize(" Ｃｏｕｒｔ ")).toBe("court");
  expect(parseIntent("ಮಂಗಳೂರು").keywords).toBe("ಮಂಗಳೂರು");
});
it("understands time, proximity, capacity and local calendar boundaries", () => {
  expect(parseIntent("football with five friends before 12 am")).toMatchObject({
    minimumCapacity: 6,
    beforeMinute: 0,
    keywords: "football",
  });
  expect(parseIntent("courts within the next two hours")).toMatchObject({
    withinMinutes: 120,
  });
  expect(parseIntent("after 12 pm tomorrow within 3 km")).toMatchObject({
    afterMinute: 720,
    day: "tomorrow",
    radiusKm: 3,
  });
});
it("combines list ranks once per document and applies stable tie breaking", () => {
  expect(
    reciprocalRank([
      ["a", "b", "a"],
      ["b", "c"],
    ]),
  ).toEqual(["b", "a", "c"]);
  expect(termsFor("constructor")).toEqual(["constructor"]);
  expect(termsFor("shuttle")).toContain("badminton");
});
it("rejects invalid intent and out-of-range admin controls", () => {
  expect(
    intentSchema.safeParse({ ...parseIntent("haircut"), afterMinute: 1500 })
      .success,
  ).toBe(false);
  expect(settingsSchema.safeParse({ trendThreshold: 1 }).success).toBe(false);
});
it("keeps requested ordering and recognizes local names", () => {
  expect(parseIntent("cheap turf")).toMatchObject({
    keywords: "turf",
    sort: "price",
  });
  expect(parseIntent("nearest court")).toMatchObject({
    nearMe: true,
    sort: "distance",
    keywords: "court",
  });
  expect(termsFor("kudla")).toContain("mangaluru");
});
it("grounds vague requests in catalogue activity families", async () => {
  const { activityFamily } = await import("../search/intent");
  expect(activityFamily("Practice my shots tomorrow")).toContain("sport");
  expect(activityFamily("Something relaxing after work")).toContain("massage");
  expect(activityFamily("Reserved venue name")).toEqual([]);
});

it("limits phonetic corrections to near, unambiguous activity terms", () => {
  expect(correctWord("swimminng")).toBe("swimming");
  expect(correctWord("swimwear")).toBe("swimwear");
  expect(correctWord("canopy")).toBe("canopy");
  expect(correctWord("swimminng", { swimminng: "swim school" })).toBe(
    "swim school",
  );
});
it("bounds voice and category settings and keeps model selection inside deployment permissions", () => {
  expect(
    settingsSchema.safeParse({ voiceLimits: { seconds: 61 } }).success,
  ).toBe(false);
  expect(
    settingsSchema.safeParse({
      categoryAliases: { "Sports courts": { practice: ["court"] } },
      voiceLimits: { seconds: 10 },
    }).success,
  ).toBe(true);
  expect(selectedModel("voice", { voice: "unapproved" })).toBe(
    allowedModels("voice")[0],
  );
});

it("preserves spoken budgets from a realtime transcript", () => {
  expect(parseIntent("Find a salon under five hundred rupees")).toMatchObject({
    keywords: "salon",
    maxPricePaise: 50000,
  });
  expect(
    parseIntent("turf under two thousand five hundred and fifty"),
  ).toMatchObject({ keywords: "turf", maxPricePaise: 255000 });
  expect(parseIntent("fitness below ₹1,500").maxPricePaise).toBe(150000);
});

it("extracts a spoken search while keeping venue names and explicit constraints", () => {
  for (const phrase of [
    "Find me the salons.",
    "Find me some salons!",
    "Can you find me the salons?",
  ]) {
    expect(spokenQuery(phrase)).toBe("salons");
    expect(parseIntent(phrase)).toEqual(parseIntent("salons"));
  }
  expect(
    parseIntent(
      "Please show me some salons in Kadri under five hundred rupees tomorrow",
    ),
  ).toEqual(parseIntent("salons in Kadri under 500 tomorrow"));
  expect(spokenQuery("Some Place Salon")).toBe("Some Place Salon");
});

it.each([
  ["yenku salon bodu", "salon"],
  ["enku onji salon bōdu", "salon"],
  ["ಎಂಕ್ ಸಲೂನ್ ಬೋಡು", "salon"],
  ["ಕದ್ರಿ ಸಲೂನ್", "kadri salon"],
  ["ಇನಿ ಸಲೂನ್", "today salon"],
  [
    "elle kaande kadri salon bodu",
    "tomorrow after 6 am before 12 pm kadri salon",
  ],
  ["elle bayya football turf unda?", "tomorrow after 6 pm football turf"],
  ["mulpa kaithaal salon unda?", "nearby salon"],
  ["ಕುಡ್ಲಗ್ ಫುಟ್ಬಾಲ್ ಕೋರ್ಟ್", "mangaluru football court"],
  ["yenku Coral Bejai haircut bodu", "coral bejai haircut"],
  ["ಎಲ್ಲೆ ಕದ್ರಿ ಸಲೂನ್ under ೫೦೦ ರೂಪಾಯಿ", "tomorrow kadri salon under 500 rupees"],
])("interprets Tulu booking query %s like %s", (query, expected) => {
  expect(parseIntent(query)).toEqual(parseIntent(expected));
});
it("preserves ambiguous names and does not turn negative Tulu into a request", () => {
  expect(parseIntent("Elle Salon").keywords).toBe("elle salon");
  expect(parseIntent("Inizio Spa").keywords).toBe("inizio spa");
  expect(parseIntent("salon bodchi").keywords).toContain("bodchi");
});

it.each([
  ["ಎಂಕ್ ಒಂಜಿ ಬ್ಯಾಡ್ಮಿಂಟನ್ ಕೋರ್ಟ್ ಬೋಡು", "badminton court"],
  ["ಕದ್ರಿಡ್ ಫುಟ್ಬಾಲ್ ಟರ್ಫ್ ಉಂಡಾ?", "kadri football turf"],
  ["yenku turfs unda?", "turfs"],
  ["yenku restaturents bodu", "restaurants"],
  ["ಬಿಜೈಡ್ ರೆಸ್ಟೋರೆಂಟ್ ಟೇಬಲ್ ಬೋಡು", "bejai restaurant table"],
  ["ಎಂಕ್ ವನಸ್ ಬೋಡು", "meal"],
  ["ಎಲ್ಲೆ ಗೇಮಿಂಗ್ ಸೆಂಟರ್", "tomorrow gaming centre"],
  ["ಇನಿ ಕನ್ಸೋಲ್ ಗೇಮಿಂಗ್", "today console gaming"],
  ["ಮುಲ್ಪ ಕೈತಾಲ್ ಫಿಟ್ನೆಸ್ ಸ್ಟುಡಿಯೋ ಉಂಡಾ?", "nearby fitness studio"],
  ["ಕೋ ವರ್ಕಿಂಗ್ ಡೆಸ್ಕ್", "coworking desk"],
  ["ಹೋಟೆಲ್ ರೂಮ್", "hotel room"],
  ["ಕದ್ರಿ ಕ್ರಿಕೆಟ್ ಟರ್ಫ್", "kadri cricket turf"],
  ["ಟೆನಿಸ್ ಕೋರ್ಟ್", "tennis court"],
  ["ಫೋಟೋ ಸ್ಟುಡಿಯೋ", "photo studio"],
  ["ಸ್ವಿಮ್ಮಿಂಗ್ ಪೂಲ್", "swimming pool"],
  ["ಎಂಕ್ ಯೋಗ ಬೋಡು", "yoga"],
])("resolves activity and filters in %s", (query, expected) => {
  expect(parseIntent(query)).toEqual(parseIntent(expected));
});
