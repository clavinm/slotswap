import { createHash } from "node:crypto";
import { APIError } from "better-auth/api";
import { createRemoteJWKSet, errors, jwtVerify } from "jose";
import { z } from "zod";
import { redis } from "./redis";

const keys = createRemoteJWKSet(
  new URL(
    "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com",
  ),
);
const freshSeconds = 300;
const phoneClaims = z.object({
  sub: z.string().min(1).max(128),
  auth_time: z.number().int().positive(),
  phone_number: z.string(),
  firebase: z.object({
    sign_in_provider: z.literal("phone"),
    tenant: z.never().optional(),
  }),
});

export function firebaseProject() {
  const project = process.env.FIREBASE_PROJECT_ID?.trim();
  if (!project || !/^[a-z][a-z\d-]{4,28}[a-z\d]$/.test(project)) {
    throw new APIError("SERVICE_UNAVAILABLE", { code: "SMS_NOT_CONFIGURED" });
  }
  return project;
}

export async function verifyFirebasePhone(phone: string, token: string) {
  const project = firebaseProject();
  const now = Math.floor(Date.now() / 1000);
  let claims;
  try {
    ({ payload: claims } = await jwtVerify(token, keys, {
      algorithms: ["RS256"],
      issuer: `https://securetoken.google.com/${project}`,
      audience: project,
      requiredClaims: ["sub", "iat", "exp", "auth_time"],
      maxTokenAge: freshSeconds,
    }));
  } catch (error) {
    if (
      error instanceof errors.JOSEError &&
      !(error instanceof errors.JWKSTimeout) &&
      !(error instanceof errors.JWKSInvalid)
    )
      return false;
    throw new APIError("SERVICE_UNAVAILABLE", { code: "SMS_UNAVAILABLE" });
  }

  const verified = phoneClaims.safeParse(claims);
  if (!verified.success || claims.aud !== project) return false;
  const { sub, auth_time: authTime, phone_number: number } = verified.data;
  if (number !== phone || authTime > now || now - authTime >= freshSeconds)
    return false;

  // A refreshed Firebase ID token must not reopen the same sign-in challenge.
  const replayKey = createHash("sha256")
    .update(JSON.stringify([project, sub, authTime]))
    .digest("hex");
  return (
    (await redis().set(
      "slotswap:firebase:phone:" + replayKey,
      "1",
      "EX",
      freshSeconds,
      "NX",
    )) === "OK"
  );
}
