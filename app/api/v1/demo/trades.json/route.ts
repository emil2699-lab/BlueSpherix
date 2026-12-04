import history from "../../../../data/demo-closed-trades.json" with { type: "json" };
import { readDemoHistory } from "../../../../demo-ledger";

export const dynamic = "force-static";

export function GET() {
  return Response.json({ version: 1, ...readDemoHistory(history) });
}
