# FocusDo Design System

All iOS views must follow this guide. When building new features or modifying existing ones, reference these patterns to keep the app visually consistent.

---

## Principles

- **Dark-first.** Black background, white text. No light mode.
- **Calm UI.** Low-contrast surfaces, generous spacing, no visual clutter.
- **ADHD-friendly.** One thing at a time. Large tap targets. Clear actions. No walls of text.
- **No chrome.** Minimal borders, no drop shadows, no gradients. Flat with subtle opacity layers.

---

## Colors

### Backgrounds
| Token | Value | Use |
|-------|-------|-----|
| `bg` | `Color.black` | Screen background (always with `.ignoresSafeArea()`) |
| `surface` | `Color.white.opacity(0.05)` | Cards, list rows, subtle containers |
| `surfaceRaised` | `Color.white.opacity(0.1)` | Interactive surfaces, secondary buttons, input fields |
| `surfaceInput` | `Color.white.opacity(0.08)` | Text editors, editable areas |

### Text
| Token | Value | Use |
|-------|-------|-----|
| `primary` | `Color.white` | Titles, primary content |
| `secondary` | `Color.gray` | Subtitles, metadata, descriptions |
| `tertiary` | `Color.gray.opacity(0.5)` | Hints, swipe instructions, counters |
| `muted` | `Color.white.opacity(0.4)` | Footnotes, "edited" hints |

### Priority
| Level | Color | Label |
|-------|-------|-------|
| 1 - Urgent | `Color.red` | `"URGENT"` |
| 2 - High | `Color.orange` | `"HIGH"` |
| 3 - Medium | `Color.white.opacity(0.6)` | `"MEDIUM"` |
| 4 - Low | `Color.gray` | `"LOW"` |

### Semantic
| Token | Value | Use |
|-------|-------|-----|
| `success` | `Color.green` | Sent, connected, completed |
| `destructive` | `Color.red` | Delete, overdue |
| `destructiveSoft` | `Color.red.opacity(0.8)` | Trash icon buttons |

---

## Typography

System font only. No custom fonts.

| Role | Font | Weight | Use |
|------|------|--------|-----|
| **Screen title** | `.system(size: 34)` | `.bold` | "Email", "Tasks" — one per screen, top-left |
| **Card title** | `.system(size: 28)` | `.medium` | Current task title in Focus view |
| **Section title** | `.system(size: 22)` | `.semibold` | Email subject in triage, modal titles |
| **Button label (large)** | `.system(size: 18)` | `.semibold` | AsyncButton, primary CTA |
| **Button label** | `.system(size: 15-16)` | `.semibold` / `.medium` | Action bar buttons |
| **Body** | `.subheadline` | default | Descriptions, snippets, notes |
| **Label** | `.caption` | `.semibold` / `.bold` | Sender names, priority badges |
| **Metadata** | `.caption` | default | Dates, time estimates |
| **Hint** | `.caption2` | default | "swipe to skip", counters |

Priority labels use `.tracking(2)` for an all-caps badge feel.

---

## Spacing

Use these values only. Do not invent spacing.

| Value | Use |
|-------|-----|
| `4` | Tight gaps (metadata rows) |
| `8` | Standard small gap, chip spacing, card internal |
| `10` | Action button bar spacing |
| `12` | Between title and description, suggestion chips |
| `16` | Standard section gap, card padding |
| `20` | Screen horizontal padding, section headers |
| `24` | Bottom padding before tab bar |
| `32` | Content inset on centered views (Focus, triage) |

### Screen layout padding
```
Header:    .padding(.horizontal, 20) .padding(.top, 16) .padding(.bottom, 20)
Content:   .padding(.horizontal, 20)
Bottom:    .padding(.bottom, 24)
```

---

## Corner Radius

| Value | Use |
|-------|-----|
| `10` | Small elements: chips, small buttons, inner containers |
| `12` | Input fields, suggestion chips |
| `14` | Cards, medium buttons |
| `16` | Primary buttons, action bar buttons |

---

## Components

### Screen Layout
Every screen follows this structure:
```swift
ZStack {
    Color.black.ignoresSafeArea()
    VStack(alignment: .leading, spacing: 0) {
        header          // HStack with title + actions
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 20)
        content         // Switches on phase/state
    }
}
```

