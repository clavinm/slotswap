import { betterAuth } from "better-auth";
import { phoneNumber } from "better-auth/plugins/phone-number";
import {
  isHostedDemoCustomer,
  isHostedDemoPhone,
  isLocalTestPhone,
  phoneEmail,
  phoneEmailDomain,
  phoneNumberInput,
  verifyPhoneCode,
} from "./phone-auth";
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
    plugins: [
      phoneNumber({
        sendOTP: () => {
          throw new APIError("NOT_FOUND");
        },
        verifyOTP: verifyPhoneCode,
        phoneNumberValidator: (value) =>
          phoneNumberInput.safeParse(value).success,
        signUpOnVerification: {
          getTempEmail: phoneEmail,
          getTempName: () => "SlotSwap customer",
        },
      }),
    ],
    databaseHooks: {
      user: {
        create: {
          before: async (user, ctx) => {
            const email = user.email.toLowerCase();
            if (
              email.endsWith("@demo.slotswap.test") ||
              (email.endsWith(phoneEmailDomain) &&
                ctx?.path !== "/phone-number/verify")
            )
              throw new APIError("BAD_REQUEST", {
                message: "Choose another email address.",
              });
            if (isHostedDemoPhone(user.phoneNumber)) {
              throw new APIError("FORBIDDEN", {
                message:
                  "This demo account must be provisioned before sign-in.",
              });
            }
            if (isLocalTestPhone(user.phoneNumber)) {
              return {
                data: { ...user, name: "SlotSwap test customer", isDemo: true },
              };
            }
          },
        },
      },
      session: {
        create: {
          before: async (session, ctx) => {
            const account = await db.user.findUnique({
              where: { id: session.userId },
              select: {
                isDemo: true,
                email: true,
                suspended: true,
                role: true,
                phoneNumber: true,
              },
            });
            // The signup transaction can create its first session before its user row is visible to this connection.
            if (
              account?.suspended ||
              (isLocalTestPhone(account?.phoneNumber) &&
                (!account?.isDemo || account.role !== "CUSTOMER")) ||
              (ctx?.path === "/phone-number/verify" &&
                account?.role === "ADMIN") ||
              (process.env.NODE_ENV === "production" &&
                account?.isDemo &&
                !isHostedDemoCustomer(account)) ||
              (isHostedDemoPhone(account?.phoneNumber) &&
                !isHostedDemoCustomer(account))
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
    (session.user.isDemo &&
      process.env.NODE_ENV === "production" &&
      !isHostedDemoCustomer(session.user))
  )
    return null;
  return session.user;
}
