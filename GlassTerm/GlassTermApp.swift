import SwiftUI
import SwiftData

/// GlassTerm - A liquid glass terminal for iOS 26
/// Embracing translucent depth with terminal authenticity
@main
struct GlassTermApp: App {
    @State private var appState = AppState()

    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            Snippet.self,
            SessionHistory.self
        ])
        let modelConfiguration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false
        )

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(appState)
                .modelContainer(sharedModelContainer)
                .preferredColorScheme(.dark)
        }
    }
}

// MARK: - App State

@Observable
final class AppState {
    var connectionStatus: ConnectionStatus = .disconnected
    var isKeyboardVisible: Bool = false
    var activeSnippetQuery: String = ""
    var showSnippetSuggestions: Bool = false

    enum ConnectionStatus: Equatable {
        case disconnected
        case connecting
        case connected
        case reconnecting(attempt: Int)
        case error(String)

        var displayText: String {
            switch self {
            case .disconnected: return "Disconnected"
            case .connecting: return "Connecting..."
            case .connected: return "Connected"
            case .reconnecting(let attempt): return "Reconnecting (\(attempt))..."
            case .error(let msg): return "Error: \(msg)"
            }
        }

        var color: Color {
            switch self {
            case .disconnected: return .secondary
            case .connecting, .reconnecting: return .orange
            case .connected: return .green
            case .error: return .red
            }
        }
    }
}
