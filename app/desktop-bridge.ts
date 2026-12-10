import type { Mt5Snapshot } from "./mt5-snapshot";

export type DesktopMyfxbookState = {
  available: true;
  signedIn: boolean;
  syncedAt?: string;
  snapshots: Mt5Snapshot[];
};

export type DesktopBridge = {
  myfxbook?: {
    status: () => Promise<DesktopMyfxbookState>;
    signIn: (email: string, password: string) => Promise<DesktopMyfxbookState>;
    sync: () => Promise<DesktopMyfxbookState>;
    signOut: () => Promise<DesktopMyfxbookState>;
  };
};

export function desktopBridge(): DesktopBridge | null {
  if (typeof window === "undefined") return null;
  return (window as Window & { blueSpherixDesktop?: DesktopBridge }).blueSpherixDesktop ?? null;
}
