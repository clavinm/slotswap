import { suggestions } from "@/server/search/catalogue";
export async function GET() {
  return Response.json({ categories: await suggestions("", "Categories") });
}
