import { DEMO_ACCOUNT_NAME, DEMO_AS_OF, DEMO_OPENING_BALANCE, LEDGER_TRADES, type LedgerTrade } from "./demo-ledger.ts";

export type DashboardRange = "1W" | "1M" | "3M" | "1Y";
export type DemoPeriod = "30G" | "90G" | "1A";

export type DemoTrade = LedgerTrade & {
  day: string;
  date: string;
  time: string;
  volumeLabel: string;
  entryLabel: string;
  exitLabel: string;
  currentLabel?: string;
  result: number;
  mfe: number | null;
  mae: number | null;
  duration: string;
};

export type DemoPendingOrder = {
  id: string;
  createdAt: string;
  expiry: string;
  symbol: string;
  type: "Buy Limit" | "Sell Limit" | "Buy Stop" | "Sell Stop";
  side: "Long" | "Short";
  volume: number;
  trigger: number;
  current: number;
  stopLoss: number;
  takeProfit: number;
  riskUsd: number;
  setup: string;
  account: string;
};

export type PeriodStats = {
  net: number;
  trades: number;
  closedTrades: number;
  wins: number;
  losses: number;
  win: number;
  averageR: number | null;
  factor: number;
  expectancy: number;
  averageWinLoss: number;
  flow: number[];
};

export type AnalyticsGroup = {
  id: string;
  name: string;
  time?: string;
  trades: number;
  factor: number;
  win: number;
  net: number;
  color?: string;
  note?: string;
  share: number;
};

export type HeatCell = { net: number; trades: number; factor: number; win: number };

let asOf = new Date(DEMO_AS_OF);
const dayMs = 86400000;
const periodDays: Record<DemoPeriod, number> = { "30G": 30, "90G": 90, "1A": 365 };
const rangeDays: Record<DashboardRange, number> = { "1W": 7, "1M": 30, "3M": 90, "1Y": 365 };
const priceDecimals: Record<string, number> = { EURUSD: 5, GBPUSD: 5, GBPJPY: 3, USDJPY: 3, XAUUSD: 2, US500: 2 };

const round = (value: number, digits = 2) => Number(value.toFixed(digits));
const sum = (values: number[]) => values.reduce((total, value) => total + value, 0);
const clamp = (value: number, min: number, max: number) => Math.min(max, Math.max(min, value));

function daysAgo(trade: LedgerTrade) {
  return (asOf.getTime() - Date.parse(trade.closedAt || trade.openedAt)) / dayMs;
}

export function formatPrice(symbol: string, value: number | null) {
  if (value === null) return "—";
  const digits = priceDecimals[symbol] ?? 2;
  if (symbol === "XAUUSD" || symbol === "US500") return value.toLocaleString("it-IT", { minimumFractionDigits: digits, maximumFractionDigits: Math.max(digits, 5) });
  return value.toFixed(digits);
}

function formatDuration(trade: LedgerTrade) {
  const end = trade.closedAt ? new Date(trade.closedAt) : asOf;
  const minutes = Math.max(1, Math.round((end.getTime() - new Date(trade.openedAt).getTime()) / 60000));
  const hours = Math.floor(minutes / 60);
  const rest = minutes % 60;
  return hours ? `${hours}h ${String(rest).padStart(2, "0")}m` : `${rest}m`;
}

function displayDay(date: Date) {
  const difference = Math.floor((Date.UTC(asOf.getUTCFullYear(), asOf.getUTCMonth(), asOf.getUTCDate()) - Date.UTC(date.getUTCFullYear(), date.getUTCMonth(), date.getUTCDate())) / dayMs);
  if (difference === 0) return "Oggi";
  if (difference === 1) return "Ieri";
  return date.toLocaleDateString("it-IT", { day: "numeric", month: "long", timeZone: "UTC" });
}