### Header
```swift
HStack {
    Text("Title")
        .font(.system(size: 34, weight: .bold))
        .foregroundColor(.white)
    Spacer()
    // Optional action buttons (caption font, gray color)
}
```

### Primary Button (full-width CTA)
Use `AsyncButton` from SharedComponents. White background, black text, 56pt height, corner radius 16.

### Secondary Button
```
- Background: Color.white.opacity(0.1)
- Text: Color.white, weight .medium
- Height: 56 (action bar) or 50 (modals)
- Corner radius: 16 (action bar) or 14 (modals)
- Full width
```

### Destructive Icon Button
```
- Background: Color.white.opacity(0.08)
- Icon: Color.red.opacity(0.8)
- Fixed width: 50, height: 56
- Corner radius: 16
```

### Action Button Bar
Horizontal row of buttons at bottom of card views:
```swift
HStack(spacing: 10) {
    // [Trash icon] [Secondary...] [Primary]
}
.padding(.horizontal, 20)
.padding(.bottom, 12)
```

### Card
```swift
VStack(alignment: .leading, spacing: 8) {
    // Header row
    // Title
    // Content
    // Action buttons
}
.padding(16)
.background(Color.white.opacity(0.05))
.cornerRadius(14)
```

### Input Field
Use `StyledField` from SharedComponents for single-line text. For multiline:
```swift
TextEditor(text: $binding)
    .font(.subheadline)
    .foregroundColor(.white)
    .scrollContentBackground(.hidden)
    .padding(8)
    .frame(minHeight: 100)
    .background(Color.white.opacity(0.08))
    .cornerRadius(10)
```

### Empty State
Centered vertically with Spacers:
```swift
Spacer()
VStack(spacing: 16) {
    Text("Title")
        .font(.system(size: 28, weight: .medium))
        .foregroundColor(.white)
    Text("Description")
        .font(.subheadline)
        .foregroundColor(.gray)
        .multilineTextAlignment(.center)
}
.frame(maxWidth: .infinity)
Spacer()
```

### Loading State
Same as empty state but with a spinner:
```swift
Spacer()
VStack(spacing: 16) {
    ProgressView()
        .tint(.white)
        .scaleEffect(1.5)
    Text("Loading message...")
        .font(.subheadline)
        .foregroundColor(.gray)
}
.frame(maxWidth: .infinity)
Spacer()
```

### Status Dot
```swift
Circle()
    .fill(color)       // green = connected, gray.opacity(0.3) = disconnected
    .frame(width: 8, height: 8)
```

### Suggestion Chip
```swift
HStack(spacing: 8) {
    Circle().fill(priorityColor).frame(width: 8, height: 8)
    Text(suggestion)
        .font(.subheadline)
        .foregroundColor(.white)
}
.padding(.horizontal, 16)
.padding(.vertical, 12)
.background(Color.white.opacity(0.08))
.cornerRadius(12)
```

---

## Gestures & Interaction

### Drag-to-dismiss/skip
- `DragGesture(minimumDistance: 20)` — prevents stealing taps from nearby buttons
- Threshold: 100pt horizontal translation triggers action
- Always spring-animate back: `withAnimation(.spring()) { dragOffset = 0 }`
- Add `.contentShape(Rectangle())` before `.gesture()` on the draggable view

### Buttons
- Do **not** use `.buttonStyle(.plain)` — it breaks hit testing in complex layouts
- Use default button style. Style the label, not the button.
- Always use `.contentShape(Rectangle())` or explicit frames for tap targets
- Minimum tap target: 44pt height

### Swipe Actions (Lists)
- Trailing: destructive (red, delete)
- Leading: positive (green, complete)

---

## Animations

- Phase transitions: `withAnimation { phase = .next }`
- Gesture completion: `withAnimation(.spring()) { ... }`
- Keep animations minimal. No bounces, no delays, no custom curves.

---

## Sheets & Modals

```swift
NavigationStack {
    ZStack {
        Color.black.ignoresSafeArea()
        content
    }
    .navigationTitle("Title")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
        ToolbarItem(placement: .confirmationAction) { Button("Save") { ... } }
    }
}
.presentationDetents([.medium])  // or [.large] for full forms
```

---

## List Rows

```swift
.listRowBackground(Color.white.opacity(0.05))
.listRowSeparator(.hidden)
.listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
```

Always use `.scrollContentBackground(.hidden)` on the List itself with a black ZStack behind it.
