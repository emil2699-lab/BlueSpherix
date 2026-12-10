"use client";

import {
  Activity,
  ArrowDownRight,
  ArrowRight,
  ArrowUpRight,
  Bell,
  BookOpen,
  BrainCircuit,
  Calculator,
  CalendarDays,
  Command,
  FlaskConical,
  LayoutDashboard,
  LineChart,
  LockKeyhole,
  Menu,
  Orbit,
  PanelLeftClose,
  Search,
  Settings,
  ShieldCheck,
  Sparkles,
  Target,
  TrendingUp,
  WalletCards,
  Zap,
} from "lucide-react";
import { useEffect, useMemo, useRef, useState, useSyncExternalStore, type CSSProperties, type KeyboardEvent, type ReactNode } from "react";
import Portfolio from "./portfolio";
import Analytics from "./analytics";
import Operations from "./operations";
import Risk from "./risk";
import Lab from "./lab";
import Journal from "./journal";
import Calendar from "./calendar";
import MarketTools from "./market-tools";
import MarketDashboard from "./market-dashboard";
import Mt5Monitor from "./mt5-monitor";
import { Mt5AccountView, Mt5Portfolio } from "./mt5-dashboard";
import { useMt5Accounts } from "./mt5-accounts";
import { useSidebarMotion } from "./sidebar-motion";
import { accountProvider, mt5AccountKey, mt5AccountKind } from "./mt5-snapshot";
import { DEMO_ACCOUNT_NAME, DEMO_AS_OF, statementTime } from "./demo-ledger";
import { ALPHA_ACCOUNT, BEST_RECENT_TRADE, BEST_SESSION_30D, DASHBOARD_RANGE_STATS, DEMO_BALANCE_SERIES, DEMO_EQUITY_SERIES, DEMO_PERIOD_STATS, OPEN_PNL, OPEN_TRADES, realizedResults, type DashboardRange } from "./demo-data";
import { alphaAnalysisStart } from "./analysis-preferences";
import { valueSign } from "./value-sign";
import { IceGlass } from "./ice-glass";
import { positionUnderlight } from "./glass-underlight";
import { ThemeToggle } from "./theme-toggle";

type Range = DashboardRange;
const equitySeries = DEMO_EQUITY_SERIES;
const balanceSeries = DEMO_BALANCE_SERIES;

const navItems = [
  { label: "Oggi", icon: LayoutDashboard, target: "overview" },
  { label: "Portafoglio", icon: WalletCards, target: "portfolio" },
  { label: "Analisi", icon: LineChart, target: "analytics" },
  { label: "Operazioni", icon: Activity, target: "positions" },
  { label: "Rischio", icon: ShieldCheck, target: "risk" },
  { label: "Lab", icon: FlaskConical, target: "lab" },
];
const fullViews = new Set([...navItems.map(item => item.target).filter(target => target !== "overview"), "journal", "calendar", "tools", "markets", "mt5", "portfolio-accounts"]);
const compactSidebarQuery = "(max-width: 900px)";

function subscribeToSidebarViewport(listener: () => void) {
  const viewport = window.matchMedia(compactSidebarQuery);
  viewport.addEventListener("change", listener);
  return () => viewport.removeEventListener("change", listener);
}

const isCompactSidebarViewport = () => window.matchMedia(compactSidebarQuery).matches;

const money = (value: number) => new Intl.NumberFormat("it-IT", { style: "currency", currency: "USD", minimumFractionDigits: 2 }).format(value);
const signedMoney = (value: number) => `${value > 0 ? "+" : ""}${money(value)}`;
const positions = OPEN_TRADES.map((trade) => ({ ...trade, open: trade.entryLabel, currentPrice: trade.currentLabel, pnl: signedMoney(trade.result), trend: trade.result >= 0 ? "up" : "down" }));

function pathFor(values: number[], width: number, height: number, padding = 4) {
  const min = Math.min(...values);
  const max = Math.max(...values);
  const span = max - min || 1;
  return values
    .map((value, index) => {
      const x = padding + (index / (values.length - 1)) * (width - padding * 2);
      const y = height - padding - ((value - min) / span) * (height - padding * 2);
      return `${index === 0 ? "M" : "L"}${x.toFixed(1)},${y.toFixed(1)}`;
    })
    .join(" ");
}

