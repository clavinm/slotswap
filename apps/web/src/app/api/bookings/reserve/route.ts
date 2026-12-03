import { bookingRequest } from "@/server/booking/http";
export function POST(req: Request) {
  return bookingRequest(req, "reserve");
}