function toDemoTrade(trade: LedgerTrade): DemoTrade {
  const opened = new Date(trade.openedAt);
  return {
    ...trade,
    day: displayDay(opened),
    date: `${opened.toLocaleDateString("it-IT", { day: "numeric", month: "short", timeZone: "UTC" }).replace(".", "")} · ${trade.openedAt.slice(11, 16)}`,
    time: trade.openedAt.slice(11, 16),
    volumeLabel: trade.volume.toLocaleString("it-IT", { minimumFractionDigits: 2, maximumFractionDigits: 2 }),
    entryLabel: formatPrice(trade.symbol, trade.entry),
    exitLabel: formatPrice(trade.symbol, trade.exit),
    currentLabel: trade.current === null ? undefined : formatPrice(trade.symbol, trade.current),
    result: trade.netPnl,
    mfe: trade.mfeUsd,
    mae: trade.maeUsd,
    duration: formatDuration(trade),
  };
}

export const DEMO_TRADES = LEDGER_TRADES.map(toDemoTrade);
export const DEMO_PENDING_ORDERS: DemoPendingOrder[] = [];
export const OPEN_TRADES = DEMO_TRADES.filter((trade) => trade.status === "Aperta");
export const CLOSED_TRADES = DEMO_TRADES.filter((trade) => trade.status === "Chiusa");
export let OPEN_PNL = round(sum(OPEN_TRADES.map((trade) => trade.netPnl)));

export function tradesForPeriod(period: DemoPeriod) {
  return DEMO_TRADES.filter((trade) => daysAgo(trade) <= periodDays[period]);
}

function profitFactor(trades: LedgerTrade[]) {
  const closed = trades.filter((trade) => trade.status === "Chiusa");
  const profits = sum(closed.filter((trade) => trade.netPnl > 0).map((trade) => trade.netPnl));
  const losses = Math.abs(sum(closed.filter((trade) => trade.netPnl < 0).map((trade) => trade.netPnl)));
  return losses ? profits / losses : profits ? Number.POSITIVE_INFINITY : 0;
}

function winRate(trades: LedgerTrade[]) {
  const closed = trades.filter((trade) => trade.status === "Chiusa");
  return closed.length ? closed.filter((trade) => trade.netPnl > 0).length / closed.length * 100 : 0;
}

function resultFlow(trades: LedgerTrade[]) {
  const chronological = [...trades].sort((a, b) => a.closedAt.localeCompare(b.closedAt));
  return Array.from({ length: 12 }, (_, bucket) => {
    const start = Math.floor(bucket * chronological.length / 12);
    const end = Math.floor((bucket + 1) * chronological.length / 12);
    return round(sum(chronological.slice(start, end).map((trade) => trade.netPnl)));
  });
}

function calculateStats(trades: LedgerTrade[]): PeriodStats {
  const closed = trades.filter((trade) => trade.status === "Chiusa");
  const wins = closed.filter((trade) => trade.netPnl > 0);
  const losses = closed.filter((trade) => trade.netPnl < 0);
  const averageWin = wins.length ? sum(wins.map((trade) => trade.netPnl)) / wins.length : 0;
  const averageLoss = losses.length ? Math.abs(sum(losses.map((trade) => trade.netPnl)) / losses.length) : 0;
  const measuredR = closed.flatMap(trade => trade.rMultiple === null ? [] : [trade.rMultiple]);
  return {
    net: round(sum(trades.map((trade) => trade.netPnl))),
    trades: trades.length,
    closedTrades: closed.length,
    wins: wins.length,
    losses: losses.length,
    win: round(winRate(trades), 1),
    averageR: measuredR.length ? round(sum(measuredR) / measuredR.length, 2) : null,
    factor: round(profitFactor(trades), 2),
    expectancy: round(sum(closed.map((trade) => trade.netPnl)) / Math.max(1, closed.length)),
    averageWinLoss: round(averageLoss ? averageWin / averageLoss : 0, 2),
    flow: resultFlow(trades),
  };
}

export const DEMO_PERIOD_STATS = Object.fromEntries((Object.keys(periodDays) as DemoPeriod[]).map((period) => [period, calculateStats(tradesForPeriod(period))])) as Record<DemoPeriod, PeriodStats>;

