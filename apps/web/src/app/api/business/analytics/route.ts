import { reportResponse } from "@/server/reports/http";
export function GET(req: Request) {
  return reportResponse(req, false);
}
