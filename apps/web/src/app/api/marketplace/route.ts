import { resultResponse } from "@/server/search/response";
export function GET(req: Request) {
  return resultResponse(req, false);
}