function calculateDrawdown(trades: LedgerTrade[]) {
  let currentEquity = DEMO_OPENING_BALANCE;
  let peak = currentEquity;
  let maximum = 0;
  [...trades].filter((trade) => trade.status === "Chiusa").sort((a, b) => a.closedAt.localeCompare(b.closedAt)).forEach((trade) => {
    currentEquity += trade.netPnl;
    peak = Math.max(peak, currentEquity);
    maximum = Math.max(maximum, (peak - currentEquity) / peak * 100);
  });
  return round(maximum, 2);
}

function historicalPeak(trades: LedgerTrade[]) {
  let currentEquity = DEMO_OPENING_BALANCE;
  let peak = currentEquity;
  [...trades].filter((trade) => trade.status === "Chiusa").sort((a, b) => a.closedAt.localeCompare(b.closedAt)).forEach((trade) => {
    currentEquity += trade.netPnl;
    peak = Math.max(peak, currentEquity);
  });
  return peak;
}

const balance = round(DEMO_OPENING_BALANCE + sum(CLOSED_TRADES.map((trade) => trade.netPnl)));
const equity = round(balance + OPEN_PNL);
const openRisk = round(sum(OPEN_TRADES.map((trade) => trade.riskUsd ?? 0)));
const activeRisk = round(openRisk / equity * 100, 2);
const maxDrawdown = calculateDrawdown(DEMO_TRADES);
const peakEquity = historicalPeak(DEMO_TRADES);
const currentDrawdown = round(Math.max(0, (peakEquity - equity) / peakEquity * 100), 2);

export const ALPHA_ACCOUNT = {
  openingBalance: DEMO_OPENING_BALANCE,
  balance,
  equity,
  floatingPnl: OPEN_PNL,
  maxDrawdown,
  currentDrawdown,
  peakEquity: round(peakEquity),
  activeRisk,
  riskLimit: 1.5,
  marginUsage: round(openRisk * 4 / equity * 100, 1),
  exposure: round(openRisk / equity * 100, 1),
  riskScore: Math.round(clamp(activeRisk / 1.5 * 48 + maxDrawdown / 10 * 32 + 8, 0, 100)),
};

function balanceAt(timestamp: number) {
  return DEMO_OPENING_BALANCE + sum(CLOSED_TRADES.filter((trade) => Date.parse(trade.closedAt) <= timestamp).map((trade) => trade.netPnl));
}

function buildSeries(days: number, points: number, includeFloating: boolean) {
  const start = asOf.getTime() - days * dayMs;
  return Array.from({ length: points }, (_, index) => {
    const timestamp = start + index / (points - 1) * days * dayMs;
    const floating = includeFloating && index === points - 1 ? OPEN_PNL : 0;
    return round((balanceAt(timestamp) + floating) / 1000, 4);
  });
}

export const DEMO_EQUITY_SERIES = Object.fromEntries((Object.keys(rangeDays) as DashboardRange[]).map((range) => [range, buildSeries(rangeDays[range], range === "1W" ? 7 : range === "1M" ? 15 : range === "3M" ? 21 : 25, true)])) as Record<DashboardRange, number[]>;
export const DEMO_BALANCE_SERIES = Object.fromEntries((Object.keys(rangeDays) as DashboardRange[]).map((range) => [range, buildSeries(rangeDays[range], range === "1W" ? 7 : range === "1M" ? 15 : range === "3M" ? 21 : 25, false)])) as Record<DashboardRange, number[]>;

export const DASHBOARD_RANGE_STATS = Object.fromEntries((Object.keys(rangeDays) as DashboardRange[]).map((range) => {
  const trades = DEMO_TRADES.filter((trade) => daysAgo(trade) <= rangeDays[range]);
  const startEquity = balanceAt(asOf.getTime() - rangeDays[range] * dayMs - 1);
  const net = round(sum(trades.map((trade) => trade.netPnl)));
  return [range, { net, returnPct: round(net / startEquity * 100, 2), trades: trades.length }];
})) as Record<DashboardRange, { net: number; returnPct: number; trades: number }>;

