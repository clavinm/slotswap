import { razorpayReturnValid } from "@slotswap/domain/gateway";
import { verifyRazorpay } from "@slotswap/domain/payments";

export async function GET(req: Request) {
  const p = new URL(req.url).searchParams;
  const ref = p.get("razorpay_payment_link_reference_id") ?? "";
  const headers = { "Cache-Control": "no-store" };
  try {
    if (
      !razorpayReturnValid(
        p.get("razorpay_payment_link_id") ?? "",
        ref,
        p.get("razorpay_payment_link_status") ?? "",
        p.get("razorpay_payment_id") ?? "",
        p.get("razorpay_signature") ?? "",
      )
    )
      return Response.json(
        { error: "Invalid payment return." },
        { status: 400, headers },
      );
    const id = await verifyRazorpay(ref);
    return new Response(null, {
      status: 303,
      headers: { ...headers, Location: "/checkout/" + id },
    });
  } catch {
    return Response.json(
      {
        error:
          "Payment confirmation is pending. Return to your booking to check the status.",
      },
      { status: 503, headers },
    );
  }
}