function pathFromPoints(points: { x: number; y: number }[]) {
  return points.map((point, index) => `${index === 0 ? "M" : "L"}${point.x.toFixed(1)},${point.y.toFixed(1)}`).join(" ");
}

function orbitalNodeStyle(pressure: number, startAngle: number, sweep: number, radius = 88) {
  const normalized = Math.min(1, Math.max(0, pressure));
  const angle = (startAngle + sweep * normalized) * Math.PI / 180;
  return {
    "--node-x": `${(Math.cos(angle) * radius).toFixed(1)}px`,
    "--node-y": `${(Math.sin(angle) * radius).toFixed(1)}px`,
    "--node-scale": (0.88 + normalized * 0.28).toFixed(3),
    "--node-glow": `${(5 + normalized * 12).toFixed(1)}px`,
  } as CSSProperties;
}

function MiniChart({ values, color = "#56d9ca" }: { values: number[]; color?: string }) {
  const path = pathFor(values, 120, 42, 3);
  return (
    <svg className="mini-chart" viewBox="0 0 120 42" aria-hidden="true">
      <path d={path} fill="none" stroke={color} strokeWidth="2.2" strokeLinecap="round" strokeLinejoin="round" />
    </svg>
  );
}

function EquityChart({ range, realized, pnl }: { range: Range; realized: boolean; pnl: ReturnType<typeof realizedResults> | null }) {
  const realizedValues = pnl?.values ?? [];
  const balance = pnl ? realizedValues.map(value => (pnl.opening + value) / 1000) : balanceSeries[range];
  const equity = pnl ? balance.map((value, index) => value + (index === balance.length - 1 ? OPEN_PNL / 1000 : 0)) : equitySeries[range];
  const primary = realized ? realizedValues : equity;
  const secondary = realized ? realizedValues.map(() => 0) : balance;
  const chartMin = Math.min(...primary, ...secondary);
  const chartMax = Math.max(...primary, ...secondary);
  const chartSpan = chartMax - chartMin || 1;
  const chartPoints = (values: number[]) => values.map((value, index) => ({
    x: 14 + (index / Math.max(1, values.length - 1)) * 732,
    y: 241 - ((value - chartMin) / chartSpan) * 227,
  }));
  const equityPoints = chartPoints(primary);
  const balancePoints = chartPoints(secondary);
  const equityPath = pathFromPoints(equityPoints);
  const balancePath = pathFromPoints(balancePoints);
  const areaPath = `${equityPath} L746,241 L14,241 Z`;
  const equityEnd = equityPoints[equityPoints.length - 1];
  const sampledIndexes = equityPoints.map((_, index) => index).filter((index) => index % Math.max(1, Math.floor(equityPoints.length / 18)) === 0 || index === equityPoints.length - 1);
  return (
    <div className="chart-wrap equity-chart" role="img" aria-label={realized ? `Profitto netto realizzato cumulato: ${money(pnl?.net ?? 0)}. Periodo ${range}.` : `Andamento di equity e balance. Periodo ${range}.`}>
      <svg viewBox="0 0 760 255" preserveAspectRatio="none" aria-hidden="true" focusable="false">
        <defs>
          <linearGradient id="equityArea" x1="0" y1="0" x2="0" y2="1">
            <stop offset="0%" stopColor="#54ded0" stopOpacity="0.22" />
            <stop offset="100%" stopColor="#54ded0" stopOpacity="0" />
          </linearGradient>
          <filter id="glow"><feGaussianBlur stdDeviation="3" result="blur" /><feMerge><feMergeNode in="blur" /><feMergeNode in="SourceGraphic" /></feMerge></filter>
        </defs>
        {[46, 94, 142, 190, 238].map((y) => <line key={y} x1="14" x2="746" y1={y} y2={y} className="grid-line" />)}
        <g className="equity-line-layer">
          <path d={areaPath} className="tide-area" fill="url(#equityArea)" />
          {sampledIndexes.map((index) => <line key={index} x1={equityPoints[index].x} x2={equityPoints[index].x} y1={equityPoints[index].y} y2="241" className="tide-depth" />)}
          <path d={balancePath} className="balance-path" />
          <path d={equityPath} className="equity-path" filter="url(#glow)" />
          <circle cx={equityEnd.x} cy={equityEnd.y} r="4.5" className="end-dot" />
        </g>
      </svg>
      <div className="chart-axis" data-glass-label><span>Inizio</span><span>Metà periodo</span><span>Oggi</span></div>
    </div>
  );
}