export function realizedResults(range: DashboardRange, accountStart = "") {
  const end = asOf.getTime();
  const start = Math.max(end - rangeDays[range] * dayMs, accountStart ? Date.parse(accountStart) : -Infinity);
  const previous = CLOSED_TRADES.filter(trade => Date.parse(trade.closedAt) < start);
  const closed = CLOSED_TRADES.filter(trade => {
    const time = Date.parse(trade.closedAt);
    return time >= start && time <= end;
  }).sort((a, b) => a.closedAt.localeCompare(b.closedAt));
  const opening = round(DEMO_OPENING_BALANCE + sum(previous.map(trade => trade.netPnl)));
  let total = 0;
  let tradeIndex = 0;
  const points = DEMO_EQUITY_SERIES[range].length;
  const values = Array.from({ length: points }, (_, index) => {
    if (index === 0) return 0;
    const timestamp = start + (end - start) * index / (points - 1);
    while (tradeIndex < closed.length && Date.parse(closed[tradeIndex].closedAt) <= timestamp) {
      total += Math.round(closed[tradeIndex++].netPnl * 100);
    }
    return total / 100;
  });
  return { values, opening, net: total / 100, trades: closed.length, returnPct: opening ? total / opening : 0 };
}

const alphaMonthSeries = DEMO_EQUITY_SERIES["1M"];
const alphaReturns = Array.from({ length: 12 }, (_, index) => {
  const point = alphaMonthSeries[Math.round(index * (alphaMonthSeries.length - 1) / 11)];
  return round((point / alphaMonthSeries[0] - 1) * 100, 2);
});

export const DEMO_ACCOUNTS = [
  { id: "alpha", name: DEMO_ACCOUNT_NAME, strategy: "XAUUSD · storico chiuso", type: "Demo", equity: ALPHA_ACCOUNT.equity, balance: ALPHA_ACCOUNT.balance, drawdown: ALPHA_ACCOUNT.maxDrawdown, trades: DEMO_PERIOD_STATS["30G"].trades, color: "#56d9ca", returns: alphaReturns },
];

const sessionMeta = {
  Asia: { id: "asia", time: "00:00–08:00", color: "#7da4ff", note: "Aperture prima delle 08:00 sul rendiconto." },
  Londra: { id: "london", time: "08:00–13:00", color: "#56d9ca", note: "Aperture dalle 08:00 alle 13:00 sul rendiconto." },
  "New York": { id: "new-york", time: "13:00–24:00", color: "#ffb85c", note: "Aperture dalle 13:00 in poi sul rendiconto." },
};

function groupStats(id: string, name: string, trades: DemoTrade[]): AnalyticsGroup {
  const groupNet = sum(trades.map((trade) => trade.netPnl));
  return {
    id,
    name,
    trades: trades.length,
    factor: round(profitFactor(trades), 2),
    win: round(winRate(trades), 1),
    net: round(groupNet),
    share: 0,
  };
}

function heatWindow(hour: number) {
  if (hour < 6) return 0;
  if (hour < 9) return 1;
  if (hour < 12) return 2;
  if (hour < 15) return 3;
  return 4;
}

