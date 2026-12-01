# Role Flow Test Matrix

Scope: implemented local Flutter/SQLite behavior as of this repository state. These tests do not claim multi-device or backend authorization coverage.

| Role | Step | Implemented local behavior | Automated coverage |
| --- | --- | --- | --- |
| Customer | Create order | Valid customer selects an online, verified technician offering the service; the order starts as `waiting`. | `test/order_bloc_test.dart` - creation and eligibility tests |
| Customer | Cancel order | The order owner can cancel only while `waiting`. Cancellation after acceptance is rejected by the current BLoC. | `test/order_bloc_test.dart` - lifecycle ownership test |
| Customer | Submit review | Only the completed order's customer can submit one 1-5 rating; local technician average is recalculated. | `test/order_bloc_test.dart` - review test |
| Technician | Accept | Eligible technician can accept a matching waiting order; assignment and acceptance timestamp are stored. | `test/order_bloc_test.dart` - lifecycle transition test |
| Technician | Start service | Assigned technician can change an accepted order to `ongoing`. | `test/order_bloc_test.dart` - lifecycle and ownership tests |
| Technician | Complete | Assigned technician can complete an ongoing order with a valid final price; count and local audit log update. | `test/order_bloc_test.dart` - lifecycle transition test |
| Technician | Landing route | Verified technician lands on the dashboard; missing, unverified, or lookup-failed profile lands on pending verification. | `test/router_role_guard_test.dart` |
| Admin | Route guard | Only `admin` may open dashboard and implemented technician/location moderation routes. | `test/router_role_guard_test.dart` |
| Admin | Moderation mutation | The screens issue local SQLite approve/reject mutations for technician profiles and locations. | Not automated as an authorization guarantee; see limitations |

## Deliberately Untestable Here

- `DatabaseService.sync()` is a no-op, so no test can prove real-time cross-device orders, technician tracking, chat, moderation propagation, or push delivery.
- Route guards and moderation are client-side only. Local SQLite has no server-enforced roles/RLS, so automated local tests cannot establish production authorization or tamper resistance.
- Notifications use an external ntfy endpoint and are intentionally not exercised by tests; focused tests use an invalid local endpoint and assert persisted state instead.
- Map tiles, GPS/geocoding, remote uploads, payment confirmation, and AdMob fill/consent depend on device, network, third-party configuration, or platform services and are outside this deterministic suite.
- Cancellation is intentionally documented as `waiting`-only because the current BLoC rejects accepted orders despite `OrderModel.canCancel` also returning true for `accepted`; no production behavior was changed for this test task.
