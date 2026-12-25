import { matchingNames, namedPlaces } from "../search/fuzzy";
import { settings } from "@slotswap/domain/search/settings";
import { countFilters, metric } from "../search/activity";
import { interpret, candidates } from "@slotswap/domain/search/provider";
import {
  activityFamily,
  activityTerms,
  correctWord,
  normalize,
  parseIntent,
  termsFor,
} from "@slotswap/domain/search/intent";
import { Prisma } from "@prisma/client";
import { database } from "@slotswap/database";
import {
  centre,
  MARKETPLACE_PAGE_SIZE,
  type Filters,
} from "@/features/marketplace/query";
import { eligibleDeal, publicSlot, quoteColumns } from "./public-inventory";
type Row = {
  id: string;
  branchId: string;
  businessId: string;
  business: string;
  branch: string;
  locality: string;
  timezone: string;
  latitude: number;
  longitude: number;
  distance: number;
  service: string;
  resource: string;
  category: string;
  capacity: number;
  duration: number;
  startsAt: Date;
  dealId: string | null;
  cutoffAt: Date | null;
  nextPriceAt: Date | null;
  price: number;
  original: number;
  discount: number;
  image: string | null;
  choice?: bigint;
  personal?: number;
  literalRank?: number;
  indexRank?: number;
  popularity?: number;
  availableCountRaw?: bigint;
  startingPrice?: number;
  earliestAt?: Date;
};
export type Offer = Omit<
  Row,
  "startsAt" | "cutoffAt" | "nextPriceAt" | "availableCountRaw" | "earliestAt"
