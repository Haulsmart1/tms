import type { ReactNode } from "react";
import type { Metadata, Viewport } from "next";
import { redirect } from "next/navigation";
import { currentDedicatedWarehouseAccess } from "../../lib/warehouse/dedicatedAccess";
import DriverPwa from "./DriverPwa";
import DriverSessionBoundary from "./DriverSessionBoundary";

import DriverGpsTracker from "./DriverGpsTracker";
import DriverWorkspaceLink from "./DriverWorkspaceLink";

export const metadata: Metadata = {
  title: "TMS Wizard Driver",
  manifest: "/driver/manifest.webmanifest",
  appleWebApp: { capable: true, title: "TMS Driver", statusBarStyle: "black-translucent" },
  icons: { apple: "/driver/icon-192.png" },
};
export const viewport: Viewport = { width: "device-width", initialScale: 1, themeColor: "#0F1626" };

export default async function DriverLayout({
  children,
}: Readonly<{
  children: ReactNode;
}>) {
  // Redirect a verified warehouse-only identity even from old driver bookmarks.
  // Do not catch the redirect; preserve existing driver behavior on lookup outage.
  let warehouseOnly = false;
  try { warehouseOnly = Boolean(await currentDedicatedWarehouseAccess()); }
  catch { console.error("[driver] warehouse access lookup failed"); }
  if (warehouseOnly) redirect("/warehouse");
  return (
    <>
      <DriverPwa />
      <DriverWorkspaceLink />
      <DriverGpsTracker />
      <DriverSessionBoundary>{children}</DriverSessionBoundary>
    </>
  );
}
