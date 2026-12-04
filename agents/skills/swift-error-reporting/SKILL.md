---
name: swift-error-reporting
description: Decide which failures a macOS app sends to Sentry (errors only), with which tags, and keep the app's error list in docs/errors.md. Use when writing a catch block, a throwing function, a new error enum or case, a fallback path, a data reader for another app's files, or when the user asks "should this alert", "send this to Sentry", "add error reporting", "which errors do we report", "update the error list". Not for crash reporter set-up (AlertingKitSentry is done) or for logging only (use os.Logger).
---

# Error reporting

## The test

- Handle every failure the code can handle: create the missing folder, retry, rebuild, ask the user. No fallback that hides a fault.
- Send only what the app cannot recover from and a developer must fix in code.
- Everything else is logged with `os.Logger` and shown to the user if they need to act.

## Classes

- Sentry gets errors only; there are no warnings.

| Class | Examples | Send |
|---|---|---|
| Crash | uncaught exception, `fatalError`, trap, signal | the SDK sends it; never capture it again |
| Broken invariant | `@unknown default` hit, own stored data fails to decode, own database write or migration fails, own file write fails, Keychain `OSStatus` other than not-found or user-cancel, StoreKit verification or unknown result, server reply our code cannot parse, a service the app needs did not start | yes, as an error |
| Handled in code | missing folder created, corrupt cache rebuilt, unverified entitlement skipped | no, log only |
| Other app changed | browser database or JSON format no longer parses, AppleScript reply no longer parses | yes, as an error, once per app per run |
| User or environment | user cancelled, permission not granted or denied, offline, timeout, target app not running, file the user deleted, wrong licence key, 4xx, 429, third-party 5xx | no, log only |
| Hang, watchdog kill | main thread blocked, out-of-memory kill | SDK options, not code; keep hang tracking off until MetricKit hang reports replace it |

- Mark the channel when a failure exists in one channel only (Direct or App Store) in `docs/errors.md`.

## Where to send

- Send once, at the layer that decides the outcome: a decorator such as `AlertingLicenceService` or the service method that catches; never at every layer it passes through.
- Never send per item inside a loop: one alert per operation run, the count in a tag.
- Never send from `beforeSend`, a view, a view model or a test double.
- Inject `any AlertSending` through the initialiser; the CLI, Shortcuts and tests get `NullAlertSender`.
- Rethrow or return the same result after sending; reporting never changes behaviour.

## Error types

- Every error enum the app owns gets `func isUnexpected() -> Bool` with an exhaustive `switch`, no `default`: a new case cannot compile until someone decides; `true` means sent.
- Associated values are low-cardinality: case names, codes, browser, operation; never paths, URLs, titles, keys, emails or free text.
- One case per cause: Sentry groups Swift errors by type and case, so a catch-all `failed(String)` hides different bugs in one issue.
- Wrap foreign errors (`NSError`, `SQLite`, `OSStatus`) in an app case that carries the domain and code as values.

## What an alert carries

| Field | Rule |
|---|---|
| error | the app's enum case; constant message, no interpolated data |
| `operation` | `area.action`, constant, for example `history.sync`, `licence.activate` |
| tags | the case's associated values plus state (`licenceState`, `browser`, `distribution`); at most ten, all low-cardinality |
| breadcrumbs | SDK lifecycle and log breadcrumbs; no `http` or `navigation` |

- Never sent: URLs, page titles, bookmarks, history, search text, file paths, profile names, licence keys, email or IP addresses, user content.

## Logging next to alerts

- Log every failure with `Logger(subsystem:category:)`, sent or not; codes and case names `privacy: .public`, user content private.
- Log at the same place the alert is sent, with the same operation name, so `log stream` and Sentry tell one story.

## Tests

- Each error enum: `isUnexpected()` for every case, parameterised.
- Each decorator: an unexpected error is sent once with operation and tags, then rethrown; an expected error is rethrown and not sent; a fake `AlertSending` records the calls.
- Never assert on logs.

## Error list

- Every app keeps `docs/errors.md`: one table per error type with case, cause, what the user sees, sent or not, where it is thrown.
- Add or change a row in the same change that adds or changes a case or a `catch`.
- Untyped failures (`fatalError`, logged-only catches) get rows too, under "Other failures".
- Read `docs/errors.md` first when debugging a Sentry issue or a user report.

## Sources

- Sentry, Capturing Errors for Apple: grouping by error domain, code and Swift enum case.
- Sentry, App Hangs and Watchdog Terminations for Apple: hang tracking false positives, MetricKit migration, out-of-memory kills.
- Firebase Crashlytics, Customize crash reports: no unique values in domain and code.
- Swiftmade, Sentry best practices: report only what you will fix; expected responses are not bugs; report once.
