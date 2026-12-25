"use server";
import { cookies } from "next/headers";
import { areaCookie } from "./preference";
import { pointSchema, type Point } from "./place";
export async function chooseArea(value: Point | null) {
  const jar = await cookies();
  if (value === null) jar.delete(areaCookie);
  else
    jar.set(areaCookie, JSON.stringify(pointSchema.parse(value)), {
      httpOnly: true,
      sameSite: "lax",
      path: "/",
      maxAge: 31536000,
    });
}
