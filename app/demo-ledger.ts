import history from "./data/demo-closed-trades.json" with { type: "json" };

export const DEMO_OPENING_BALANCE = 1100;
export const DEMO_ACCOUNT_NAME = "Storico Notion";

export type LedgerTrade = {
  id: string;
  openedAt: string;
  closedAt: string;
  status: "Aperta" | "Chiusa";
  symbol: string;
  side: "Long" | "Short";
  volume: number;
  entry: number;
  exit: number | null;
  current: number | null;
  grossPnl: number;
  commission: number;
  swap: number;
  fee: number;
  netPnl: number;
  riskUsd: number | null;
  rMultiple: number | null;
  mfeUsd: number | null;
  maeUsd: number | null;
  setup: string;
  session: "Asia" | "Londra" | "New York";
  planAligned: boolean | null;
  note: string;
};

export type StatementTrade = {
  id: string;
  symbol: string;
  side: "Long" | "Short";
  openedAt: string;
  closedAt: string;
  volume: number;
  openPrice: number;
  closePrice: number;
  profit: number;
  commission: number;
  swap: number;
  fee: number;
  net: number;
};

export type DemoHistory = { currency: "USD"; trades: StatementTrade[] };

// Treat the statement's wall-clock time as UTC for date arithmetic only.
const statementToDate = (value: string) => new Date(value + "Z").toISOString();

export function statementTime(value: string) {
  return value.slice(0, 19).replace("T", " ");
}

function sessionForHour(hour: number): LedgerTrade["session"] {
  if (hour < 8) return "Asia";
  if (hour < 13) return "Londra";
  return "New York";
}

const timestamp = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}$/;
const finite = (value: unknown): value is number => typeof value === "number" && Number.isFinite(value);

export function readDemoHistory(value: unknown): DemoHistory {
  if (!value || typeof value !== "object") throw Error("Registro demo non valido.");
  const record = value as { currency?: unknown; trades?: unknown };
  if (record.currency !== "USD" || !Array.isArray(record.trades) || !record.trades.length || record.trades.length > 5000) {
    throw Error("Registro demo non valido.");
  }
  const ids = new Set<string>();
  const trades = record.trades.map((candidate): StatementTrade => {
    if (!candidate || typeof candidate !== "object") throw Error("Operazione demo non valida.");
    const trade = candidate as Record<string, unknown>;
    const id = trade.id;
    const symbol = trade.symbol;
    const side = trade.side;
    const openedAt = trade.openedAt;
    const closedAt = trade.closedAt;
    const numbers = [trade.volume, trade.openPrice, trade.closePrice, trade.profit, trade.commission, trade.swap, trade.fee, trade.net];
    if (typeof id !== "string" || !/^[a-f0-9]{24}$/.test(id) || ids.has(id)
      || typeof symbol !== "string" || !/^[A-Z0-9._-]{3,16}$/.test(symbol)
      || side !== "Long" && side !== "Short"
      || typeof openedAt !== "string" || !timestamp.test(openedAt)
      || typeof closedAt !== "string" || !timestamp.test(closedAt)
      || Date.parse(`${closedAt}Z`) < Date.parse(`${openedAt}Z`)
      || !numbers.every(finite) || Number(trade.volume) <= 0) {
      throw Error("Operazione demo non valida.");
    }
    const expectedNet = Number(trade.profit) + Number(trade.commission) + Number(trade.swap) + Number(trade.fee);
    if (Math.abs(expectedNet - Number(trade.net)) > .011) throw Error("Totale dell’operazione demo non riconciliato.");
    ids.add(id);
    return {
      id, symbol, side, openedAt, closedAt,
      volume: Number(trade.volume), openPrice: Number(trade.openPrice), closePrice: Number(trade.closePrice),
      profit: Number(trade.profit), commission: Number(trade.commission), swap: Number(trade.swap),
      fee: Number(trade.fee), net: Number(trade.net),
    };
  }).sort((a, b) => b.closedAt.localeCompare(a.closedAt) || b.openedAt.localeCompare(a.openedAt));
  return { currency: "USD", trades };
}

function toLedgerTrade(trade: StatementTrade): LedgerTrade {
  return {
    id: trade.id,
    openedAt: statementToDate(trade.openedAt),
    closedAt: statementToDate(trade.closedAt),
    status: "Chiusa",
    symbol: trade.symbol,
    side: trade.side === "Long" ? "Long" : "Short",
    volume: trade.volume,
    entry: trade.openPrice,
    exit: trade.closePrice,
    current: null,
    grossPnl: trade.profit,
    commission: trade.commission,
    swap: trade.swap,
    fee: trade.fee,
    netPnl: trade.net,
    riskUsd: null,
    rMultiple: null,
    mfeUsd: null,
    maeUsd: null,
    setup: "",
    session: sessionForHour(Number(trade.openedAt.slice(11, 13))),
    planAligned: null,
    note: "",
  };
}

const bundledHistory = readDemoHistory(history);
export const LEDGER_TRADES: LedgerTrade[] = bundledHistory.trades.map(toLedgerTrade)
  .sort((a, b) => b.openedAt.localeCompare(a.openedAt));

export let DEMO_AS_OF = statementToDate(bundledHistory.trades[0].closedAt);

export function replaceDemoHistory(value: unknown) {
  const next = readDemoHistory(value);
  const current = LEDGER_TRADES.map((trade): StatementTrade => ({
    id: trade.id, symbol: trade.symbol, side: trade.side, openedAt: trade.openedAt.slice(0, 19),
    closedAt: trade.closedAt.slice(0, 19), volume: trade.volume, openPrice: trade.entry,
    closePrice: trade.exit ?? trade.entry, profit: trade.grossPnl, commission: trade.commission,
    swap: trade.swap, fee: trade.fee, net: trade.netPnl,
  }));
  const nextIds = new Set(next.trades.map(trade => trade.id));
  const latestCurrentClose = current.reduce((latest, trade) => trade.closedAt > latest ? trade.closedAt : latest, "");
  if (next.trades[0].closedAt < latestCurrentClose
    || current.some(trade => !nextIds.has(trade.id))) return false;
  const signature = (trades: StatementTrade[]) => JSON.stringify([...trades]
    .sort((a, b) => a.id.localeCompare(b.id))
    .map(trade => [trade.id, trade.symbol, trade.side, trade.openedAt, trade.closedAt, trade.volume,
      trade.openPrice, trade.closePrice, trade.profit, trade.commission, trade.swap, trade.fee, trade.net]));
  if (current.length === next.trades.length && signature(next.trades) === signature(current)) return false;
  LEDGER_TRADES.splice(0, LEDGER_TRADES.length, ...next.trades.map(toLedgerTrade).sort((a, b) => b.openedAt.localeCompare(a.openedAt)));
  DEMO_AS_OF = statementToDate(next.trades[0].closedAt);
  return true;
}
