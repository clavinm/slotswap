import { registration } from "@/features/business/contracts";
import { mutation } from "@/server/management/http";
import {
  authorizeApplicant,
  registerBusiness,
} from "@/server/management/onboarding";
export function POST(req: Request) {
  return mutation(
    req,
    "business.register",
    registration,
    authorizeApplicant,
    registerBusiness,
  );
}
