import { createClient } from "@supabase/supabase-js";
import { beforeEach, expect, it, vi } from "vitest";
const id = (n: number) => `00000000-0000-4000-8000-${String(n).padStart(12, "0")}`;
const state = vi.hoisted(() => ({ grant: true, link: true, driver: true, tenant: true, missing: false,
  fault: false, actor: "", sdk: null as unknown, office: false }));
vi.mock("../api/server", () => ({ createApiSupabase: async () => ({
  auth: { getUser: async () => ({ data: { user: state.actor ? { id: state.actor, email: "driver@example.test" } : null }, error: null }) },
}) }));
vi.mock("../supabase/admin", () => ({ createAdminClient: () => state.sdk }));
vi.mock("../pod/officeEvidence", async (original) => {
  const actual = await original<typeof import("../pod/officeEvidence")>();
  return { ...actual, requireOfficeCaller: async (tenantId: unknown) => {
    if (state.office) return { admin: state.sdk, tenantId, userId: state.actor, authorized: { tier: "staff", tenant: { companyId: null } } };
    const { TenantAccessError } = await import("../auth/serverTenantAccess");
    throw new TenantAccessError(403, "forbidden");
  } };
});
import { lookupDedicatedWarehouseAccess, requireWarehouseCaller } from "./dedicatedAccess";
const tenantId = id(1), userId = id(2), driverId = id(3);
let reads: URL[];
beforeEach(() => {
  Object.assign(state, { grant: true, link: true, driver: true, tenant: true, missing: false, fault: false, actor: userId, office: false });
  reads = [];
  state.sdk = createClient("https://fixture.invalid", "synthetic-key", { auth: { persistSession: false }, global: { fetch: async input => {
    const u = new URL(String(input)); reads.push(u);
    if (u.pathname.endsWith("/warehouse_user_grants")) {
      if (state.missing) return Response.json({ code: "PGRST205", message: "missing" }, { status: 404 });
      if (state.fault) return Response.json({ code: "XX000", message: "failure" }, { status: 500 });
      const match = u.searchParams.get("user_id") === "eq." + userId && u.searchParams.get("revoked_at") === "is.null";
      return Response.json(state.grant && match ? [{ tenant_id: tenantId }] : []);
    }
    if (u.pathname.endsWith("/driver_users")) return Response.json(state.link && u.searchParams.get("user_id") === "eq." + userId &&
      u.searchParams.get("tenant_id") === "eq." + tenantId && u.searchParams.get("driver_id") === "eq." + driverId &&
      u.searchParams.get("active") === "eq.true" ? [{ id: id(4) }] : []);
    if (u.pathname.endsWith("/drivers")) return Response.json(state.driver && u.searchParams.get("id") === "eq." + driverId &&
      u.searchParams.get("tenant_id") === "eq." + tenantId && u.searchParams.get("active") === "eq.true" ? [{ id: driverId }] : []);
    if (u.pathname.endsWith("/tenants")) return Response.json(state.tenant && u.searchParams.get("id") === "eq." + tenantId ? [{ id: tenantId, name: "Test tenant" }] : []);
    return Response.json([]);
  } } });
});
it("authorizes only the granted tenant without any active driver or link", async () => {
  state.link = false; state.driver = false;
  const caller = await requireWarehouseCaller(tenantId);
  expect(caller).toMatchObject({ userId, tenantId, dedicated: true, vehicleScopes: [tenantId] });
  expect(reads).toHaveLength(2);
  expect(reads.some(u => /\/driver_users$|\/drivers$/.test(u.pathname))).toBe(false);
  await expect(requireWarehouseCaller(id(99))).rejects.toMatchObject({ status: 403 });
});
it.each(["grant", "tenant"] as const)("fails closed when %s is absent", async key => {
  state[key] = false;
  await expect(requireWarehouseCaller(tenantId)).rejects.toMatchObject({ status: 403 });
});
it("never guesses from another identity or a signed-out session", async () => {
  state.actor = id(99);
  await expect(requireWarehouseCaller(tenantId)).rejects.toMatchObject({ status: 403 });
  state.actor = "";
  await expect(requireWarehouseCaller(tenantId)).rejects.toMatchObject({ status: 401 });
});
it("treats a not-yet-applied migration as no access, not permission", async () => {
  state.missing = true;
  await expect(lookupDedicatedWarehouseAccess(state.sdk as ReturnType<typeof createClient>, userId)).resolves.toBeNull();
});
it("does not bypass lookup errors", async () => {
  state.fault = true;
  await expect(requireWarehouseCaller(tenantId)).rejects.toMatchObject({ status: 500 });
});
it("preserves existing office path without consulting the new grant", async () => {
  state.office = true;
  expect(await requireWarehouseCaller(tenantId)).toMatchObject({ dedicated: false, vehicleScopes: [tenantId] });
  expect(reads).toHaveLength(0);
});
