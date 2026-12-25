import type { Prisma } from "@prisma/client";
export async function seedPromotions(
  tx: Prisma.TransactionClient,
  now: Date,
  customerId: string,
  sportsId: string,
  arenaId: string,
) {
  const day = 86400000;
  const fixtures: [
    string,
    string,
    number,
    Partial<Prisma.PromotionUncheckedCreateInput>,
  ][] = [
    [
      "WELCOME100",
      "Your first opening",
      10000,
      { firstOnly: true, perUser: 1, minimum: 49901 },
    ],
    [
      "SLOT20",
      "20% off your slot",
      2000,
      { percent: true, minimum: 50000, cap: 15000 },
    ],
    [
      "SPORTS10",
      "10% off court time",
      1000,
      { percent: true, categoryId: sportsId },
    ],
    ["WEEKDAY50", "Weekday openings", 5000, { weekdays: [1, 2, 3, 4, 5] }],
    [
      "ARENA100",
      "Arena court offer",
      10000,
      { businessId: arenaId, funding: "MERCHANT" },
    ],
    ["BIGSAVE300", "Save on a longer session", 30000, { minimum: 199901 }],
    [
      "LIMITED50",
      "Limited opening offer",
      5000,
      { totalLimit: 10, budget: 50000 },
    ],
    [
      "EXPIRED100",
      "Past launch offer",
      10000,
      {
        state: "EXPIRED",
        startsAt: new Date(+now - 7 * day),
        endsAt: new Date(+now - day),
      },
    ],
    [
      "PRIVATE200",
      "Your personal offer",
      20000,
      { access: "PRIVATE", perUser: 1 },
    ],
  ];
  for (const [code, title, value, extra] of fixtures) {
    if (await tx.couponCode.findUnique({ where: { code } })) continue;
    await tx.promotion.create({
      data: {
        name: code,
        title,
        value,
        state: "ACTIVE",
        stackDeal: true,
        startsAt: new Date(+now - day),
        endsAt: new Date(+now + 30 * day),
        terms: "Fictional development offer. Subject to slot availability.",
        ...extra,
        codes: { create: { code } },
        ...(code === "PRIVATE200"
          ? { assignments: { create: { customerId } } }
          : {}),
      },
    });
  }
}
