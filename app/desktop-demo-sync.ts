"use client";

import { useEffect, useState } from "react";
import { refreshAnalysisBounds } from "./analysis-preferences";
import { rebuildDemoData } from "./demo-data";
import { replaceDemoHistory } from "./demo-ledger";
import { rebuildPortfolioTrades } from "./portfolio-trades";

type DesktopHistory = { content?: string; source?: "network" | "cache" };
type DesktopWindow = Window & {
  blueSpherixDesktop?: { readDemoHistory?: () => Promise<DesktopHistory | null> };
};

/** Syncs only public demo trades in the native Mac wrapper; browsers keep using the bundled build. */
export function useDesktopDemoSync() {
  const [revision, setRevision] = useState(0);

  useEffect(() => {
    const bridge = (window as DesktopWindow).blueSpherixDesktop;
    if (!bridge?.readDemoHistory) return;
    let active = true;
    let checking = false;
    let lastCheck = 0;

    const sync = async () => {
      const now = Date.now();
      if (checking || now - lastCheck < 300_000) return;
      checking = true;
      lastCheck = now;
      try {
        const response = await bridge.readDemoHistory?.();
        if (!active || !response?.content) return;
        if (!replaceDemoHistory(JSON.parse(response.content))) return;
        rebuildDemoData();
        rebuildPortfolioTrades();
        refreshAnalysisBounds();
        setRevision(value => value + 1);
      } catch (error) {
        console.warn("BlueSpherix: aggiornamento dei trade non disponibile.", error);
      } finally {
        checking = false;
      }
    };

    const syncWhenVisible = () => { if (document.visibilityState === "visible") void sync(); };
    void sync();
    window.addEventListener("focus", sync);
    document.addEventListener("visibilitychange", syncWhenVisible);
    return () => {
      active = false;
      window.removeEventListener("focus", sync);
      document.removeEventListener("visibilitychange", syncWhenVisible);
    };
  }, []);

  return revision;
}