> & {
  startsAt: string;
  availableCount?: number;
  earliestAt?: string;
  cutoffAt: string | null;
  nextPriceAt: string | null;
};
const orders = {
  soonest: Prisma.sql`"startsAt"`,
  price: Prisma.sql`price, "startsAt"`,
  discount: Prisma.sql`discount DESC, "startsAt"`,
  distance: Prisma.sql`distance,"startsAt"`,
};
export async function search(
  f: Filters,
  scope: { branchId?: string; slotId?: string; resourceId?: string } = {},
  size = MARKETPLACE_PAGE_SIZE,
  options: { personalId?: string; grouped?: boolean } = {},
) {
  const started = performance.now();
  const cfg = await settings();
  const [lat, lng] = centre(f);
  const where = [Prisma.sql`s.status='AVAILABLE' AND ${publicSlot}`];
  if (scope.branchId) where.push(Prisma.sql`br.id=${scope.branchId}::uuid`);
  if (scope.resourceId) where.push(Prisma.sql`r.id=${scope.resourceId}::uuid`);
  if (scope.slotId) where.push(Prisma.sql`s.id=${scope.slotId}::uuid`);
  if (f.category) where.push(Prisma.sql`c.name=${f.category}`);
  const exactBusiness = f.q
    ? await database().business.findFirst({
        where: {
          status: "APPROVED",
          archivedAt: null,
          OR: [
            { name: { equals: f.q, mode: "insensitive" } },
            {
              branches: {
                some: { name: { equals: f.q, mode: "insensitive" } },
              },
            },
          ],
        },
        select: { id: true },
      })
    : null;
  const submitted = normalize(f.q);
  const corrected = submitted
    .split(" ")
    .map((w) => correctWord(w, cfg.corrections))
    .join(" ");
  const correctedQuery =
    !exactBusiness && corrected !== submitted ? corrected : null;
  const intent = exactBusiness
    ? { ...parseIntent(""), keywords: f.q.toLowerCase() }
    : f.q
      ? await interpret(f.q, false)
      : parseIntent("");
  for (const key of f.omit.split(",").filter(Boolean))
    Object.assign(intent, { [key]: null });
  if (f.omit.includes("radiusKm") && !/\b(near me|nearby)\b/i.test(f.q))
    intent.nearMe = false;
  const text = Prisma.sql`lower(concat_ws(' ',b.name,br.name,br.locality,br.city,c.name,v.name,r.name))`;
  const requestedWords = parseIntent(f.q).keywords;
  const [indexed, names, places] = exactBusiness
    ? [[], [], []]
    : await Promise.all([
        candidates(intent.keywords, false),
        matchingNames(intent.keywords),
        namedPlaces(requestedWords),
      ]);
  if (places.length) {
    for (const kind of ["city", "locality"] as const) {
      const labels = places.filter((p) => p.kind === kind).map((p) => p.label);
      if (labels.length) {
        const column =
          kind === "city" ? Prisma.sql`br.city` : Prisma.sql`br.locality`;
        where.push(Prisma.sql`lower(${column}) IN (${Prisma.join(labels)})`);
      }
    }
    // A neighbourhood match by itself must not override an explicitly named category.
    const categoryTerms = intent.keywords
      .split(/\s+/)
      .flatMap((word, i, words) =>
        [word, words.slice(i, i + 2).join(" ")].flatMap((term) => [
          term,
          term + "s",
        ]),
      );
    const categories = await database().category.findMany({
      where: { name: { in: categoryTerms, mode: "insensitive" } },
      select: { id: true },
    });
    if (categories.length)
      where.push(
        Prisma.sql`c.id IN (${Prisma.join(categories.map((category) => Prisma.sql`${category.id}::uuid`))})`,
      );
  }
  const words = [
    ...new Set(
      intent.keywords
        .split(/\s+/)
        .filter(Boolean)
        .map((w) =>
          Object.hasOwn(cfg.corrections, w) ? cfg.corrections[w] : w,
        ),
    ),
  ];
  const exact = Prisma.sql`lower(b.name)=lower(${f.q}) OR lower(br.name)=lower(${f.q})`;
  const pair = Prisma.sql`concat(r.id,':',v.id)`;
  if (exactBusiness) where.push(Prisma.sql`(${exact})`);
  else if (words.length) {
    const lexicalMatch = (word: string) => {
      const aliases = Object.hasOwn(cfg.aliases, word) ? cfg.aliases[word] : [];
      const matches = [...termsFor(word), ...aliases].map(
        (term) => Prisma.sql`strpos(${text},${term})>0`,
      );
      for (const [category, dictionary] of Object.entries(
        cfg.categoryAliases,
      )) {
        if (!Object.hasOwn(dictionary, word)) continue;
        for (const term of dictionary[word])
          matches.push(
            Prisma.sql`(lower(c.name)=lower(${category}) AND strpos(${text},lower(${term}))>0)`,
          );
      }
      return Prisma.sql`(${Prisma.join(matches, " OR ")})`;
    };
    const lexical = words.map(lexicalMatch);
    // A fuzzy venue or locality hit cannot supply an activity the customer named.
    const requestedActivities = new Set(
      requestedWords.split(/\s+/).filter((word) => activityTerms(word).length),
    );
    for (const word of requestedActivities) where.push(lexicalMatch(word));
    const activities = activityFamily(f.q);
    const familyMatch = activities.length
      ? Prisma.sql`(${Prisma.join(
          activities.map(
            (term) =>
              Prisma.sql`strpos(lower(concat_ws(' ',c.name,v.name,r.name)),${term})>0`,
          ),
          " OR ",
        )})`
      : Prisma.sql`false`;
    if (activities.length) where.push(familyMatch);
    const broadExpression =
      /^(?:find |show |a |an )?(?:something relaxing|relax(?:ing)? (?:appointment )?after work|practice my shots)(?: (?:today|tomorrow|tonight|in |near ).*)?[.!?]?$/i.test(
        f.q.trim(),
      );
    where.push(
      Prisma.sql`((${exact}) OR ${broadExpression ? familyMatch : Prisma.sql`false`} OR (${Prisma.join(lexical, " AND ")}) ${names.length ? Prisma.sql`OR ARRAY[b.name,v.name,br.locality] && ARRAY[${Prisma.join(names.map((n) => n.label))}]::text[]` : Prisma.empty} ${indexed.length ? Prisma.sql`OR ${pair} IN (${Prisma.join(indexed)})` : Prisma.empty})`,
    );
  }
  for (const attribute of ["indoor", "outdoor"])
    if (words.includes(attribute))
      where.push(Prisma.sql`strpos(${text},${attribute})>0`);
  const localStart = Prisma.sql`(s."startsAt" AT TIME ZONE br.timezone)`;
  const today = Prisma.sql`(CURRENT_TIMESTAMP AT TIME ZONE br.timezone)::date`;
  if (intent.day === "today" || intent.day === "tomorrow")
    where.push(
      Prisma.sql`${localStart}::date=${today}+${intent.day === "today" ? 0 : 1}::int`,
    );
  if (intent.day === "weekend")
    where.push(
      Prisma.sql`extract(isodow from ${localStart})>=6 AND ${localStart}::date<date_trunc('week',${today})+interval '7 days'`,
    );
  const minute = Prisma.sql`(extract(hour from ${localStart})*60+extract(minute from ${localStart}))`;
  if (intent.afterMinute !== null)
    where.push(Prisma.sql`${minute}>=${intent.afterMinute}`);
  if (intent.beforeMinute !== null)
    where.push(Prisma.sql`${minute}<${intent.beforeMinute}`);
  where.push(
    Prisma.sql`NOT EXISTS (SELECT 1 FROM "BusinessHoliday" h WHERE h."branchId"=br.id AND h.date=${localStart}::date)`,
  );
  if (f.capacity !== undefined)
    where.push(Prisma.sql`r.capacity>=${f.capacity}`);
  if (intent.minimumCapacity !== null)
    where.push(Prisma.sql`r.capacity>=${intent.minimumCapacity}`);
  if (intent.withinMinutes !== null)
    where.push(
      Prisma.sql`s."startsAt"<=CURRENT_TIMESTAMP+make_interval(mins=>${intent.withinMinutes}::int)`,
    );
  const needsLocation = intent.nearMe && f.lat === undefined && !f.location;
  if (needsLocation) where.push(Prisma.sql`FALSE`);
  if (f.date)
    where.push(
      Prisma.sql`(s."startsAt" AT TIME ZONE br.timezone)::date=${f.date}::date`,
    );
  if (f.collection === "tonight")
    where.push(Prisma.sql`
      (s."startsAt" AT TIME ZONE br.timezone)::date=(CURRENT_TIMESTAMP AT TIME ZONE br.timezone)::date
      AND (s."startsAt" AT TIME ZONE br.timezone)::time>=TIME '18:00'
    `);
  const recovered =
    f.collection === "recovered"
      ? Prisma.sql`AND EXISTS (
          SELECT 1 FROM "BookingStatusHistory" h
          WHERE h."bookingId"=deal."sourceBookingId" AND h.status='CANCELLED'
          AND h.at>=CURRENT_TIMESTAMP-INTERVAL '48 hours'
        )`
      : Prisma.empty;
  const gates = [Prisma.sql`discount>=${f.discount}`];
  if (intent.radiusKm !== null)
    gates.push(Prisma.sql`distance<=${intent.radiusKm}`);
  if (intent.minDiscountBps !== null)
    gates.push(
      Prisma.sql`(original-price)::bigint*10000>=original::bigint*${intent.minDiscountBps} AND original>0`,
    );
  if (intent.maxPricePaise !== null)
    gates.push(Prisma.sql`price<=${intent.maxPricePaise}`);
  if (f.min !== undefined)
    gates.push(Prisma.sql`price>=${Math.round(f.min * 100)}`);
  if (f.max !== undefined)
    gates.push(Prisma.sql`price<=${Math.round(f.max * 100)}`);
  if (f.radius !== undefined) gates.push(Prisma.sql`distance<=${f.radius}`);
  if (f.collection === "recovered")
    gates.push(Prisma.sql`"dealId" IS NOT NULL`);
  const sort = f.sort === "relevance" && intent.sort ? intent.sort : f.sort;
  const quality =
    f.minRating !== undefined ||
    ["relevance", "rating", "popular"].includes(sort);
  if (f.minRating !== undefined) gates.push(Prisma.sql`rating>=${f.minRating}`);
  const stats = quality
    ? Prisma.sql`LEFT JOIN (SELECT br2."businessId" id,COUNT(*)::float popularity,avg(rv.rating)::float rating FROM "Booking" bk JOIN "Slot" booked ON booked.id=bk."slotId" JOIN "BusinessBranch" br2 ON br2.id=booked."branchId" LEFT JOIN "Review" rv ON rv."bookingId"=bk.id WHERE bk.status IN ('CONFIRMED','COMPLETED') GROUP BY br2."businessId") stats ON stats.id=b.id`
    : Prisma.empty;
  const w = cfg.weights;
  const order =
    sort === "rating"
      ? Prisma.sql`rating DESC NULLS LAST,"startsAt"`
      : sort === "popular"
        ? Prisma.sql`popularity DESC,"startsAt"`
        : sort === "relevance"
          ? Prisma.sql`"literalRank",(
    ${w.text}::float8/(1+ln(greatest(1,"indexRank"))) + ${w.timing}::float8/(1+extract(epoch from ("startsAt"-now()))/86400)
    + ${f.lat !== undefined || f.location ? w.distance : 0}::float8/(1+distance/5) + ${w.discount}::float8*discount/100
    + ${w.rating}::float8*coalesce(rating/5,0.5) + ${w.popularity}::float8*popularity/(10+popularity) + ${w.personal}::float8*personal) DESC,"startsAt"`
          : orders[sort];
  const personalId =
    sort === "relevance" && cfg.personalization
      ? options.personalId
      : undefined;
  const pastCategories = personalId
    ? Prisma.sql`LEFT JOIN (
    SELECT previous_service."categoryId", count(*)::float AS bookings
    FROM "Booking" previous
    JOIN "Slot" previous_slot ON previous_slot.id=previous."slotId"
    JOIN "Service" previous_service ON previous_service.id=previous_slot."serviceId"
    WHERE previous."customerId"=${personalId}::uuid AND previous.status IN ('CONFIRMED','COMPLETED')
      AND previous."createdAt">=now()-interval '90 days'
    GROUP BY previous_service."categoryId"
  ) preference ON preference."categoryId"=c.id`
    : Prisma.empty;
  const personalScore = personalId
    ? Prisma.sql`greatest(
    (EXISTS(SELECT 1 FROM "Favourite" fav WHERE fav."userId"=${personalId}::uuid AND fav."businessId"=b.id))::int,
    coalesce(preference.bookings/(3+preference.bookings),0))`
    : Prisma.sql`0`;
  const grouped = options.grouped && !!f.q;
  const query = Prisma.sql`WITH offers AS (
    SELECT ${quality ? Prisma.sql`stats.rating,coalesce(stats.popularity,0) popularity,` : Prisma.empty}
    ${personalScore} personal,${f.q ? Prisma.sql`CASE WHEN ${exact} THEN 0 ELSE 1 END` : Prisma.sql`1`} AS "literalRank",${indexed.length ? Prisma.sql`coalesce(array_position(ARRAY[${Prisma.join(indexed)}]::text[],${pair}),1000)` : Prisma.sql`1`} AS "indexRank",s.id,s."startsAt",b.id AS "businessId",br.id AS "branchId",b.name AS business,br.name AS branch,
      br.locality,br.timezone,br.latitude,br.longitude,v.name AS service,r.name AS resource,r.capacity,
      c.name AS category,v."durationMinutes" AS duration,r."imageUrls"[1] AS image,${quoteColumns},
      12742*asin(sqrt(least(1.0,power(sin(radians(br.latitude-${lat}::float8)/2),2)
        +cos(radians(${lat}::float8))*cos(radians(br.latitude))*power(sin(radians(br.longitude-${lng}::float8)/2),2)))) AS distance
    FROM "Slot" s JOIN "BusinessBranch" br ON br.id=s."branchId" JOIN "Business" b ON b.id=br."businessId"
    JOIN "Service" v ON v.id=s."serviceId" JOIN "Resource" r ON r.id=s."resourceId" JOIN "Category" c ON c.id=v."categoryId"
    ${stats}
    ${pastCategories}
    ${eligibleDeal(recovered)}
    WHERE ${Prisma.join(where, " AND ")}
  ), eligible AS (SELECT * FROM offers WHERE ${Prisma.join(gates, " AND ")})
  ${grouped ? Prisma.sql`SELECT * FROM (SELECT eligible.*,count(*) OVER grp AS "availableCountRaw",min(price) OVER grp AS "startingPrice",min("startsAt") OVER grp AS "earliestAt",row_number() OVER (PARTITION BY "branchId",service ORDER BY ${order},id) choice FROM eligible WINDOW grp AS (PARTITION BY "branchId",service)) ranked WHERE choice=1` : Prisma.sql`SELECT * FROM eligible`}`;
  const db = database();
  const result = await db.$transaction(
    async (tx) => {
      const [{ total, openings }] = await tx.$queryRaw<
        { total: number; openings: number }[]
      >`SELECT count(*)::int AS total,${grouped ? Prisma.sql`coalesce(sum("availableCountRaw"),0)::int` : Prisma.sql`count(*)::int`} AS openings FROM (${query}) matches`;
      const pages = Math.max(1, Math.ceil(total / size)),
        page = Math.min(f.page, pages);
      const rows = await tx.$queryRaw<
        Row[]
      >`SELECT id,"branchId","businessId",business,branch,locality,timezone,latitude,longitude,distance,service,resource,category,capacity,duration,"startsAt","dealId","cutoffAt","nextPriceAt",price,original,discount,image ${grouped ? Prisma.sql`, "availableCountRaw","startingPrice","earliestAt"` : Prisma.empty} FROM (${query}) page_rows ORDER BY ${order},id LIMIT ${size} OFFSET ${(page - 1) * size}`;
      const items: Offer[] = rows.map(
        ({ availableCountRaw, earliestAt, ...row }) => ({
          ...(availableCountRaw
            ? {
                availableCount: Number(availableCountRaw),
                earliestAt: earliestAt?.toISOString(),
              }
            : {}),
          ...row,
          startsAt: row.startsAt.toISOString(),
          nextPriceAt: row.nextPriceAt?.toISOString() ?? null,
          cutoffAt: row.cutoffAt?.toISOString() ?? null,
        }),
      );
      return {
        items,
        total,
        openings,
        page,
        pages,
        intent,
        needsLocation,
        correctedQuery,
      };
    },
    { isolationLevel: "RepeatableRead" },
  );
  if (f.q) {
    const filters = Object.entries({
      price:
        f.min !== undefined ||
        f.max !== undefined ||
        intent.maxPricePaise !== null,
      discount: f.discount > 0 || intent.minDiscountBps !== null,
      distance: f.radius !== undefined || intent.radiusKm !== null,
      date: !!f.date || intent.day !== null,
      time:
        intent.afterMinute !== null ||
        intent.beforeMinute !== null ||
        intent.withinMinutes !== null,
      capacity: f.capacity !== undefined || intent.minimumCapacity !== null,
      category: !!f.category,
      rating: f.minRating !== undefined,
    })
      .filter(([, used]) => used)
      .map(([name]) => name);
    await Promise.all([
      metric("results", performance.now() - started),
      countFilters(filters),
    ]);
    if (!result.total) await metric("zeroResults");
  }
  return result;
}
