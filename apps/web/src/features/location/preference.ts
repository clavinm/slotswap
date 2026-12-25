import "server-only";
import { cookies } from "next/headers";
import { pointSchema } from "./place";
export const areaCookie = "slotswap-area";
export async function selectedArea() {
  const value = (await cookies()).get(areaCookie)?.value;
  try {
    return value ? pointSchema.parse(JSON.parse(value)) : null;
  } catch {
    return null;
  }
}
