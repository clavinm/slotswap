import { viewer } from "@/server/auth";
import {
  recent,
  clearHistory,
  preferences,
  profileEnabled,
} from "@/server/search/activity";
import { permitted } from "@/server/search/limits";
const headers = { "Cache-Control": "private, no-store" };
async function history(req: Request) {
  const user = await viewer(req.headers);
  if (!user)
    return Response.json(
      { error: "Sign in to manage search history." },
      { status: 401, headers },
    );
  if (req.method !== "GET") {
    if (!(await permitted(req, "history", 20)))
      return Response.json(
        { error: "Request unavailable." },
        { status: 429, headers },
      );
    if (req.method === "DELETE") await clearHistory(user.id);
    else {
      const opt = new URL(req.url).searchParams.get("enabled");
      if (!["true", "false"].includes(opt ?? ""))
        return Response.json({ error: "Specify enabled." }, { status: 400 });
      await preferences(user.id, opt === "true");
    }
  }
  return Response.json(
    { enabled: await profileEnabled(user.id), items: await recent(user.id) },
    { headers },
  );
}
export { history as GET, history as DELETE, history as POST };
