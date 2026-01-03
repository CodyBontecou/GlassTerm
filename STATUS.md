# GlassTerm - Project Status

## Overview
A native iOS 26 terminal app with liquid glass aesthetics, inspired by Termius.

## Current State: MVP Scaffold Complete

### Completed Features

| Feature | Status | File(s) |
|---------|--------|---------|
| Xcode project structure | Done | `GlassTerm.xcodeproj/`, `Package.swift` |
| Liquid glass design system | Done | `Design/DesignSystem.swift` |
| SSH connection manager | Done | `Core/SSHConnectionManager.swift` |
| Auto-reconnect with command queuing | Done | `Core/SSHConnectionManager.swift` |
| Terminal view (SwiftTerm) | Done | `Views/Terminal/TerminalView.swift` |
| Custom keyboard accessory bar | Done | `Views/Keyboard/KeyboardAccessoryBar.swift` |
| Snippet system with autocomplete | Done | `Features/Snippets/SnippetManager.swift` |
| SwiftData persistence | Done | `Features/Snippets/SnippetManager.swift` |
| Main UI shell | Done | `Views/RootView.swift` |
| VM service integration layer | Done | `Core/VMService.swift` |
| JetBrains Mono font | Done | `Resources/Fonts/` |

### Architecture

```
GlassTerm/
├── GlassTermApp.swift          # App entry, SwiftData container
├── Core/
│   ├── SSHConnectionManager.swift  # Actor-based SSH with NIO
│   └── VMService.swift             # External VM API integration
├── Design/
│   └── DesignSystem.swift          # Colors, fonts, glass effects
├── Views/
│   ├── RootView.swift              # Main shell, state coordination
│   ├── Terminal/
│   │   └── TerminalView.swift      # SwiftTerm UIViewRepresentable
│   └── Keyboard/
│       └── KeyboardAccessoryBar.swift
├── Features/
│   └── Snippets/
│       └── SnippetManager.swift    # SwiftData models + autocomplete
└── Resources/
    └── Fonts/                      # JetBrains Mono TTF files
```

### Dependencies (via SPM)

- `SwiftTerm` ^1.2.0 - Terminal emulator
- `swift-nio-ssh` ^0.8.0 - SSH client
- `swift-nio` ^2.65.0 - Async networking

---

## TODO: Next Steps

### High Priority
- [ ] Configure VM service with actual API endpoint
- [ ] Add Xcode font files to "Copy Bundle Resources" build phase
- [ ] Test SSH connection on real device
- [ ] Add connection settings UI (for dev/testing)

### Medium Priority
- [ ] iPad split-view / multitasking support
- [ ] External keyboard shortcuts (Cmd+C, Cmd+V, etc.)
- [ ] Session history persistence
- [ ] Multiple terminal tabs
- [ ] Haptic feedback preferences

### Low Priority / Polish
- [ ] App icon design
- [ ] Onboarding flow
- [ ] iCloud sync for snippets
- [ ] Customizable color themes
- [ ] Font size adjustment in settings
- [ ] Landscape keyboard layout optimization

### Known Issues
- SSH handler needs testing with real server
- Snippet autocomplete trigger detection may need refinement
- Keyboard accessory height may need adjustment for different devices

---

## Build Instructions

1. Open `GlassTerm.xcodeproj` in Xcode 16+
2. Wait for SPM to resolve dependencies
3. Add font files to target if not auto-detected
4. Configure your VM service credentials in `VMService.swift`
5. Build and run on device (SSH requires real networking)

## License

JetBrains Mono font: OFL-1.1 (see `Resources/Fonts/OFL.txt`)
