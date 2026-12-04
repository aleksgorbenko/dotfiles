# Testing Requirements

## Minimum Test Coverage: 80%

Test Types (ALL required):
1. **Unit Tests** - Individual functions, utilities, components
2. **Integration Tests** - API endpoints, database operations
3. **E2E Tests** - Critical user flows (framework chosen per language)

## Test-Driven Development

MANDATORY workflow:
1. Write test first (RED)
2. Run test - it should FAIL
3. Write minimal implementation (GREEN)
4. Run test - it should PASS
5. Refactor (IMPROVE)
6. Verify coverage (80%+)

## Troubleshooting Test Failures

1. Use **tdd-guide** agent
2. Check test isolation
3. Verify mocks are correct
4. Fix implementation, not tests (unless tests are wrong)
5. Never modify production code solely to make a test pass

## Verification Gates

- Never use logs as a test assertion target or as a dependency-injection seam
- Never exclude source files from coverage to reach the floor; add tests instead
- Test logic through protocol fakes; test a live system adapter only in an app-hosted integration test against a local system store (data protection Keychain), never against a production service, payment flow or network API
- For UI/UX changes, exercise the change in a real running instance before merge — golden path plus at least one edge case
- Launch the app yourself with `make run` after every app change; never ask the user to build, launch or rebuild it
- Run lint, format, test and build through the project's Makefile targets, never the underlying tool directly
- Treat a linter or test run that reports no findings as unverified until it shows a non-zero count of files or tests checked
- Run every test target through the build system that builds the shipped app, not only the package-level runner
- While iterating, run only the UI tests that cover the change (a `TESTS=` filter); run the full UI suite once, before merging

## Agent Support

- **tdd-guide** - Use PROACTIVELY for new features, enforces write-tests-first
