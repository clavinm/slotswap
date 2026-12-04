import { BookingError } from "@slotswap/domain";
import { createHash } from "node:crypto";
import { database } from "@slotswap/database";
import type { Prisma } from "@prisma/client";
import { z } from "zod";
import { viewer } from "../auth";
import { consume } from "../redis";

export type Tx = Prisma.TransactionClient;
export type Actor = NonNullable<Awaited<ReturnType<typeof viewer>>>;
export class ManagementError extends Error {
  constructor(
    readonly status: number,
    message: string,
  ) {
    super(message);
  }
}
export function requireMatch(found: unknown): asserts found {
  if (!found)
    throw new ManagementError(404, "Record not found in this workspace.");
}
export async function mutation<S extends z.ZodType>(
  req: Request,
  operation: string,
  schema: S,
  authorize: (actor: Actor, tx: Tx) => void | Promise<void>,
  perform: (
    tx: Tx,
    actor: Actor,
    data: z.output<S>,
  ) => Promise<{ message: string; id?: string; count?: number }>,
) {
  const requestId = crypto.randomUUID();
  try {
    if (req.headers.get("origin") !== process.env.BETTER_AUTH_URL)
      throw new ManagementError(403, "Invalid request origin.");
    const actor = await viewer(req.headers);
    if (!actor) throw new ManagementError(401, "Sign in to continue.");
    const quota = await consume("management/" + actor.id, {
      window: 60,
      max: 120,
    });
    if (!quota.allowed)
      throw new ManagementError(429, "Too many changes. Try again shortly.");
    const key = req.headers.get("Idempotency-Key");
    if (!key || !z.uuid().safeParse(key).success)
      throw new ManagementError(400, "A valid request identifier is required.");
    const input = schema.safeParse(await req.json().catch(() => null));
    if (!input.success)
      throw new ManagementError(400, "Check the submitted fields.");
    const hash = createHash("sha256")
      .update(JSON.stringify(input.data))
      .digest("hex");
    const result = await database().$transaction(
      async (tx) => {
        const lock = actor.id + "/" + key;
        await tx.$queryRaw`SELECT 1 FROM pg_advisory_xact_lock(hashtextextended(${lock},0))`;
        await authorize(actor, tx);
        const where = {
          actorId_operation_key: { actorId: actor.id, operation, key },
        };
        const previous = await tx.idempotencyRecord.findUnique({ where });
        if (previous) {
          if (previous.requestHash !== hash)
            throw new ManagementError(
              409,
              "This request identifier already belongs to a different change.",
            );
          return previous.result;
        }
        const result = await perform(tx, actor, input.data);
        await tx.idempotencyRecord.create({
          data: {
            actorId: actor.id,
            operation,
            key,
            requestHash: hash,
            result,
          },
        });
        return result;
      },
      { timeout: 20000 },
    );
    return Response.json(result, {
      headers: { "Cache-Control": "no-store", "X-Request-Id": requestId },
    });
  } catch (error) {
    const known =
      error instanceof ManagementError || error instanceof BookingError;
    const status = known ? error.status : 503;
    if (!known)
      console.error(JSON.stringify({ event: "management.failure", requestId }));
    return Response.json(
      {
        error: known ? error.message : "Could not save this change.",
        requestId,
      },
      { status, headers: { "Cache-Control": "no-store" } },
    );
  }
}