function analyticsForTrades(trades: DemoTrade[]) {
  const rawSessions = (Object.keys(sessionMeta) as LedgerTrade["session"][]).map((name) => ({
    ...groupStats(sessionMeta[name].id, name, trades.filter((trade) => trade.session === name)),
    ...sessionMeta[name],
    name,
  }));
  const positiveSessionNet = sum(rawSessions.filter((session) => session.net > 0).map((session) => session.net));
  const sessions = rawSessions.map((session) => ({ ...session, share: session.net > 0 && positiveSessionNet ? round(session.net / positiveSessionNet * 100, 1) : 0 }));
  const instrumentNames = [...new Set(trades.map(trade => trade.symbol))].sort();
  const rawInstruments = instrumentNames.map((name) => groupStats(
    name.toLowerCase(), name, trades.filter(trade => trade.symbol === name),
  ));
  const positiveInstrumentNet = sum(rawInstruments.filter((instrument) => instrument.net > 0).map((instrument) => instrument.net));
  const instruments = rawInstruments.map((instrument) => ({ ...instrument, share: instrument.net > 0 && positiveInstrumentNet ? round(instrument.net / positiveInstrumentNet * 100, 1) : 0 }));
  const heat: HeatCell[][] = Array.from({ length: 5 }, () => Array.from({ length: 5 }, () => ({ net: 0, trades: 0, factor: 0, win: 0 })));
  for (let day = 0; day < 5; day += 1) {
    for (let window = 0; window < 5; window += 1) {
      const matching = trades.filter((trade) => {
        const opened = new Date(trade.openedAt);
        return trade.status === "Chiusa" && opened.getUTCDay() - 1 === day && heatWindow(opened.getUTCHours()) === window;
      });
      heat[day][window] = {
        net: round(sum(matching.map((trade) => trade.netPnl))),
        trades: matching.length,
        factor: round(profitFactor(matching), 2),
        win: round(winRate(matching), 1),
      };
    }
  }
  return { sessions, instruments, heat };
}

function analyticsFor(period: DemoPeriod) {
  return analyticsForTrades(tradesForPeriod(period));
}

export const DEMO_ANALYTICS = Object.fromEntries((Object.keys(periodDays) as DemoPeriod[]).map((period) => [period, analyticsFor(period)])) as Record<DemoPeriod, ReturnType<typeof analyticsFor>>;

export function accountAnalytics(period: DemoPeriod, start: string) {
  if (!start) return { stats: DEMO_PERIOD_STATS[period], analytics: DEMO_ANALYTICS[period] };
  const cutoff = Math.max(asOf.getTime() - periodDays[period] * dayMs, Date.parse(start));
  const trades = CLOSED_TRADES.filter(trade => Date.parse(trade.closedAt) >= cutoff && trade.closedAt <= DEMO_AS_OF);
  return { stats: calculateStats(trades), analytics: analyticsForTrades(trades) };
}

const annualAnalytics = DEMO_ANALYTICS["1A"];
const bestInstrument = [...annualAnalytics.instruments].sort((a, b) => b.trades - a.trades)[0];
const bestSession = [...annualAnalytics.sessions].sort((a, b) => b.trades - a.trades)[0];

export const TRADE_DNA = [
  { label: "Timing d’ingresso", score: bestSession.trades ? bestSession.win : null, detail: `Win rate · ${bestSession.name}` },
  { label: "Selezione strumenti", score: bestInstrument?.win ?? null, detail: bestInstrument ? `Win rate · ${bestInstrument.name}` : "Dati insufficienti" },
  { label: "Gestione uscita", score: null, detail: "MFE non disponibile" },
  { label: "Coerenza del rischio", score: null, detail: "Rischio iniziale non disponibile" },
];

export const BEST_SESSION_30D = [...DEMO_ANALYTICS["30G"].sessions].sort((a, b) => b.net - a.net || b.trades - a.trades)[0];
export const BEST_RECENT_TRADE = [...tradesForPeriod("30G")].sort((a, b) => b.netPnl - a.netPnl)[0];

export const DEMO_RECONCILIATION = {
  csvTrades: DEMO_TRADES.length,
  closedTrades: CLOSED_TRADES.length,
  openTrades: OPEN_TRADES.length,
  openingBalance: DEMO_OPENING_BALANCE,
  closedNet: round(sum(CLOSED_TRADES.map((trade) => trade.netPnl))),
  openNet: OPEN_PNL,
  balance: ALPHA_ACCOUNT.balance,
  equity: ALPHA_ACCOUNT.equity,
  annualNet: DEMO_PERIOD_STATS["1A"].net,
  annualHeatNet: round(sum(DEMO_ANALYTICS["1A"].heat.flat().map((cell) => cell.net))),
  annualHeatTrades: sum(DEMO_ANALYTICS["1A"].heat.flat().map((cell) => cell.trades)),
  annualSessionNet: round(sum(DEMO_ANALYTICS["1A"].sessions.map((session) => session.net))),
  annualSessionTrades: sum(DEMO_ANALYTICS["1A"].sessions.map((session) => session.trades)),
  annualInstrumentNet: round(sum(DEMO_ANALYTICS["1A"].instruments.map((instrument) => instrument.net))),
  annualInstrumentTrades: sum(DEMO_ANALYTICS["1A"].instruments.map((instrument) => instrument.trades)),
};

