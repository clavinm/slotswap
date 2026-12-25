import { z } from "zod";
import { tuluBookingQuery } from "./tulu";

export const intentSchema = z
  .object({
    keywords: z.string().max(180),
    day: z.enum(["today", "tomorrow", "weekend"]).nullable(),
    afterMinute: z.number().int().min(0).max(1439).nullable(),
    beforeMinute: z.number().int().min(0).max(1440).nullable(),
    withinMinutes: z.number().int().min(1).max(10080).nullable(),
    maxPricePaise: z.number().int().min(0).max(1000000000).nullable(),
    minDiscountBps: z.number().int().min(0).max(10000).nullable(),
    radiusKm: z.number().positive().max(500).nullable(),
    minimumCapacity: z.number().int().min(1).max(10000).nullable(),
    nearMe: z.boolean(),
    sort: z
      .enum(["price", "discount", "distance", "rating", "popular", "soonest"])
      .nullable(),
  })
  .strict();
export type Intent = z.infer<typeof intentSchema>;
export const spellings: Record<string, string> = {
  badmintn: "badminton",
  badmiton: "badminton",
  footbal: "football",
  futbal: "football",
  saloon: "salon",
  hairct: "haircut",
  manglore: "mangalore",
  swming: "swimming",
  turff: "turf",
  restaturents: "restaurants",
  resturants: "restaurants",
  restuarant: "restaurant",
  resturant: "restaurant",
  badmintoncourt: "badminton court",
};
// Explicit activities must match the venue, category, service or facility even when
// broader semantic results or a matching neighbourhood also provide candidates.
const activities: Record<string, string[]> = {
  badminton: ["shuttle", "ಬ್ಯಾಡ್ಮಿಂಟನ್", "बैडमिंटन"],
  shuttle: ["badminton", "shuttlecock"],
  turf: ["turfs", "astroturf", "artificial grass", "artificial turf"],
  restaurant: ["restaurants", "dining", "eatery", "bistro"],
  meal: ["meals", "restaurant", "restaurants", "dining", "lunch", "dinner"],
  dining: ["restaurant", "restaurants", "bistro"],
  cafe: ["cafes", "café", "coffeehouse", "coffee shop"],
  gaming: ["esports", "console", "playstation", "arcade", "video game"],
  console: ["consoles", "playstation", "xbox"],
  playstation: ["ps4", "ps5"],
  gym: ["gyms", "gymnasium"],
  fitness: ["gym", "gyms", "workout", "fitness"],
  yoga: ["yoga"],
  studio: ["studios"],
  coworking: ["co-working", "co working", "shared office", "shared workspace"],
  hotel: ["hotels", "lodging"],
  football: ["soccer", "futsal"],
  cricket: ["cricket"],
  tennis: ["tennis"],
  basketball: ["basketball"],
  swimming: ["swimming", "swim"],
};
export function activityTerms(word: string): string[] {
  const singular = Object.hasOwn(activities, word)
    ? word
    : word.replace(/s$/, "");
  return Object.hasOwn(activities, singular)
    ? [...new Set([word, singular, ...activities[singular]])]
    : [];
}
const synonyms: Record<string, string[]> = {
  ಬ್ಯಾಡ್ಮಿಂಟನ್: ["badminton"],
  बैडमिंटन: ["badminton"],
  ಕುಡ್ಲ: ["mangalore", "mangaluru"],
  kudla: ["mangalore", "mangaluru"],
  ಮಂಗಳೂರು: ["mangalore", "mangaluru"],
  मैंगलोर: ["mangalore", "mangaluru"],
  center: ["centre", "centres", "centers"],
  centre: ["center", "centres", "centers"],
  workout: ["gym", "fitness"],
  haircut: ["salon", "barber"],
  relaxation: ["spa", "massage", "wellness"],
  mangalore: ["mangaluru"],
  mangaluru: ["mangalore"],
  salon: ["salons"],
  court: ["courts"],
};
// Broad expressions describe a family of catalogue services. Use the same
// vocabulary to constrain retrieval when an inferred sport or activity is too specific.
export function activityFamily(input: string): string[] {
  if (/\bpractice my shots\b/i.test(input))
    return [
      "sport",
      "court",
      "golf",
      "driving range",
      "basketball",
      "football",
      "tennis",
      "cricket",
    ];
  if (
    /\b(something relaxing|relaxation|relax(?:ing)? (?:appointment )?after work)\b/i.test(
      input,
    )
  )
    return ["spa", "massage", "wellness", "relaxation"];
  return [];
}
export function termsFor(word: string) {
  return [
    ...new Set([
      word,
      ...activityTerms(word),
      ...(Object.hasOwn(synonyms, word) ? synonyms[word] : []),
      ...(word.endsWith("s") && word.length > 4 ? [word.slice(0, -1)] : []),
    ]),
  ];
}
export function normalize(value: string) {
  return value.normalize("NFKC").toLowerCase().trim().replace(/\s+/gu, " ");
}
// Compare consonant sounds only inside the public activity vocabulary. Keep a
// tight edit bound and require a unique match so names keep their identity.
const vocabulary = [
  "badminton",
  "football",
  "haircut",
  "swimming",
  "mangalore",
  "mangaluru",
  "salon",
  "fitness",
  "tennis",
  "cricket",
  "basketball",
];
function consonants(word: string) {
  return word
    .replace(/ph/g, "f")
    .replace(/ck|qu|c(?=[aou])/g, "k")
    .replace(/[aeiouyh]/g, "")
    .replace(/(.)\1+/g, "$1");
}
function closeSpelling(a: string, b: string) {
  if (Math.abs(a.length - b.length) > 1) return false;
  let i = 0;
  while (i < a.length && a[i] === b[i]) i++;
  if (a.length === b.length) return a.slice(i + 1) === b.slice(i + 1);
  return a.length < b.length
    ? a.slice(i) === b.slice(i + 1)
    : a.slice(i + 1) === b.slice(i);
}
export function correctWord(
  word: string,
  configured: Record<string, string> = {},
) {
  if (Object.hasOwn(configured, word)) return configured[word];
  if (Object.hasOwn(spellings, word)) return spellings[word];
  if (!/^[a-z]{5,16}$/.test(word) || vocabulary.includes(word)) return word;
  const sounds = consonants(word);
  const matches = vocabulary.filter(
    (candidate) =>
      consonants(candidate) === sounds && closeSpelling(word, candidate),
  );
  return matches.length === 1 ? matches[0] : word;
}
const counts: Record<string, number> = {
  one: 1,
  two: 2,
  three: 3,
  four: 4,
  five: 5,
  six: 6,
  seven: 7,
  eight: 8,
  nine: 9,
  ten: 10,
};
const amountWords: Record<string, number> = {
  ...counts,
  zero: 0,
  eleven: 11,
  twelve: 12,
  thirteen: 13,
  fourteen: 14,
  fifteen: 15,
  sixteen: 16,
  seventeen: 17,
  eighteen: 18,
  nineteen: 19,
  twenty: 20,
  thirty: 30,
  forty: 40,
  fifty: 50,
  sixty: 60,
  seventy: 70,
  eighty: 80,
  ninety: 90,
};
const priceWord = [
  ...Object.keys(amountWords),
  "hundred",
  "thousand",
  "lakh",
  "lakhs",
].join("|");
const spokenBudget = new RegExp(
  `\\b(under|below|less than|up to|at most)\\s+((?:${priceWord})(?:(?:[ -]+(?:and )?)(?:${priceWord}))*)\\b`,
  "g",
);
function amountFromSpeech(phrase: string) {
  let group = 0,
    total = 0;
  for (const word of phrase.split(/[ -]+/)) {
    if (word === "and") continue;
    if (word === "hundred") group = Math.max(1, group) * 100;
    else if (word === "thousand" || word === "lakh" || word === "lakhs") {
      total += Math.max(1, group) * (word === "thousand" ? 1000 : 100000);
      group = 0;
    } else group += amountWords[word];
  }
  return total + group;
}
// Strip conversational openings while retaining names, places and booking constraints.
export function spokenQuery(input: string) {
  return input
    .trim()
    .replace(
      /^(?:please[ ,]+)?(?:(?:can|could|would) you (?:please )?)?(?:(?:find|show|get)(?: me)?|search for|look for|i(?: am|'m|’m) looking for|i(?: would|'d|’d) like)\s+(?:(?:the|a|an|some|any)\s+)?/i,
      "",
    )
    .replace(/[, ]+please[.!?]*$/i, "")
    .replace(/[.!?]+$/u, "")
    .trim();
}
export function parseIntent(original: string): Intent {
  const intent: Intent = {
    keywords: "",
    day: null,
    afterMinute: null,
    beforeMinute: null,
    withinMinutes: null,
    maxPricePaise: null,
    minDiscountBps: null,
    radiusKm: null,
    minimumCapacity: null,
    nearMe: false,
    sort: null,
  };
  let q = tuluBookingQuery(normalize(spokenQuery(original)))
    .replace(
      spokenBudget,
      (_, prefix, words) => prefix + " " + amountFromSpeech(words),
    )
    .replace(/(\d),(?=\d{2,3}\b)/g, "$1");
  q = q
    .replace(
      /\b(cheapest|cheap|affordable|lowest price|highest discount|top rated|most popular|nearest|soonest)\b/g,
      (_, term) => {
        const sorts: Record<string, NonNullable<Intent["sort"]>> = {
          "highest discount": "discount",
          "top rated": "rating",
          "most popular": "popular",
          nearest: "distance",
          soonest: "soonest",
        };
        intent.sort = sorts[term] ?? "price";
        if (term === "nearest") intent.nearMe = true;
        return " ";
      },
    )
    .replace(
      /\b(?:under|below|less than|up to|at most)\s*(?:₹|rs\.?\s*)?(\d+(?:\.\d{1,2})?)(?:\s*(?:rupees|rs))?\b/g,
      (_, v) => {
        intent.maxPricePaise = Math.round(Number(v) * 100);
        return " ";
      },
    )
    .replace(
      /\b(?:within|in a radius of)\s*(\d+(?:\.\d+)?)\s*(?:km|kilomet(?:er|re)s?)\b/g,
      (_, v) => {
        intent.radiusKm = Number(v);
        intent.nearMe = true;
        return " ";
      },
    )
    .replace(
      /(?:at least\s+)?(\d+(?:\.\d+)?)\s*(?:%|percent)(?:\s*(?:discount|off))?/g,
      (_, v) => {
        intent.minDiscountBps = Math.round(Number(v) * 100);
        return " ";
      },
    )
    .replace(/\b(?:discounted|offers|deals)\b/g, () => {
      intent.minDiscountBps ??= 1;
      return " ";
    })
    .replace(
      /\b(for|with)\s+(\d+|one|two|three|four|five|six|seven|eight|nine|ten)\s+(people|friends|players|participants)\b/g,
      (_, prep, v, n) => {
        intent.minimumCapacity =
          (counts[v] ?? Number(v)) +
          (prep === "with" && n === "friends" ? 1 : 0);
        return " ";
      },
    )
    .replace(
      /\b(after|before)\s+(1[0-2]|0?[1-9])(?::([0-5]\d))?\s*([ap])\.?m\.?\b/g,
      (_, side, h, m, p) => {
        const minute =
          ((Number(h) % 12) + (p === "p" ? 12 : 0)) * 60 + Number(m ?? 0);
        if (side === "after") intent.afterMinute = minute;
        else intent.beforeMinute = minute;
        return " ";
      },
    )
    .replace(
      /\bwithin (?:the )?next (\d+|one|two|three|four) hours?\b/g,
      (_, v) => {
        intent.withinMinutes = (counts[v] ?? Number(v)) * 60;
        return " ";
      },
    )
    .replace(/\b(?:last[ -]minute|right now)\b/g, () => {
      intent.withinMinutes ??= 120;
      return " ";
    })
    .replace(/\b(?:tonight|this evening)\b/g, () => {
      intent.day = "today";
      intent.afterMinute ??= 1080;
      return " ";
    })
    .replace(/\b(today|tomorrow|this weekend)\b/g, (_, d) => {
      intent.day = d === "this weekend" ? "weekend" : d;
      return " ";
    })
    .replace(/\b(?:near me|nearby)\b/g, () => {
      intent.nearMe = true;
      return " ";
    });
  const keywords = q
    .replace(/[^\p{L}\p{M}\p{N}'-]+/gu, " ")
    .trim()
    .split(/\s+/)
    .filter(
      (w) =>
        ![
          "find",
          "show",
          "please",
          "me",
          "a",
          "an",
          "the",
          "for",
          "with",
          "i",
          "want",
          "to",
          "play",
          "available",
          "appointments",
          "appointment",
          "within",
          "at",
          "in",
          "and",
        ].includes(w),
    )
    .map((w) => correctWord(w))
    .join(" ");
  // PostgreSQL integer inputs have a finite range. Impossible constraints yield
  // an impossible match rather than being discarded or reaching the driver.
  if (intent.minimumCapacity !== null)
    intent.minimumCapacity = Math.min(1000000, intent.minimumCapacity);
  if (intent.withinMinutes !== null)
    intent.withinMinutes = Math.min(10080, intent.withinMinutes);
  if (intent.maxPricePaise !== null)
    intent.maxPricePaise = Math.min(2147483647, intent.maxPricePaise);
  if (intent.minDiscountBps !== null)
    intent.minDiscountBps = Math.min(10001, intent.minDiscountBps);
  intent.keywords = keywords;
  return intent;
}
export function reciprocalRank(lists: string[][]) {
  const scores = new Map<string, number>();
  for (const list of lists)
    [...new Set(list)].forEach((id, i) =>
      scores.set(id, (scores.get(id) ?? 0) + 1 / (61 + i)),
    );
  return [...scores]
    .sort(([a, x], [b, y]) => y - x || a.localeCompare(b))
    .map(([id]) => id);
}
