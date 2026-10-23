# Product

<!-- impeccable:product-schema 1 -->

## Platform

ios

## Users

People who own and drive their own car (one or a few), anywhere in the world. They pay for fuel, service, repairs, insurance, tax and parking, and want to know what the car really costs them. Two moments matter equally: logging a payment right after it happens (at the pump or the workshop, one-handed, in a few seconds) and looking back later (this month, this year, where the money went).

## Product Purpose

motlo records what a car costs and shows it plainly. Success is an owner who logs every payment without friction and can answer "what does this car cost me?" at a glance.

## Positioning

Four things together, none of them alone:

- **Fastest logging:** a payment is in within seconds, with its own keypad and sensible defaults (last category, today, the car's current odometer).
- **A clear overview:** month and year at a glance, per car, never mixing currencies.
- **Simple and private:** no account, no ads, no data collected; nothing beyond what an owner needs.
- **Character:** a warm companion for the car, not a dry accounting tool.

## Operating Context

- Logging happens on the go, often standing, often one-handed, sometimes in poor light or bright sun at a station.
- Reviewing happens seated, browsing months, searching notes, filtering by category.
- Works in every country without knowing any: distance unit from the device's measurement system, currency per vehicle (default `Locale.current.currency`), names translated in the String Catalog. No country picker, no plate format.

## Capabilities and Constraints

- Two tabs today: Garage (the selected car's summary and latest expenses) and Expenses (every expense by month, search, category filter, detail with edit and delete). Add/edit vehicle, add/edit expense. Local store only; Pro and iCloud sync were built and removed and may return.
- Categories: fuel, maintenance, repair, insurance, tax, parking, other. Amounts are integers in the currency's minor unit; currencies are never summed together ("₺3.110 + €120").
- SwiftUI, Swift 6, iPhone only, iOS 17+, portrait. Standard components take Liquid Glass on iOS 26 automatically. No third-party SDKs; App Store privacy label stays "Data Not Collected".
- English source strings, Turkish translation; language follows iOS settings.
- The project grows one feature per request; features are not added unasked.

## Brand Commitments

- Name always lower case: **motlo**.
- Brand blue `#2E6FE8` (icon gradient `#4B9DFD → #1E6DE9`).
- The plate drawn as a real plate (white, black lettering, European proportions, no country band) is the car's identity.
- The smiling-car mascot and app icon may change in a redesign.

## Evidence on Hand

- The last shipped app's structure (git `a4aa0b7`) and the current code are the reference for flows the owner liked: a Garage summary with recent items and See All, a history list with search and filter, a record detail with Edit and Delete.
- No testimonials, ratings, press or usage data exist; none may be invented.

## Product Principles

1. A payment logged in seconds beats a perfect record logged never.
2. Each screen is its own concept (summary, history, entry); they share a system, not a layout.
3. Show the owner's own numbers plainly; never mix currencies, never guess.
4. Know no country: derive locale-dependent behaviour from the device and the owner's data.
5. Warm, not childish: personality lives in details, not decoration.
