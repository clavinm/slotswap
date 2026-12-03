import { z } from "zod";
import { review } from "@/features/business/contracts";
import { mutation } from "@/server/management/http";
import {
  authorizeReviewer,
  reviewBusiness,
} from "@/server/management/onboarding";
export async function POST(
  req: Request,
  { params }: { params: Promise<{ id: string }> },
) {
  const { id } = await params;
  if (!z.uuid().safeParse(id).success)
    return Response.json({ error: "Invalid business." }, { status: 400 });
  return mutation(
    req,
    "review/" + id,
    review,
    authorizeReviewer,
    (tx, user, data) => reviewBusiness(tx, user, id, data.status),
  );
}
