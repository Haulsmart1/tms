# Warehouse-only release gate

Supersedes dual-access PR #95. Additive, empty dedicated capability for an existing auth identity, scoped to one tenant and independent of driver records. The table is service-role read-only; no ordinary client privileges. No actual identities or credentials are stored here.

## Release gates

- Verify the production deployment, actual database, migration ordering, intended tenant and exact existing auth identity. Verify the current driver and driver_users link, no other active portal roles, and no staff/admin access. Do not create a new identity.
- Run full tests, typecheck, production build, and isolated authenticated browser/mobile acceptance. Exercise normal login, warehouse login, legacy driver bookmarks, expired session, failed OTP, revoked or missing grant, and cross-tenant reads/moves. Confirm other driver and office paths are unchanged. Test online and offline behavior; confirm pending driver evidence has synced before switching.
- Verify server-side warehouse RPC tenant isolation and rollback candidate. No testing by changing live jobs or evidence.
- Confirm active allocations and obtain owner instructions for outstanding live jobs before deactivation. Never silently reassign or change job status. Preserve historical driver records and evidence.

## Assignment and rollback

Only after tested release is live and owner allocation instructions are resolved, use a guarded database transaction to grant the verified existing auth user and tenant in warehouse_user_grants and disable the matching driver_users link and driver active flag. Preserve records. Verify no active allocations, no other accounts changed, and authenticated Warehouse access (with no Driver access). Stop and roll back if any check fails. Rollback restores the exact previous driver/link state only when operationally safe and revokes the dedicated grant. Keep the additive migration; no live job, evidence or profile changes are included in this release.
