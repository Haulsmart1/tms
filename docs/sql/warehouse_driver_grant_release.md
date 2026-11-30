# Dedicated Driver + Warehouse release gate

Draft implementation. No production assignment is included. Apply the new additive
migration only after the production schema, existing driver link, and migration
ordering are verified. The migration creates an empty service-owned capability
table; ordinary authenticated and anonymous clients have no access to it.

## Before any grant

- Confirm the production database is the one configured for the exact deployed
  TMS project. Confirm one exact existing auth user for the owner-authorized
  account, one active direct driver_users link, and the corresponding active
  drivers record in the intended tenant. Confirm the tenant's company identity.
- Confirm the direct link, driver ID and tenant ID all agree. Do not infer
  identity from the driver's display name or use a different email.
- Confirm no pre-existing dedicated grant and no ambiguous driver links.
- Run the complete typecheck, test suite, production build and authenticated
  preview acceptance using synthetic accounts in an isolated database.
- Test both login destinations, failed and consumed OTP, expired sessions,
  cross-tenant read and move rejection, no grant, revoked grant, missing active
  direct link, and an existing office caller. Confirm other office APIs remain
  unchanged. Check mobile dashboard switching with unsent driver work retained.
- Verify SQL function tenant isolation and existing audit/evidence retention.
  No test on live customer jobs.

## Assignment and rollback

Only after those gates pass and the exact production deployment is confirmed,
use a transaction as a database administrator to insert exactly one grant
with the verified user_id, tenant_id and driver_id. Never alter profiles,
roles, driver_users, drivers, jobs, evidence or other accounts. The table
has no service-role write privileges by design. Review the returned row and
re-read the direct driver link and active driver record, then commit only if
all checks agree. Verify an actual authenticated Warehouse read and Driver
dashboard access under that identity without signing off or moving live jobs.
If not verified, do not report success. Revoke the grant by updating only its
revoked_at as a database administrator; do not deactivate the driver or
remove evidence. Keep the grant migration additive on rollback.

No actual identities, credentials or production grant rows are stored here.
