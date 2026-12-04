import "server-only";
import type { SupabaseClient } from "@supabase/supabase-js";
import { createApiSupabase } from "../api/server";
import { createAdminClient } from "../supabase/admin";
import { isUuid, TenantAccessError } from "../auth/serverTenantAccess";
import { OfficeEvidenceError, requireOfficeCaller } from "../pod/officeEvidence";

export type DedicatedWarehouseAccess = { tenantId: string; workspace: string; email: string | null };

type DedicatedTenant = Omit<DedicatedWarehouseAccess, "email">;

/** Only an explicit, non-revoked service-owned grant for the SAME active direct
 * driver and tenant confers Warehouse access. Never infer this from a profile,
 * email address, client-supplied role, staff membership or subcontractor link. */
export async function lookupDedicatedWarehouseAccess(
  admin: SupabaseClient, userId: string,
): Promise<DedicatedTenant | null> {
  if (!isUuid(userId)) return null;
  const grant = await admin.from("warehouse_driver_grants").select("tenant_id,driver_id")
    .eq("user_id", userId).is("revoked_at", null).maybeSingle();
  // Before the additive migration is installed, there are no dedicated grants.
  if (grant.error && ["42P01", "PGRST205"].includes(grant.error.code)) return null;
  if (grant.error) throw new TenantAccessError(500, "lookup-failed");
  if (!grant.data || !isUuid(grant.data.tenant_id) || !isUuid(grant.data.driver_id)) return null;
  const tenantId = grant.data.tenant_id, driverId = grant.data.driver_id;
  const [link, driver, tenant] = await Promise.all([
    admin.from("driver_users").select("id").eq("user_id", userId)
      .eq("tenant_id", tenantId).eq("driver_id", driverId).eq("active", true).limit(1).maybeSingle(),
    admin.from("drivers").select("id").eq("id", driverId)
      .eq("tenant_id", tenantId).eq("active", true).maybeSingle(),
    admin.from("tenants").select("id,name").eq("id", tenantId).maybeSingle(),
  ]);
  if (link.error || driver.error || tenant.error) throw new TenantAccessError(500, "lookup-failed");
  if (!link.data || !driver.data || !tenant.data) return null;
  return { tenantId, workspace: String(tenant.data.name ?? "Warehouse") };
}

export async function currentDedicatedWarehouseAccess(): Promise<DedicatedWarehouseAccess | null> {
  const client = await createApiSupabase();
  const { data: { user }, error } = await client.auth.getUser();
  if (error || !user) return null;
  const access = await lookupDedicatedWarehouseAccess(createAdminClient(), user.id);
  return access ? { ...access, email: user.email ?? null } : null;
}

export type WarehouseCaller = {
  admin: SupabaseClient; tenantId: string; userId: string;
  dedicated: boolean; vehicleScopes: string[];
};

/** Existing office access is unchanged; only a refused tenant authorization
 * can fall back to the narrowly scoped capability. All other errors propagate.
 * This helper is intentionally NOT used for any general office/API access. */
export async function requireWarehouseCaller(tenantId: unknown): Promise<WarehouseCaller> {
  try {
    const office = await requireOfficeCaller(tenantId);
    const vehicleScopes = [office.tenantId];
    if (office.authorized.tier !== "staff" && office.authorized.tenant.companyId)
      vehicleScopes.push(office.authorized.tenant.companyId);
    return { admin: office.admin, tenantId: office.tenantId, userId: office.userId, dedicated: false, vehicleScopes };
  } catch (error) {
    if (!(error instanceof TenantAccessError) || error.status !== 403) throw error;
  }
  if (!isUuid(tenantId)) throw new OfficeEvidenceError(400, "tenantId is required.");
  const client = await createApiSupabase();
  const { data: { user }, error } = await client.auth.getUser();
  if (error || !user) throw new OfficeEvidenceError(401, "You must be signed in.");
  const admin = createAdminClient();
  const access = await lookupDedicatedWarehouseAccess(admin, user.id);
  if (!access || access.tenantId !== tenantId) throw new TenantAccessError(403, "forbidden");
  return { admin, tenantId, userId: user.id, dedicated: true, vehicleScopes: [tenantId] };
}
