# Errors

Every failure __APP__ can hit, whether it reaches Sentry, and where it starts. Rules: skill `swift-error-reporting`. Add a row in the same change that adds an error case or a `catch`.

## Crashes

| Failure | Sent | Severity |
|---|---|---|
| Uncaught exception, `fatalError`, signal | by the Sentry SDK when crash reports are on | fatal |

## Other failures

| Failure | Where | Today | Sent | Severity |
|---|---|---|---|---|
