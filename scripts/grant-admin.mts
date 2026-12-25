import { database } from "@slotswap/database";

const email = process.argv[2]?.trim().toLowerCase();
if (!email || !/^[^\s@]+@[^\s@]+$/.test(email) || process.argv.length !== 3) {
  console.error("Usage: npm run admin:grant -- <registered email>");
  process.exit(1);
}

const db = database();
try {
  const result = await db.$transaction(async (tx) => {
    const account = await tx.user.findUnique({
      where: { email },
      select: {
        id: true,
        role: true,
        suspended: true,
        isDemo: true,
        accounts: {
          where: { providerId: "credential", password: { not: null } },
          select: { id: true },
          take: 1,
        },
      },
    });
    if (
      !account ||
      account.suspended ||
      account.isDemo ||
      !account.accounts.length
    ) {
      return "unavailable";
    }
    if (account.role === "ADMIN") return "already-admin";

    const updated = await tx.user.updateMany({
      where: {
        id: account.id,
        role: account.role,
        suspended: false,
        isDemo: false,
      },
      data: { role: "ADMIN" },
    });
    if (!updated.count) return "changed";
    await tx.session.deleteMany({ where: { userId: account.id } });
    return "granted";
  });

  switch (result) {
    case "unavailable":
      console.error(
        "Register an active SlotSwap account with this email first.",
      );
      process.exitCode = 1;
      break;
    case "changed":
      console.error(
        "The account changed during the request. Check its status and try again.",
      );
      process.exitCode = 1;
      break;
    case "already-admin":
      console.log("This account already has administrator access.");
      break;
    case "granted":
      console.log("Administrator access granted. Sign in again on the web.");
      break;
  }
} catch {
  console.error(
    "Could not update the account. Check the database connection and migrations.",
  );
  process.exitCode = 1;
} finally {
  await db.$disconnect();
}
