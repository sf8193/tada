# FocusDo

ADHD-friendly task management app. iOS (SwiftUI + SwiftData) with a Hono/Bun backend.

## iOS Development

- All UI must follow `ios/DESIGN.md` — colors, typography, spacing, components, interaction patterns
- Dark mode only. Black backgrounds, white text, opacity-layered surfaces
- No `.buttonStyle(.plain)` on buttons — breaks hit testing
- Use `DragGesture(minimumDistance: 20)` to avoid stealing taps
- AI calls go through `AIService.swift` (actor, singleton) — returns JSON arrays via Claude or Gemini
- Data layer is SwiftData via `TaskStore.shared` — no direct ModelContext access from views
- New Swift files must be added to `project.pbxproj` (PBXBuildFile, PBXFileReference, PBXGroup, PBXSourcesBuildPhase)

## Backend

- Hono + Bun + SQLite in `backend/`
- See `backend/README.md` for API routes and setup
