import { createHash } from "node:crypto";
import { hashPassword } from "better-auth/crypto";
import type { Role } from "@prisma/client";
import { database } from "./index";

const hour = 3_600_000,
  day = 24 * hour;
function fixture(...parts: (string | number)[]) {
  const hex = createHash("sha256")
    .update(["slotswap-demo", ...parts].join("/"))
    .digest("hex");
  return [
    hex.slice(0, 8),
    hex.slice(8, 12),
    "5" + hex.slice(13, 16),
    "a" + hex.slice(17, 20),
    hex.slice(20, 32),
  ].join("-");
}
const kinds = [
  {
    name: "Sports courts",
    resource: "Court",
    service: "Court session",
    price: 150000,
  },
  { name: "Salons", resource: "Chair", service: "Cut and style", price: 80000 },
  {
    name: "Gaming centres",
    resource: "Station",
    service: "Console session",
    price: 50000,
  },
];
const names = [
  "Cobalt",
  "Mango",
  "Parakeet",
  "Harbour",
  "Fern",
  "Sunbird",
  "Monsoon",
  "Copper",
  "Lime",
  "Canopy",
  "Coral",
  "Pepper",
  "Palm",
  "Lagoon",
  "Bamboo",
  "Mosaic",
  "Dune",
  "Lotus",
  "Saffron",
  "Indigo",
];
export async function seed(now = new Date()) {
  const url = new URL(process.env.DATABASE_URL ?? "");
  if (
    process.env.NODE_ENV === "production" ||
    !["localhost", "127.0.0.1", "[::1]"].includes(url.hostname) ||
    !["/slotswap_dev", "/slotswap_test"].includes(url.pathname)
  )
    throw new Error(
      "Seed requires the local SlotSwap development or test database.",
    );
  const password = process.env.DEMO_PASSWORD;
  if (!password || password.length < 12)
    throw new Error(
      "Set a development-only DEMO_PASSWORD of at least 12 characters.",
    );
  const hash = await hashPassword(password);
  const customerId = fixture("customer");
  // 09:00 in Mangaluru on the local calendar day of execution.
  const morning =
    Math.floor((now.getTime() + 5.5 * hour) / day) * day + 3.5 * hour;
  const dateKey = new Date(morning).toISOString().slice(0, 10);
  const db = database();
  await db.$transaction(
    async (tx) => {
      await tx.$queryRaw`SELECT 1 FROM pg_advisory_xact_lock(1640276)`;
      for (const [name, role] of Object.entries({
        customer: "CUSTOMER",
        owner: "OWNER",
        admin: "ADMIN",
        partner: "OWNER",
      }) as [string, Role][]) {
        const id = fixture(name);
        await tx.user.upsert({
          where: { id },
          update: {},
          create: {
            id,
            email: name + "@demo.slotswap.test",
            name: "Demo " + name,
            role,
            isDemo: true,
            emailVerified: true,
          },
        });
        await tx.account.upsert({
          where: {
            providerId_accountId: { providerId: "credential", accountId: id },
          },
          update: { password: hash },
          create: {
            providerId: "credential",
            accountId: id,
            userId: id,
            password: hash,
          },
        });
      }
      for (const kind of kinds)
        await tx.category.upsert({
          where: { id: fixture(kind.name) },
          update: {},
          create: { id: fixture(kind.name), name: kind.name },
        });
      for (const [i, name] of names.entries()) {
        const businessId = fixture("business", i),
          kind = kinds[i % kinds.length];
        await tx.business.upsert({
          where: { id: businessId },
          update: {},
          create: {
            id: businessId,
            name: name + " " + kind.name,
            status: "APPROVED",
          },
        });
        const userId = fixture(i === 0 ? "owner" : "partner");
        await tx.businessMembership.createMany({
          data: [{ businessId, userId }],
          skipDuplicates: true,
        });
        for (const [b, locality] of ["Kadri", "Bejai"].entries()) {
          const branchId = fixture("branch", i, b),
            resourceId = fixture("resource", i, b),
            serviceId = fixture("service", i, b);
          await tx.businessBranch.createMany({
            data: [
              {
                id: branchId,
                name: name + " " + locality,
                businessId,
                locality,
                latitude: 12.87 + i * 0.001,
                longitude: 74.84 + b * 0.015,
              },
            ],
            skipDuplicates: true,
          });
          await tx.resource.createMany({
            data: [{ id: resourceId, name: kind.resource + " A", branchId }],
            skipDuplicates: true,
          });
          await tx.service.createMany({
            data: [
              {
                id: serviceId,
                name: kind.service,
                branchId,
                categoryId: fixture(kind.name),
                durationMinutes: 60,
                pricePaise: kind.price,
              },
            ],
            skipDuplicates: true,
          });
          await tx.operatingHour.createMany({
            data: Array.from({ length: 7 }, (_, weekday) => ({
              branchId,
              weekday,
              openMinute: 540,
              closeMinute: 1080,
            })),
            skipDuplicates: true,
          });
          // Stable keys use the actual interval, so a later run also preserves existing bookings.
          for (let offset = 0; offset < 7; offset++) {
            const past = offset < 2;
            const start =
              morning +
              (past ? -day : day) +
              (past ? offset : offset - 2) * hour;
            const slotId = fixture("slot", resourceId, start);
            const status =
              (i + b + offset) % 4 === 0
                ? "CANCELLED"
                : (i + b + offset) % 4 === 1
                  ? "EXPIRED"
                  : "COMPLETED";
            // A previous day's seed may have already issued this interval as future inventory.
            const inserted = await tx.slot.createMany({
              data: [
                {
                  id: slotId,
                  branchId,
                  serviceId,
                  resourceId,
                  startsAt: new Date(start),
                  endsAt: new Date(start + hour),
                  status:
                    past && status === "COMPLETED" ? "BOOKED" : "AVAILABLE",
                },
              ],
              skipDuplicates: true,
            });
            if (!inserted.count) continue;
            if (!past && offset < 4) {
              await tx.deal.create({
                data: {
                  slotId,
                  originalPaise: kind.price,
                  pricePaise: (kind.price * 6) / 10,
                  status: "ACTIVE",
                  cutoffAt: new Date(start),
                },
              });
            }
            if (past) {
              const at = new Date(start - hour);
              const expired = status === "EXPIRED",
                completed = status === "COMPLETED";
              const end = expired
                ? new Date(+at + 300000)
                : completed
                  ? new Date(start + hour)
                  : new Date(start - 600000);
              const discounted = completed && offset === 0;
              const amount = discounted ? (kind.price * 6) / 10 : kind.price;
              const deal = discounted
                ? await tx.deal.create({
                    data: {
                      slotId,
                      originalPaise: kind.price,
                      pricePaise: amount,
                      status: "SOLD",
                      cutoffAt: new Date(start),
                    },
                  })
                : null;
              const booking = await tx.booking.create({
                data: {
                  slotId,
                  dealId: deal?.id,
                  customerId,
                  status,
                  pricePaise: amount,
                  originalPaise: kind.price,
                  commissionBps: 1000,
                  commissionPaise: amount / 10,
                  createdAt: at,
                  expiresAt: expired ? end : null,
                  history: {
                    create: [
                      { status: "RESERVED", at },
                      ...(expired
                        ? []
                        : [
                            {
                              status: "PAYMENT_PENDING" as const,
                              at: new Date(+at + 1000),
                            },
                            {
                              status: "CONFIRMED" as const,
                              at: new Date(+at + 2000),
                            },
                          ]),
                      { status, at: end },
                    ],
                  },
                },
              });
              if (!expired) {
                await tx.payment.create({
                  data: {
                    bookingId: booking.id,
                    amountPaise: amount,
                    status: completed ? "SUCCEEDED" : "REFUNDED",
                    reference: "sim-" + booking.id,
                    createdAt: at,
                    refunds: completed
                      ? undefined
                      : {
                          create: {
                            amountPaise: amount,
                            reference: "sim-refund-" + booking.id,
                            createdAt: end,
                          },
                        },
                  },
                });
              }
              if (completed) {
                await tx.commission.create({
                  data: {
                    bookingId: booking.id,
                    rateBps: 1000,
                    amountPaise: amount / 10,
                  },
                });
                await tx.review.create({
                  data: {
                    bookingId: booking.id,
                    rating: 4,
                    body: "Fictional review: the session started on time.",
                  },
                });
              }
            }
          }
        }
      }
      await tx.deal.updateMany({
        where: {
          cutoffAt: { lte: now },
          status: "ACTIVE",
          slot: {
            resourceId: {
              in: names.flatMap((_, i) =>
                [0, 1].map((b) => fixture("resource", i, b)),
              ),
            },
          },
        },
        data: { status: "EXPIRED" },
      });
      await tx.waitlist.createMany({
        data: [
          {
            id: fixture("wait", dateKey),
            userId: customerId,
            categoryId: fixture(kinds[0].name),
            locality: "Kadri",
            maxPricePaise: 100000,
            startsAt: new Date(morning + day),
            endsAt: new Date(morning + day + 6 * hour),
          },
        ],
        skipDuplicates: true,
      });
      await tx.notification.createMany({
        data: [
          {
            userId: customerId,
            kind: "DEMO",
            message: "Your fictional court waitlist is ready.",
            dedupeKey: "demo-welcome",
          },
        ],
        skipDuplicates: true,
      });
    },
    { timeout: 90000 },
  );
}
if (import.meta.url === new URL(process.argv[1], "file:").href) {
  try {
    await seed();
    console.log("Fictional SlotSwap fixtures ready.");
  } catch {
    console.error(
      "Seed failed. Check local database, migrations and development password.",
    );
    process.exitCode = 1;
  } finally {
    await database().$disconnect();
  }
}
