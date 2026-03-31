# ARIA

ARIA is a native SwiftUI iOS scaffold for the voice companion, English tutor, and digital twin product defined in the design document.

## Included

- SwiftUI app shell with conversation, learning journal, and memory archive flows
- Animated particle portrait that reacts to listening, thinking, and speaking states
- Mock conversation pipeline with structured `reply`, `corrections`, `new_vocabulary`, and `memory_facts`
- Supabase schema and Edge Function starter for the backend contract
- Unit tests for the review scheduler

## Quick Start

```bash
xcodegen generate
open Aria.xcodeproj
```

Command-line build:

```bash
xcodebuild -scheme Aria -project Aria.xcodeproj -destination 'generic/platform=iOS Simulator' build
```

## Structure

- `Aria/` SwiftUI application code
- `AriaTests/` unit tests
- `supabase/` schema and Edge Function starter
- `docs/` implementation notes
