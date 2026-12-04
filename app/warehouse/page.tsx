import type { Metadata, Viewport } from "next";
import WarehouseDashboard from "./WarehouseDashboard";
import { currentDedicatedWarehouseAccess } from "../../lib/warehouse/dedicatedAccess";

export const dynamic = "force-dynamic";

export const metadata: Metadata = {
  title: "Warehouse | TMS Wizard",
  robots: { index: false, follow: false },
  manifest: "/warehouse/manifest.webmanifest",
  appleWebApp: { capable: true, title: "TMS Warehouse", statusBarStyle: "default" },
  icons: { apple: "/driver/icon-192.png" },
};
export const viewport: Viewport = { width: "device-width", initialScale: 1, themeColor: "#0F1626" };
export default async function WarehousePage() {
  // Only the server can select the dedicated workspace. Office behavior is unchanged.
  let dedicated = null;
  try { dedicated = await currentDedicatedWarehouseAccess(); }
  catch { console.error("[warehouse] dedicated access lookup failed"); }
  return <WarehouseDashboard dedicated={dedicated} />;
}
