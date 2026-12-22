# Pinned contracts

These are **not** edited here. They are downloaded from the backend's CI
artifact and committed, so a build is reproducible and a contract change is a
reviewable diff rather than something that shifts under the app.

| | |
|---|---|
| Backend commit | `6051a29` (main after PR #111: contracts 5.0.0, version only) |
| CI run | [`51110123453`](https://github.com/viperdavethesnake/bellas-reef/actions/runs/51110123453) (`client-contracts` artifact) |
| Pinned on | 2026-12-22 |
| OpenAPI | 3.1.0, 29 paths |
| Contracts version | 5.0.0 |
| Frame schema | v1 |

Pinned from main, off the run for the squash-merge commit itself.

## Refreshing

```sh
./scripts/pin-contracts.sh          # latest green run on main
./scripts/pin-contracts.sh <run-id> # a specific run
```

A refresh that changes generated types shows up as compile errors in
`BellasReefKit`. That is the point — PRD G3.

## What 3.0.0 → 3.5.0 added

Recorded because the gap, not any missing screen, is what made half the app's
adoption work impossible. The vendored spec sat at 3.0.0 while the hub served
3.5.0, so the generator faithfully produced a correct client for a contract five
minors out of date and every downstream check passed.

| Operation | Why it was missing from the app |
|---|---|
| `POST /api/v1/pair/claim` (`claimPairing`) | the second-device journey has no approver without it |
| `pairing_code` on the 202 pair body | the waiting device had nothing to display |
| `POST /api/v1/devices` (`bindDevice`) | device adoption had no method to call |
| `DELETE /api/v1/devices/{id}` (`unbindDevice`) | a wrongly-bound channel was taken forever |
| `GET /api/v1/capabilities` (`listCapabilities`) | — |

CI's "Contracts are in sync" step compares the two copies in *this* repo, which
catches a hand-edit and cannot catch this. The backend gained a CI step that
diffs its generated spec against its committed one; keeping these files current
still means running `pin-contracts.sh` after a backend contract change.

## What 3.5.0 → 3.6.0 added

`DeviceView` gained an optional `channel` (string, nullable): the binding's
physical channel (a PWM channel number or a 1-Wire ROM), `None` once the
device's binding is released. Additive and non-breaking — the generator's
`DeviceView` struct grows one more optional property, nothing else in the spec
moved. Lets an adopted-device row show which physical channel it claims,
matching the available-channel rows, which already showed it.

## What 3.6.0 → 3.7.0 added

The new-owner experience: a factory-reset hub has devices in its registry that
nobody has claimed yet, and this is the surface for readopting or forgetting
them.

| Symbol | Why it was missing from the app |
|---|---|
| `Info.setup_mode` (`setupMode`) | nothing told the client the hub is unclaimed and pairing wants a setup code |
| `PairRequest.setup_code` (`setupCode`) | the field that carries the code in setup mode; required/rejected server-side, not client-validated |
| `POST /api/v1/pair` 429 | setup-code attempts are now rate-limited; `pair()` gained a `tooManyRequests` outcome |
| `POST /api/v1/pair` 422 | dropped its typed `HTTPValidationError` body — description-only now, matching `bindDevice`/`history` |
| `AuditEvent.action` | the audit log's category system needed a machine-readable action alongside its free-text `event` |
| `DeviceView.adopted` (required, non-optional `Bool`) | distinguishes a device this owner has claimed from one left in the registry by a previous owner |
| `POST /api/v1/devices/{id}/readopt` (`readoptDevice`) | claims an unadopted device into this owner's registry |
| `POST /api/v1/devices/{id}/forget` (`forgetDevice`) | discards an unadopted device instead of claiming it |

`DeviceView.adopted` being required broke the one place in `BellasReefKit`
that hand-builds a `DeviceView` fixture
(`EquipmentRowsTests.EquipmentFixtures.device`) — updated to pass
`adopted: true`, since every fixture there represents an already-adopted
actuator. `HubClient.pair(clientName:)`'s switch gained a `.tooManyRequests`
case; the dropped typed 422 body needed no call-site change because the
existing `.unprocessableContent` case never read the body.

## What 3.7.0 → 3.8.0 added

Hold transition (backend spec 2026-08-17): an override carries how the light
moves to it and away from it.

| Symbol | Why it was missing from the app |
|---|---|
| `OverrideRequest.transition` (`snap` \| `ramp`, server default `ramp`) | the Lighting tab had no way to ask for a snap; every hold slewed at 1 %/s |
| `OverrideView.transition` (required) | the grant echoes what was asked, so the optimistic hold row can show it |
| `OverrideContext.transition` (required, on every state frame's `override`) | the active-hold row can say what will happen at release/expiry |

Additive. `OverrideView.transition` and `OverrideContext.transition` being
required broke the kit's hand-built fixtures (`OverrideTests` JSON stubs,
`LightingFixtures.override`) — updated to carry it, and `HubClient.hold`
gained a `transition:` parameter so the app always sends the choice
explicitly rather than relying on the server default.

## What 3.8.0 → 4.0.0 changed

Nothing on the wire. The backend made `open()` a required member of its
`ActuatorDriver` Protocol — the third versioned contract, the one hardware
drivers implement — and a required member added to a Protocol is MAJOR under
its own semver table (`docs/contracts/nats-subjects.md` §5), so the shared
version number moved. `openapi.json` differs from 3.8.0 in `info.version`
only; the generated client is byte-for-byte the same, no fixture moved, and
the `/info` screen simply reads `contracts 4.0.0` off the hub. Pinned so the
number the app shows is the number the hub serves.

## What 4.0.0 → 4.2.0 added

4.1.0 is the lighting schedule library (backend spec 2026-08-19, PR #60);
4.2.0 is chip state on the wire (spec 2026-08-19, PRs #61/#62). Both minors
are additive; no generated type changed shape, so no fixture broke — the work
is new `HubClient` wrappers and new screens, not repair.

| Symbol | Why it was missing from the app |
|---|---|
| `GET/POST /api/v1/lighting/schedules` (`listSchedules`/`createSchedule`) | the schedule library had no surface |
| `GET/PUT/DELETE /api/v1/lighting/schedules/{id}` (`getSchedule`/`updateSchedule`/`deleteSchedule`) | edit/rename/delete of a curve |
| `PUT/DELETE /api/v1/lighting/channels/{channel_id}/schedule` (`assignSchedule`/`unassignSchedule`) | a curve could not be pointed at a light |
| `ScheduleView` / `ScheduleRequest` / `SchedulePoint` / `ScheduleAssignRequest` / `Locale` | the curve's wire shape (`points` are `{at: "HH:MM:SS", duty: 0–1}`; `Locale` is schema-now, consumed by solar v2) |
| `GET /api/v1/hardware` (`listHardware`) | the Hardware leaf had no per-chip data source (option A ruling, 2026-08-18) |
| `ChipStateView` | what a chip's own registers say — prescaler, measured oscillator, INVRT, initialised |

`forgetDevice` changed description text only — same response codes, no
call-site change.

## What 4.2.0 → 4.3.0 added

The hub status page (backend spec 2026-08-31): the hub machine's own vitals
on the System tab.

| Symbol | Why it was missing from the app |
|---|---|
| `GET /api/v1/hub-status` (`getHubStatus`) | the Hub status leaf had no data source |
| `HubStatusView` | load 1/5/15, cores, memory total/available (kB), nullable `temp_c`, uptime, `updated_at` |

Additive; no generated type changed shape, no fixture broke. 404 is
documented ("no host status published yet") and the wrapper returns `nil`
for it — a fresh boot or a pre-4.3.0 hub reads as unavailable, not as an
error.

## What 4.3.0 → 4.4.0 added

History export (backend spec 2026-09-03, PR #102): the whole of one device's
record for a window, as a file, instead of the downsampled view the chart
draws.

| Symbol | Why it was missing from the app |
|---|---|
| `GET /api/v1/history/export` (`historyExport`) | the History tab could show a week and hand over none of it |
| `HistoryExport` | the JSON form — `device_id`, `metric`, `start`, `end`, and every stored sample |
| `ExportSample` | one reading as written: `at`, `value`, nullable `quality`. Nothing aggregated |

Nothing was removed, and the export operation and its two schemas are purely
additive. **One existing type did change shape**, though, and it is named here
because the first draft of this section claimed none had:

| Symbol | 4.3.0 | 4.4.0 |
|---|---|---|
| `AuditEvent.subject` | `"type": "string"` | `"type": ["string", "null"]` |

The generated property widened from `Swift.String` to `Swift.String?`. It
arrives with this pin but it is not the export's doing — it is backend #98
(the TOFU / setup-code grant fix), whose contract change had not been pinned
here until now.

It broke nothing, and the reason is worth writing down rather than trusting to
a green build: **nothing in this app reads `AuditEvent.subject`.** The audit
log derives its subject from `device_id` and the event payload instead
(`AuditRow.subjectId` / `AuditRow.subjectName`, called from `AuditLogView`), a
change made back when `subject` turned out to be the constant
`bellasreef.audit.auth` on every row. A widening to optional is source-breaking
wherever the value is actually used, so the build stayed green only because
that use had already been removed for unrelated reasons. Had it not been, this
would have been a repair, not a re-pin.

Two things about the operation that shape the client code, both visible in
the spec above rather than guessed:

- The 200 declares **two** content types — `text/csv` and
  `application/json` — so the generated `Ok.Body` is an enum with a
  `.csv(HTTPBody)` case and a `.json(HistoryExport)` case. Which one arrives
  is decided by the `format` query parameter, not by content negotiation.
- The `Content-Disposition` filename the endpoint sets was, at the first
  4.4.0 pin, documented in the handler but **not declared as a response
  header** in the spec, so the generator emitted no `Ok.Headers` and the
  value never reached a call site. `HubClient` lifted it out of the raw
  response with a middleware and fell back to building the same name locally
  (`ExportFilename`). Backend #104 declared the header; see the re-pin below.

## 4.4.0 re-pinned (2026-09-09): `Content-Disposition` declared

Same contracts version, one spec change: backend PR #104 declared
`Content-Disposition` under the `historyExport` 200's `headers`. The
generator now emits `Operations.historyExport.Output.Ok.Headers` with an
optional `contentDisposition`, and `HubClient.exportHistory` reads the hub's
filename off that instead of the middleware. `ContentDispositionMiddleware`
and `ResponseDispositionSink` are deleted; the `ContentDisposition.filename`
parser stays, because the header's value still needs its filename lifted out.

The header is declared but not `required`, so the property is `String?` and
the `ExportFilename.build` fallback is still live. The two wrapper tests that
cover this — the hub's own name is used, and a missing header falls back —
were written against the transport, not the middleware, so they pass unchanged
on either mechanism. That is what let this be a re-pin rather than a repair.

## What 4.5.0 → 5.0.0 changed

Nothing on the wire. 5.0.0 is the MAJOR that backend #98 owed: it re-typed
`AuditEvent.subject` from `str` to `str | None` under a MINOR, and that
change reached this repo with the 4.4.0 pin (see above). Ruled 2026-09-04
that the next contracts change would ship as 5.0.0; 4.5.0 was that change and
went out as MINOR, so backend #111 carries the number as a version-only
release.

`openapi.json` differs from 4.5.0 in `info.version` only, and
`stream-frames.schema.json` is unchanged. The generated client is
byte-for-byte the same and no fixture moved. The one place the app reads the
contracts version for behaviour is `TankMonitor.sendsHostFrames`, which
compares major and minor as a tuple against (4, 5), so 5.0.0 still reads as
"sends host frames"; `HubReportingTests.versionGate` already covers the
`"5.0.0"` case. Pinned so the number the app shows is the number the hub
serves.