function MetricCard({ label, value, detail, values, tone = "aqua", signValue, icon }: { label: string; value: string; detail: string; values: number[]; tone?: "aqua" | "violet" | "amber"; signValue?: number; icon: ReactNode }) {
  const color = tone === "violet" ? "#9f8cff" : tone === "amber" ? "#ffb85c" : "#56d9ca";
  return (
    <article className={`metric-card today-kpi glass-card ${tone}`}>
      <span className="today-kpi-icon" data-glass-label>{icon}</span>
      <div data-glass-label><p>{label}</p><strong data-sign={signValue === undefined ? undefined : valueSign(signValue)}>{value}</strong><small>{detail}</small></div>
      <MiniChart values={values} color={color} />
    </article>
  );
}

function Dashboard() {
  const [view, setView] = useState("overview");
  const mt5 = useMt5Accounts();
  const account = mt5.active;
  const activeAccountSynced = account && mt5.sync.state === "live" && mt5.sync.account === mt5AccountKey(account);
  const connectedPortfolio = view === "portfolio-accounts" || view === "portfolio" && account;
  const connectedView = account && ["overview", "analytics", "positions", "risk"].includes(view);
  const contentRef = useRef<HTMLDivElement>(null);
  const shellRef = useRef<HTMLElement>(null);
  const sidebarRef = useRef<HTMLElement>(null);
  const sidebarGlassRef = useRef<HTMLCanvasElement>(null);
  useEffect(() => {
    const applyHash = (behavior: ScrollBehavior) => {
      const target = window.location.hash.slice(1) || "overview";
      setView(target);
      requestAnimationFrame(() => {
        if (fullViews.has(target)) window.scrollTo({ top: 0, behavior });
        else document.getElementById(target)?.scrollIntoView({ behavior, block: "start" });
      });
    };
    const syncNavigation = () => applyHash(window.matchMedia("(prefers-reduced-motion: reduce)").matches ? "auto" : "smooth");
    applyHash("auto");
    window.addEventListener("hashchange", syncNavigation);
    window.addEventListener("popstate", syncNavigation);
    return () => {
      window.removeEventListener("hashchange", syncNavigation);
      window.removeEventListener("popstate", syncNavigation);
    };
  }, []);
  const [range, setRange] = useState<Range>("1M");
  const compactSidebar = useSyncExternalStore(subscribeToSidebarViewport, isCompactSidebarViewport, () => false);
  const [desktopMenuOpen, setDesktopMenuOpen] = useState(true);
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);
  const menuOpen = compactSidebar ? mobileMenuOpen : desktopMenuOpen;
  useSidebarMotion(shellRef, menuOpen, compactSidebar);
  const menuButtonRef = useRef<HTMLButtonElement>(null);
  const [privateMode, setPrivateMode] = useState(true);
  const [realized, setRealized] = useState(false);
  const { value: accountStart } = alphaAnalysisStart.useStore();
  const pnl = useMemo(() => realized || accountStart ? realizedResults(range, accountStart) : null, [range, accountStart, realized]);
  const stats = DASHBOARD_RANGE_STATS[range];
  const returnPct = pnl?.returnPct ?? stats.returnPct;
  const performance = `${returnPct >= 0 ? "+" : ""}${returnPct.toLocaleString("it-IT", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}%`;
  const rangeProfit = pnl?.net ?? stats.net;
  const riskState = ALPHA_ACCOUNT.riskScore < 35 ? "Calmo" : ALPHA_ACCOUNT.riskScore < 65 ? "Moderato" : "Elevato";
  const riskUsed = ALPHA_ACCOUNT.activeRisk / ALPHA_ACCOUNT.riskLimit * 100;
  const marginPressure = ALPHA_ACCOUNT.marginUsage / 20;
  const drawdownPressure = ALPHA_ACCOUNT.currentDrawdown / 8;
  const myfxbookLoginRequired = mt5.myfxbook.available && !mt5.myfxbook.signedIn;

  const closeMenu = () => {
    menuButtonRef.current?.focus({ preventScroll: true });
    if (compactSidebar) setMobileMenuOpen(false);
    else setDesktopMenuOpen(false);
  };

  const toggleMenu = () => {
    if (menuOpen) {
      closeMenu();
      return;
    }
    menuButtonRef.current?.focus({ preventScroll: true });
    if (compactSidebar) setMobileMenuOpen(true);
    else setDesktopMenuOpen(true);
  };

  const handleMenuKeyDown = (event: KeyboardEvent<HTMLElement>) => {
    if (event.key === "Escape" && menuOpen) {
      event.stopPropagation();
      closeMenu();
    }
    if (!compactSidebar || !menuOpen || event.key !== "Tab") return;

    const controls = event.currentTarget.querySelectorAll<HTMLButtonElement>("button:not(:disabled)");
    const first = controls[0];
    const last = controls[controls.length - 1];
    if (event.shiftKey && event.target === first) {
      event.preventDefault();
      last?.focus();
    } else if (!event.shiftKey && event.target === last) {
      event.preventDefault();
      first?.focus();
    }
  };

  const goTo = (target: string) => {
    setView(target);
    window.history.pushState(null, "", `#${target}`);
    window.dispatchEvent(new HashChangeEvent("hashchange"));
    if (compactSidebar && mobileMenuOpen) closeMenu();
  };

  return (
    <main ref={shellRef} className="app-shell" data-desktop-menu={desktopMenuOpen ? "open" : "closed"} data-mobile-menu={mobileMenuOpen ? "open" : "closed"}>
      <div className="ambient ambient-one" /><div className="ambient ambient-two" />
      {myfxbookLoginRequired && <section className="myfxbook-login" aria-labelledby="myfxbook-login-title">
        <div className="myfxbook-login-card glass-card">
          <div className="myfxbook-login-brand"><span><Orbit size={22} /></span>BlueSpherix</div>
          <h1 id="myfxbook-login-title">Accedi a Myfxbook</h1>
          <p>Usa l’email e la password del tuo account Myfxbook.</p>
          <form className="myfxbook-login-form" method="post" autoComplete="off" onSubmit={event => {
            event.preventDefault();
            if (mt5.myfxbook.busy) return;
            const fields = event.currentTarget.elements;
            const email = fields.namedItem("myfxbook-email");
            const password = fields.namedItem("myfxbook-password");
            if (!(email instanceof HTMLInputElement) || !(password instanceof HTMLInputElement)) return;
            const access = mt5.signInMyfxbook(email.value, password.value);
            password.value = "";
            void access;
          }}>
            <label htmlFor="myfxbook-email">Email Myfxbook
              <input id="myfxbook-email" type="email" placeholder="nome@esempio.it" autoCapitalize="none" spellCheck={false} required />
            </label>
            <label htmlFor="myfxbook-password">Password Myfxbook
              <input id="myfxbook-password" type="password" required />
            </label>
            <button type="submit" className="myfxbook-login-action" disabled={mt5.myfxbook.busy}>
              <LockKeyhole size={17} aria-hidden="true" /> {mt5.myfxbook.busy ? "Accesso in corso…" : "Accedi"}
            </button>
          </form>
          {mt5.myfxbook.error && <p className="myfxbook-login-error" role="alert">{mt5.myfxbook.error}</p>}
          <small><ShieldCheck size={14} aria-hidden="true" /> La sessione resta attiva finché l’app è aperta.</small>
        </div>
      </section>}
      <aside
        className="sidebar"
        ref={sidebarRef}
        inert={myfxbookLoginRequired}
        role={compactSidebar && menuOpen ? "dialog" : undefined}
        aria-label="Menu della dashboard"
        aria-modal={compactSidebar && menuOpen ? true : undefined}
        onKeyDown={handleMenuKeyDown}
      >
        <canvas ref={sidebarGlassRef} className="sidebar-glass-canvas" aria-hidden="true" />
        <canvas width={1} height={1} className="sidebar-motion-canvas" aria-hidden="true" />
        <button
          type="button"
          className="sidebar-toggle"
          ref={menuButtonRef}
          aria-label={menuOpen ? "Nascondi menu" : "Apri menu"}
          title={menuOpen ? "Nascondi menu" : "Apri menu"}
          aria-controls="primary-sidebar"
          aria-expanded={menuOpen}
          onClick={toggleMenu}
        >
          <PanelLeftClose className="sidebar-close-icon" size={19} aria-hidden="true" />
          <Menu className="sidebar-open-icon" size={20} aria-hidden="true" />
        </button>
        <div className="sidebar-content-clip" id="primary-sidebar" inert={!menuOpen}>
          <div className="sidebar-content">
            <div className="brand"><div className="brand-mark"><Orbit size={18} /></div><span>BlueSpherix</span></div>
            <div className="account-pill"><div className="avatar">{account ? "MT" : "BS"}</div><div><strong>{account?.account ?? DEMO_ACCOUNT_NAME}</strong><span><i /> {account ? mt5AccountKind(account) : "Dati dimostrativi"}</span></div><ShieldCheck size={15} aria-hidden="true" /></div>
            <div className="sidebar-navigation">
              <nav aria-label="Navigazione principale">
                <p className="nav-label">Workspace</p>
                {navItems.map(({ label, icon: Icon, target }) => {
                  const current = view === target || target === "portfolio" && view === "portfolio-accounts";
                  return <button className={current ? "active" : ""} aria-current={current ? "page" : undefined} key={label} onClick={() => goTo(target)}><Icon size={18} /><span>{label}</span>{label === "Lab" && <em>Beta</em>}</button>;
                })}
                <p className="nav-label spaced">Strumenti</p>
                <button className={view === "journal" ? "active" : ""} aria-current={view === "journal" ? "page" : undefined} onClick={() => goTo("journal")}><BookOpen size={18} /><span>Diario</span></button>
                <button className={view === "calendar" ? "active" : ""} aria-current={view === "calendar" ? "page" : undefined} onClick={() => goTo("calendar")}><CalendarDays size={18} /><span>Calendario</span><b>3</b></button>
                <button className={view === "markets" ? "active" : ""} aria-current={view === "markets" ? "page" : undefined} onClick={() => goTo("markets")}><TrendingUp size={18} /><span>Mercati</span></button>
                <button className={view === "tools" ? "active" : ""} aria-current={view === "tools" ? "page" : undefined} onClick={() => goTo("tools")}><Calculator size={18} /><span>Calcolatori</span></button>
              </nav>
              <div className="sidebar-bottom">
                <button className={view === "mt5" ? "active" : ""} aria-current={view === "mt5" ? "page" : undefined} onClick={() => goTo("mt5")}><Settings size={18} /><span>Conti collegati</span></button>
                <div className="sync-status"><span><Zap size={13} /> Anteprima</span><small>{activeAccountSynced ? `${accountProvider(account)} in sincronizzazione` : account ? `${accountProvider(account)} · ultimo snapshot` : "Nessun conto collegato"}</small></div>
              </div>
            </div>
          </div>
        </div>
      </aside>

      <div className="scrim" onClick={closeMenu} aria-hidden="true" />

      <section className="workspace" inert={myfxbookLoginRequired || compactSidebar && mobileMenuOpen}>
        <header className="topbar">
          <div className="topbar-start">
            <button className="command-search"><Search size={17} /><span>Cerca metriche, trade o strumenti…</span><kbd><Command size={12} /> K</kbd></button>
          </div>
          <div className="top-actions">
            <ThemeToggle />
            <button className={`privacy ${account || connectedPortfolio || privateMode ? "on" : ""}`} disabled={!!(account || connectedPortfolio)} onClick={() => setPrivateMode(!privateMode)}><LockKeyhole size={15} /><span>{account || connectedPortfolio || privateMode ? "Privato" : "Condiviso"}</span></button>
            <button className="icon-button" aria-label="Notifiche"><Bell size={18} /><i /></button>
            <div className="user-avatar">BS</div>
          </div>
        </header>

        <div className="content" ref={contentRef}>
          <IceGlass rootRef={contentRef} sidebarRef={sidebarRef} sidebarCanvasRef={sidebarGlassRef} />
          {connectedPortfolio && <Mt5Portfolio mt5={mt5} goTo={goTo} onDemo={() => { mt5.select(""); goTo("portfolio"); }} />}
          {view === "portfolio" && !connectedPortfolio && <Portfolio onMt5={() => goTo("portfolio-accounts")} />}
          {connectedView && <Mt5AccountView view={view} mt5={mt5} goTo={goTo} />}
          {!connectedView && view === "analytics" && <Analytics />}
          {!connectedView && view === "positions" && <Operations />}
          {!connectedView && view === "risk" && <Risk />}
          {view === "lab" && <Lab />}
          {view === "journal" && <Journal />}
          {view === "calendar" && <Calendar />}
          {view === "tools" && <MarketTools />}
          {view === "markets" && <MarketDashboard />}
          {view === "mt5" && <Mt5Monitor mt5={mt5} onPortfolio={() => goTo("portfolio-accounts")} />}
          <div className="today-dashboard" hidden={fullViews.has(view) || !!connectedView}>
          <section className="welcome today-welcome" id={connectedView ? undefined : "overview"}>
            <div><p className="date-line">Storico del rendiconto</p><h1>Panoramica.</h1><p>Risultati del registro dimostrativo integrato.</p></div>
            <span className={`risk-live-status ${riskUsed < 80 ? "calm" : riskUsed < 100 ? "warning" : "critical"}`}><i /> Ultima chiusura · {statementTime(DEMO_AS_OF)}</span>
          </section>

          <div className="demo-notice today-notice"><ShieldCheck size={16} data-glass-label /><span data-glass-label><strong>Riepilogo dimostrativo.</strong> Dataset statico separato dai conti Myfxbook. L’equity e i rendimenti percentuali partono da un capitale demo di {ALPHA_ACCOUNT.openingBalance.toLocaleString("it-IT", { useGrouping: "always" })} USD.</span></div>

          <section className="hero-grid today-hero">
            <article className="equity-card glass-card">
              <div className="equity-composition">
              <div className="card-head today-chart-head equity-story" data-glass-label>
                <div><p className="eyebrow">Equity dimostrativa</p><div className="equity-value"><strong>{money(ALPHA_ACCOUNT.equity)}</strong><span data-sign={valueSign(OPEN_PNL)}>{OPEN_PNL >= 0 ? <ArrowUpRight size={14} /> : <ArrowDownRight size={14} />} {signedMoney(OPEN_PNL)} aperto nel demo</span></div></div>
              </div>
              <div className="today-chart-controls" data-glass-label><div className="range-switch" aria-label="Periodo grafico">{(["1W", "1M", "3M", "1Y"] as Range[]).map((item) => <button key={item} aria-pressed={range === item} className={range === item ? "active" : ""} onClick={() => setRange(item)}>{item}</button>)}</div><div className="legend">{realized ? <span><i className="equity" /> Netto realizzato cumulato</span> : <><span><i className="equity" /> Equity</span><span><i className="balance" /> Balance</span></>}</div><button type="button" className="portfolio-export realized-toggle" aria-pressed={realized} onClick={() => setRealized(current => !current)}>P&amp;L realizzato</button>{accountStart && <small className="portfolio-caption">Storico dal {accountStart}</small>}</div>
              <EquityChart range={range} realized={realized} pnl={pnl} />
              <div className="chart-summary" data-glass-label><div><span>Rendimento</span><strong data-sign={valueSign(returnPct)}>{performance}</strong></div><div><span>{pnl ? "Netto realizzato" : "Profitto netto"}</span><strong data-sign={valueSign(rangeProfit)}>{money(rangeProfit)}</strong></div><div><span>Trade chiusi</span><strong className="confidence">{pnl?.trades ?? stats.trades}</strong></div></div>
              </div>
            </article>

            <article className="today-risk-card glass-card">
              <div className="section-head" data-glass-label><div><p className="eyebrow">Stato del rischio demo</p><h2>{riskState}</h2></div><span className={`status-badge ${riskUsed >= 80 ? "warning" : ""}`}><i /> {riskUsed >= 80 ? "Budget quasi pieno" : "Sotto controllo"}</span></div>
              <div className="today-risk-sphere" aria-label={`Indice di rischio ${ALPHA_ACCOUNT.riskScore} su 100`}>
                <div className="today-risk-orbit orbit-outer" /><div className="today-risk-orbit orbit-middle" /><div className="today-risk-orbit orbit-inner" />
                <div className="today-risk-core"><div data-glass-label><strong>{ALPHA_ACCOUNT.riskScore}</strong><span>su 100</span></div></div>
                <i className="today-risk-node node-margin" style={orbitalNodeStyle(marginPressure, 205, 42, 88)} aria-hidden="true" />
                <i className="today-risk-node node-open-risk" style={orbitalNodeStyle(riskUsed / 100, 305, 42, 69)} aria-hidden="true" />
                <i className="today-risk-node node-drawdown" style={orbitalNodeStyle(drawdownPressure, 108, 42, 50)} aria-hidden="true" />
              </div>
              <dl className="today-risk-legend" aria-label="Pressioni che compongono lo stato del rischio" data-glass-label>
                <div className="margin"><dt><i /> Margine</dt><dd>{ALPHA_ACCOUNT.marginUsage.toLocaleString("it-IT")}% <span>su 20%</span></dd></div>
                <div className="open-risk"><dt><i /> Rischio aperto</dt><dd>{ALPHA_ACCOUNT.activeRisk.toLocaleString("it-IT")}% <span>su {ALPHA_ACCOUNT.riskLimit.toLocaleString("it-IT")}%</span></dd></div>
                <div className="drawdown"><dt><i /> Drawdown</dt><dd>{ALPHA_ACCOUNT.currentDrawdown.toLocaleString("it-IT")}% <span>su 8%</span></dd></div>
              </dl>
              <p className="today-risk-copy" data-glass-label>Scenario demo senza esposizione aperta. Il drawdown è calcolato sul capitale dimostrativo.</p>
              <button className="text-action" data-glass-label onClick={() => goTo("risk")}>Apri Risk Center <ArrowRight size={15} /></button>
            </article>
          </section>

          <section className="metrics">
            <MetricCard icon={<TrendingUp size={17} />} label="Profitto mensile" value={signedMoney(DEMO_PERIOD_STATS["30G"].net)} detail={`${DEMO_PERIOD_STATS["30G"].trades} operazioni chiuse`} values={DEMO_EQUITY_SERIES["1M"]} signValue={DEMO_PERIOD_STATS["30G"].net} />
            <MetricCard icon={<Activity size={17} />} label="Drawdown massimo" value={`${ALPHA_ACCOUNT.maxDrawdown.toLocaleString("it-IT")}%`} detail={`Corrente ${ALPHA_ACCOUNT.currentDrawdown.toLocaleString("it-IT")}%`} values={DEMO_BALANCE_SERIES["1Y"]} tone="violet" />
            <MetricCard icon={<Target size={17} />} label="Profit factor" value={DEMO_PERIOD_STATS["30G"].factor.toLocaleString("it-IT")} detail={`${DEMO_PERIOD_STATS["30G"].wins} vincenti · ${DEMO_PERIOD_STATS["30G"].losses} perdenti`} values={DEMO_PERIOD_STATS["30G"].flow} tone="amber" />
          </section>

          <section className="lower-grid">
            <article className="positions-card glass-card" id="positions">
              <div className="section-head" data-glass-label><div><p className="eyebrow">Posizioni aperte</p><h2>{positions.length} posizioni · <span data-sign={valueSign(OPEN_PNL)}>{signedMoney(OPEN_PNL)}</span></h2></div><button className="quiet-button" onClick={() => goTo("positions")}>Vedi tutte <ArrowRight size={14} /></button></div>
              <div className="position-table">
                <div className="table-row table-header" data-glass-label><span>Strumento</span><span>Direzione</span><span>Volume</span><span>Apertura</span><span>Corrente</span><span>P&amp;L</span></div>
                {positions.map((position) => <button type="button" className={`table-row ${position.trend === "down" ? "negative-row" : ""}`} key={position.symbol} data-glass-underlight={positionUnderlight(position.result, ALPHA_ACCOUNT.balance)}><span className="symbol" data-glass-label><i>{position.symbol.slice(0, 2)}</i><strong>{position.symbol}</strong></span><span data-glass-label className={position.side === "Long" ? "long" : "short"}>{position.side === "Long" ? <ArrowUpRight size={14} /> : <ArrowDownRight size={14} />}{position.side}</span><span data-glass-label>{position.volumeLabel}</span><span data-glass-label>{position.open}</span><span data-glass-label>{position.currentPrice}</span><strong data-glass-label className={position.trend}>{position.pnl}</strong></button>)}
                {!positions.length && <p className="ledger-empty" data-glass-label>Il registro dimostrativo contiene soltanto operazioni chiuse.</p>}
              </div>
            </article>

            <article className="insight-card glass-card">
              <div className="insight-icon" data-glass-label><BrainCircuit size={20} /></div><p className="eyebrow" data-glass-label>Spherix insight</p><h2 data-glass-label>Fascia {BEST_SESSION_30D.name} · {signedMoney(BEST_SESSION_30D.net)}</h2><p data-glass-label>Nei 30 giorni dello storico questa fascia ha un profit factor di {BEST_SESSION_30D.factor.toLocaleString("it-IT")} e un win rate del {BEST_SESSION_30D.win.toLocaleString("it-IT")}%.</p><button data-glass-label onClick={() => goTo("analytics")}>Esplora il pattern <Sparkles size={15} /></button><small data-glass-label><ShieldCheck size={12} /> Calcolato su {BEST_SESSION_30D.trades} operazioni</small>
            </article>
          </section>

          <section className="story-card glass-card" id="story">
            <div className="section-head" data-glass-label><div><p className="eyebrow">Equity story</p><h2>Gli ultimi 30 giorni, in tre numeri.</h2></div><button className="quiet-button"><Sparkles size={14} /> Genera report</button></div>
            <div className="story-line" data-glass-label><div className="story-item positive"><span>1</span><div><small>{BEST_RECENT_TRADE.date}</small><strong>{BEST_RECENT_TRADE.symbol} · {BEST_RECENT_TRADE.side}</strong><p>La migliore operazione del periodo ha aggiunto <span data-sign={valueSign(BEST_RECENT_TRADE.netPnl)}>{money(BEST_RECENT_TRADE.netPnl)}</span> netti.</p></div></div><div className="story-item caution"><span>2</span><div><small>Perimetro dello storico</small><strong>{positions.length} posizioni aperte</strong><p>Il demo include solo posizioni chiuse.</p></div></div><div className="story-item positive"><span>3</span><div><small>Equity dimostrativa</small><strong>{money(ALPHA_ACCOUNT.equity)}</strong><p>Capitale demo iniziale più il risultato netto delle operazioni chiuse.</p></div></div></div>
          </section>

          <section className="calendar-strip"><div data-glass-label><CalendarDays size={19} /><span><strong>3 eventi ad alto impatto</strong> nelle prossime 24 ore</span></div><div className="event-pills" data-glass-label><span>13:30 · USD GDP</span><span>15:00 · USD Consumer Confidence</span><button onClick={() => goTo("calendar")}>Apri calendario <ArrowRight size={14} /></button></div></section>
          </div>
        </div>
      </section>
    </main>
  );
}

export default function Home() {
  return <Dashboard />;
}
