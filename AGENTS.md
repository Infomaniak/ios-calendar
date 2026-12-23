# AGENTS.md

## Project Summary

Infomaniak Calendar — a production iOS Calendar client supporting iPhone, iPad, and Mac Catalyst (iOS 16.4+).

- **Language:** Swift 6
- **UI:** SwiftUI (primary) with UIKit integration
- **Build system:** Tuist (project generation + SPM dependency management)
- **Linting:** SwiftLint, SwiftFormat
- **CI/CD:** GitHub Actions + Xcode Cloud
- **Commit style:** Conventional Commits
- **Tool version manager:** Mise (https://mise.jdx.dev/)

## Local Norms

### Command Patterns

```bash
# Install mise if it's not yet installed
curl https://mise.run | sh

# Bootstrap environment (required before build/lint/test)
mise install
eval "$(mise activate bash --shims)"

# Install SPM dependencies
tuist install

# Generate Xcode project
tuist generate --no-open

# Build
tuist build

# Lint and format (run before every PR)
swiftformat .
swiftlint --config .swiftlint.yml

# Run tests
tuist test # Or via Xcode Test Navigator
```

### Code Style

- **Platform support:** Guard UIKit imports and UIKit-only interaction code with `#if canImport(UIKit)` to keep shared views compatible with future native macOS support.

- **Naming:** Swift standard — `camelCase` for variables/functions, `PascalCase` for types.
- **SwiftUI property wrappers must be private:** `@State`, `@StateObject`, `@ModalState`, `@Environment`, `@EnvironmentObject` — enforced by custom SwiftLint rules.
- **Design System tokens — never use raw values:**
  - Spacing: `IKPadding.micro`, `.small`, `.medium`, etc. — not literal numbers.
  - Radii: `IKRadius.small`, `.medium`, `.large` — not literal numbers.
  - Icon sizes: `IKIconSize` constants.
  - Example: `.padding(value: .medium)` not `.padding(16)`.
- **Icons:** Every icon must come from the design system (`ESDSSymbols`). Import `ESDSSymbols` and use `ESDSSymbols.<symbol>.image` for standalone icons or `Label(title, symbol: ESDSSymbols.<symbol>)` with the existing `Label` extension. Use `ESDSSymbols.Symbol` for stored or computed icon values; do not use raw SF Symbol names (`Image(systemName:)`, `Label(..., systemImage:)`) or custom icon assets.
- **Symbol sizing:** Size symbols with `.font` using `IKIconSize` or a semantic text style. Remove legacy image-sizing frames when migrating symbols. Do not use `.resizable()`, `.scaledToFit()`, or the image-based `.iconSize` helper for symbols. Keep frames only when independently required by layout or animation; ordinary images and shapes still use frame-based sizing.
- **Localized strings:** Always use `CalendarResourcesStrings.Localizable.<key>`, never raw string literals.
- **Shared wording:** Prefer existing InfomaniakCoreUI translations, such as `buttonCopy`, over duplicating them in Calendar's Loco project.
- **DI:** Use `@LazyInjectService` or `@InjectService` for dependency injection; register via target assembly classes.
- **Concurrency:** Use `async/await` and structured concurrency. `RefreshActor` for background sync.
- **Observation:** Use the Observation framework (`@Observable`, `@State`, `@Environment(Type.self)`, `@Bindable`) instead of `ObservableObject`/`@Published`; mark injected services `@ObservationIgnored`.
- **KMP events (0.14.0):** Map `EventSummary` to `UIEventSummary` for day slices and lists; fetch `Event` with `getOccurrence` and map it to `UIEventDetails` for details. Upcoming alarms also contain an `EventSummary`.
- **Optional mapping:** Prefer `if let` over `Optional.map` for assigning optional values in initializers. When `.map` is used, write a closure (`.map { UIContact(contact: $0) }`), not an init reference (`.map(UIContact.init)`).
- **Formatting:** SwiftFormat excludes `DerivedData`, `Derived`, `Tuist`, `Project.swift`.
- **Model presentation:** Keep shared model data and SDK mapping in Core, with presentation extensions in a matching `Type+UI.swift` file in CoreUI (as with `EventDraft+UI` and `EventAlarmDraft+UI`). Alarm drafts store Swift values rather than KMP alarm objects; do not map unused alarm description, summary, attendees, or attachments.
- **Model extensions:** Group SDK initializers and `sdkValue` conversions in the same `public extension` of the model, and preview fixtures in a separate `public extension`.
- **Alarm terminology:** Use `Alarm` in code identifiers to match KMP; localized user-facing wording may use "reminder".
- **Availability wrappers:** Prefix helper functions that apply a modifier only on newer OS versions (with an `#available` fallback) with `adaptive`, e.g. `adaptiveLeadingToolbarTitleAlignment()`, `adaptiveGlass()`.


### PR Checklist

- Run `scripts/lint.sh` — no lint errors.
- Use Conventional Commits for commit messages.
- Use Design System tokens (IKPadding, IKRadius, IKIconSize) — no raw numeric values.
- Use `ESDSSymbols` for every icon.
- Localize all user-facing strings.
- Never use `ci_scripts/` locally.

### Release (Xcode Cloud)

- `ci_scripts/` are Xcode Cloud hooks; they only run for commits titled `chore: Release build…` and require `SENTRY_URL`, `SENTRY_AUTH_TOKEN`, `SENTRY_PROJECT`, `GITHUB_LOCAL_TOKEN`, `KCHAT_WEBHOOK_URL` and `KCHAT_PRODUCT_ICON`.
- After archiving, dSYMs are uploaded to Sentry, a `Beta-<version>-b<build>` GitHub prerelease is created and kChat is notified.
- Update `TestFlight/WhatToTest.*.txt` before each release build.

When writing code, always check that it compiles correctly with:
`tuist build`

Always format code with `swiftformat .` and lint with `swiftlint --config .swiftlint.yml`.

If files are missing from workspace, always use `tuist generate --no-open` to regenerate the Xcode project.
When adding dependencies, add them to `Project.swift and Package.swift` and run `tuist install` to fetch them.

### Learned Preferences

## Self-correction

> This section is for you, the future agent.
>
> 1. **New Norms:** If the user corrects you (e.g., "Don't use X, use Y"), add that rule to the "Local norms" section immediately so you don't make the mistake again.
> 2. **Refinement:** If you find this file is too verbose, prune it. Keep it high-signal.
