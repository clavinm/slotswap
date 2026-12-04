import { z } from "zod";
import { type Actor, ManagementError } from "./management/http";
export const channels = z
  .array(z.enum(["in_app", "email", "whatsapp"]))
  .max(3)
  .refine((v) => new Set(v).size === v.length);
export function personal(actor: Actor) {
  if (actor.role === "ADMIN")
    throw new ManagementError(403, "Use a personal account.");
}
