import { betterAuth } from "better-auth";
import { APIError } from "better-auth/api";
import { prismaAdapter } from "@better-auth/prisma-adapter";
import { database } from "@slotswap/database";
import { consume } from "./redis";

function configureAuth() {
  const secret = process.env.BETTER_AUTH_SECRET;
  const baseURL = process.env.BETTER_AUTH_URL;
  if (!secret || secret.length < 32 || !baseURL)
    throw new Error("Configure the authentication origin and signing secret.");
  const db = database();
  return betterAuth({
    appName: "SlotSwap",
    baseURL,
    secret,
    database: prismaAdapter(db, { provider: "postgresql", transaction: true }),
    emailAndPassword: {
      enabled: true,
      minPasswordLength: 12,
      maxPasswordLength: 128,
    },
    advanced: { database: { generateId: "uuid" } },
    session: {
      disableSessionRefresh: true,
      expiresIn: 60 * 60 * 24 * 7,
      cookieCache: { enabled: false },
    },
    rateLimit: { enabled: true, customStorage: { consume } },
    user: {
      additionalFields: {
        role: {
          type: ["CUSTOMER", "OWNER", "ADMIN"],
          defaultValue: "CUSTOMER",
          input: false,
        },
        suspended: { type: "boolean", defaultValue: false, input: false },
        isDemo: { type: "boolean", defaultValue: false, input: false },
      },
    },
    databaseHooks: {
      user: {
        create: {
          before: async (user) => {
            if (user.email.toLowerCase().endsWith("@demo.slotswap.test"))
              throw new APIError("BAD_REQUEST", {
                message: "Choose another email address.",
              });
          },
        },
      },
      session: {
        create: {
          before: async (session) => {
            const account = await db.user.findUnique({
              where: { id: session.userId },
              select: { isDemo: true, suspended: true },
            });
            // The signup transaction can create its first session before its user row is visible to this connection.
            if (
              account?.suspended ||
              (process.env.NODE_ENV === "production" && account?.isDemo)
            )
              throw new APIError("FORBIDDEN", {
                message: "This account cannot sign in.",
              });
          },
        },
      },
    },
    onAPIError: {
      onError(error) {
        if (
          !(error instanceof APIError) ||
          error.status === "INTERNAL_SERVER_ERROR"
        )
          console.error(JSON.stringify({ event: "auth.failure" }));
      },
    },
    logger: { disabled: true },
  });
}
let instance: ReturnType<typeof configureAuth> | undefined;
export function auth() {
  return (instance ??= configureAuth());
}
export async function viewer(headers: Headers) {
  const session = await auth().api.getSession({ headers });
  if (
    !session ||
    session.user.suspended ||
    (session.user.isDemo && process.env.NODE_ENV === "production")
  )
    return null;
  return session.user;
}
