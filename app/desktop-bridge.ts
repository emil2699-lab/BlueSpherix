import type { Mt5Snapshot } from "./mt5-snapshot";

export type DesktopMyfxbookState = {
  available: true;
  signedIn: boolean;
  cancelled?: boolean;
  syncedAt: string | null;
  snapshots: Mt5Snapshot[];
};

export type DesktopBridge = {
  readDemoHistory?: () => Promise<{ content: string; source: "network" | "cache" } | null>;
  myfxbook?: {
    status: () => Promise<DesktopMyfxbookState>;
    signIn: () => Promise<DesktopMyfxbookState>;
    sync: () => Promise<DesktopMyfxbookState>;
    signOut: () => Promise<DesktopMyfxbookState>;
  };
};

export function desktopBridge(): DesktopBridge | null {
  if (typeof window === "undefined") return null;
  return (window as Window & { blueSpherixDesktop?: DesktopBridge }).blueSpherixDesktop ?? null;
}
