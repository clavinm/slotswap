import { mutation } from "@/server/payment/http";
export function POST(req: Request) {
  return mutation(req, true);
}