function replaceRecordArrays<T extends string>(target: Record<T, number[]>, next: Record<T, number[]>) {
  for (const key of Object.keys(next) as T[]) target[key].splice(0, target[key].length, ...next[key]);
}

/** Recalculate every derived demo metric after the macOS app receives a newer public trade ledger. */
export function rebuildDemoData() {
  asOf = new Date(DEMO_AS_OF);
  DEMO_TRADES.splice(0, DEMO_TRADES.length, ...LEDGER_TRADES.map(toDemoTrade));
  OPEN_TRADES.splice(0, OPEN_TRADES.length, ...DEMO_TRADES.filter(trade => trade.status === "Aperta"));
  CLOSED_TRADES.splice(0, CLOSED_TRADES.length, ...DEMO_TRADES.filter(trade => trade.status === "Chiusa"));
  OPEN_PNL = round(sum(OPEN_TRADES.map(trade => trade.netPnl)));

  const nextPeriodStats = Object.fromEntries((Object.keys(periodDays) as DemoPeriod[])
    .map(period => [period, calculateStats(tradesForPeriod(period))])) as Record<DemoPeriod, PeriodStats>;
  Object.assign(DEMO_PERIOD_STATS, nextPeriodStats);

  const nextBalance = round(DEMO_OPENING_BALANCE + sum(CLOSED_TRADES.map(trade => trade.netPnl)));
  const nextEquity = round(nextBalance + OPEN_PNL);
  const nextOpenRisk = round(sum(OPEN_TRADES.map(trade => trade.riskUsd ?? 0)));
  const nextActiveRisk = round(nextOpenRisk / nextEquity * 100, 2);
  const nextMaxDrawdown = calculateDrawdown(DEMO_TRADES);
  const nextPeakEquity = historicalPeak(DEMO_TRADES);
  const nextCurrentDrawdown = round(Math.max(0, (nextPeakEquity - nextEquity) / nextPeakEquity * 100), 2);
  Object.assign(ALPHA_ACCOUNT, {
    openingBalance: DEMO_OPENING_BALANCE,
    balance: nextBalance,
    equity: nextEquity,
    floatingPnl: OPEN_PNL,
    maxDrawdown: nextMaxDrawdown,
    currentDrawdown: nextCurrentDrawdown,
    peakEquity: round(nextPeakEquity),
    activeRisk: nextActiveRisk,
    riskLimit: 1.5,
    marginUsage: round(nextOpenRisk * 4 / nextEquity * 100, 1),
    exposure: round(nextOpenRisk / nextEquity * 100, 1),
    riskScore: Math.round(clamp(nextActiveRisk / 1.5 * 48 + nextMaxDrawdown / 10 * 32 + 8, 0, 100)),
  });

  const nextEquitySeries = Object.fromEntries((Object.keys(rangeDays) as DashboardRange[]).map(range => [
    range, buildSeries(rangeDays[range], range === "1W" ? 7 : range === "1M" ? 15 : range === "3M" ? 21 : 25, true),
  ])) as Record<DashboardRange, number[]>;
  const nextBalanceSeries = Object.fromEntries((Object.keys(rangeDays) as DashboardRange[]).map(range => [
    range, buildSeries(rangeDays[range], range === "1W" ? 7 : range === "1M" ? 15 : range === "3M" ? 21 : 25, false),
  ])) as Record<DashboardRange, number[]>;
  replaceRecordArrays(DEMO_EQUITY_SERIES, nextEquitySeries);
  replaceRecordArrays(DEMO_BALANCE_SERIES, nextBalanceSeries);

  Object.assign(DASHBOARD_RANGE_STATS, Object.fromEntries((Object.keys(rangeDays) as DashboardRange[]).map(range => {
    const trades = DEMO_TRADES.filter(trade => daysAgo(trade) <= rangeDays[range]);
    const startEquity = balanceAt(asOf.getTime() - rangeDays[range] * dayMs - 1);
    const net = round(sum(trades.map(trade => trade.netPnl)));
    return [range, { net, returnPct: round(net / startEquity * 100, 2), trades: trades.length }];
  })));

  const monthSeries = DEMO_EQUITY_SERIES["1M"];
  const returns = Array.from({ length: 12 }, (_, index) => {
    const point = monthSeries[Math.round(index * (monthSeries.length - 1) / 11)];
    return round((point / monthSeries[0] - 1) * 100, 2);
  });
  DEMO_ACCOUNTS.splice(0, DEMO_ACCOUNTS.length, {
    id: "alpha", name: DEMO_ACCOUNT_NAME, strategy: "XAUUSD · storico chiuso", type: "Demo",
    equity: ALPHA_ACCOUNT.equity, balance: ALPHA_ACCOUNT.balance, drawdown: ALPHA_ACCOUNT.maxDrawdown,
    trades: DEMO_PERIOD_STATS["30G"].trades, color: "#56d9ca", returns,
  });

  Object.assign(DEMO_ANALYTICS, Object.fromEntries((Object.keys(periodDays) as DemoPeriod[])
    .map(period => [period, analyticsFor(period)])));
  const yearly = DEMO_ANALYTICS["1A"];
  const instrument = [...yearly.instruments].sort((a, b) => b.trades - a.trades)[0];
  const session = [...yearly.sessions].sort((a, b) => b.trades - a.trades)[0];
  TRADE_DNA.splice(0, TRADE_DNA.length,
    { label: "Timing d’ingresso", score: session.trades ? session.win : null, detail: `Win rate · ${session.name}` },
    { label: "Selezione strumenti", score: instrument?.win ?? null, detail: instrument ? `Win rate · ${instrument.name}` : "Dati insufficienti" },
    { label: "Gestione uscita", score: null, detail: "MFE non disponibile" },
    { label: "Coerenza del rischio", score: null, detail: "Rischio iniziale non disponibile" },
  );
  Object.assign(BEST_SESSION_30D, [...DEMO_ANALYTICS["30G"].sessions].sort((a, b) => b.net - a.net || b.trades - a.trades)[0]);
  Object.assign(BEST_RECENT_TRADE, [...tradesForPeriod("30G")].sort((a, b) => b.netPnl - a.netPnl)[0]);
  Object.assign(DEMO_RECONCILIATION, {
    csvTrades: DEMO_TRADES.length,
    closedTrades: CLOSED_TRADES.length,
    openTrades: OPEN_TRADES.length,
    openingBalance: DEMO_OPENING_BALANCE,
    closedNet: round(sum(CLOSED_TRADES.map(trade => trade.netPnl)), 2),
    openNet: OPEN_PNL,
    balance: ALPHA_ACCOUNT.balance,
    equity: ALPHA_ACCOUNT.equity,
    annualNet: DEMO_PERIOD_STATS["1A"].net,
    annualHeatNet: round(sum(DEMO_ANALYTICS["1A"].heat.flat().map(cell => cell.net))),
    annualHeatTrades: sum(DEMO_ANALYTICS["1A"].heat.flat().map(cell => cell.trades)),
    annualSessionNet: round(sum(DEMO_ANALYTICS["1A"].sessions.map(item => item.net))),
    annualSessionTrades: sum(DEMO_ANALYTICS["1A"].sessions.map(item => item.trades)),
    annualInstrumentNet: round(sum(DEMO_ANALYTICS["1A"].instruments.map(item => item.net))),
    annualInstrumentTrades: sum(DEMO_ANALYTICS["1A"].instruments.map(item => item.trades)),
  });
}
