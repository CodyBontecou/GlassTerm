import SwiftUI
import SwiftData

// MARK: - Root View

struct RootView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext

    @State private var connectionService = ConnectionService()
    @State private var snippetManager = SnippetManager()
    @State private var terminalController: TerminalController?
    @State private var inputBuffer: String = ""

    @State private var controlActive = false
    @State private var altActive = false

    @State private var showSettings = false
    @State private var showSnippets = false

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Animated background
                LiquidGlassBackground()

                VStack(spacing: 0) {
                    // Status bar
                    StatusBar(
                        connectionStatus: connectionService.state,
                        onSettingsTap: { showSettings = true },
                        onSnippetsTap: { showSnippets = true }
                    )

                    // Main terminal area
                    TerminalContainer(
                        terminalController: $terminalController,
                        snippetManager: snippetManager,
                        inputBuffer: $inputBuffer,
                        onInput: handleTerminalInput,
                        onSizeChange: handleSizeChange
                    )
                    .terminalWell()
                    .padding(.horizontal, GlassDesign.Spacing.md)
                    .padding(.top, GlassDesign.Spacing.sm)

                    // Keyboard accessory
                    KeyboardAccessoryBar(
                        controlActive: $controlActive,
                        altActive: $altActive,
                        onKeyTap: handleSpecialKey,
                        onControlKeyTap: handleControlSequence
                    )
                }

                // Snippet suggestions overlay
                if snippetManager.showSuggestions {
                    VStack {
                        Spacer()
                        HStack {
                            SnippetSuggestionOverlay(
                                snippets: snippetManager.suggestions,
                                query: snippetManager.currentQuery,
                                onSelect: handleSnippetSelection,
                                onDismiss: { snippetManager.clearSuggestions() }
                            )
                            .padding(.leading, GlassDesign.Spacing.lg)
                            .padding(.bottom, 120) // Above keyboard
                            Spacer()
                        }
                    }
                    .transition(.asymmetric(
                        insertion: .scale(scale: 0.9).combined(with: .opacity),
                        removal: .opacity
                    ))
                    .animation(.spring(response: 0.3, dampingFraction: 0.8), value: snippetManager.showSuggestions)
                }
            }
        }
        .ignoresSafeArea(.keyboard)
        .onAppear {
            snippetManager.configure(modelContext: modelContext)
            setupConnection()
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheet()
        }
        .sheet(isPresented: $showSnippets) {
            SnippetManagementSheet()
        }
        .onChange(of: connectionService.receivedData) { _, newData in
            if !newData.isEmpty {
                terminalController?.feed(data: newData)
                connectionService.receivedData = Data()
            }
        }
    }

    // MARK: - Connection Setup

    private func setupConnection() {
        // In a real app, this would fetch credentials from your VM service
        // For now, we'll use placeholder values
        Task {
            await connectionService.configure(
                host: "your-vm-host.example.com",
                port: 22,
                username: "user",
                password: "password"
            )

            do {
                try await connectionService.connect()
            } catch {
                print("Connection failed: \(error)")
            }
        }
    }

    // MARK: - Input Handling

    private func handleTerminalInput(_ data: Data) {
        // Track input for snippet detection
        if let string = String(data: data, encoding: .utf8) {
            inputBuffer += string
            snippetManager.updateQuery(inputBuffer)

            // Clear buffer on enter/newline
            if string.contains("\r") || string.contains("\n") {
                inputBuffer = ""
                snippetManager.clearSuggestions()
            }
        }

        // Send to SSH
        Task {
            try? await connectionService.send(data)
        }
    }

    private func handleSizeChange(_ cols: Int, _ rows: Int) {
        Task {
            try? await connectionService.resizeWindow(cols: cols, rows: rows)
        }
    }

    private func handleSpecialKey(_ key: SpecialKey) {
        terminalController?.sendSpecialKey(key)
    }

    private func handleControlSequence(_ char: String) {
        // Control sequences are ASCII 0x01-0x1A (Ctrl-A through Ctrl-Z)
        guard let asciiValue = char.lowercased().first?.asciiValue else { return }
        let controlCode = asciiValue - 96 // 'a' = 97, Ctrl-A = 1
        let data = Data([UInt8(controlCode)])

        Task {
            try? await connectionService.send(data)
        }
    }

    private func handleSnippetSelection(_ snippet: Snippet) {
        let expansion = snippetManager.expandSnippet(snippet)

        // Remove the trigger text from input and replace with expansion
        let triggerLength = snippetManager.currentQuery.count
        for _ in 0..<triggerLength {
            // Send backspaces to remove trigger
            let backspace = Data([0x7F])
            Task { try? await connectionService.send(backspace) }
        }

        // Type the expansion
        if let data = expansion.data(using: .utf8) {
            Task { try? await connectionService.send(data) }
        }

        inputBuffer = ""
    }
}

// MARK: - Terminal Container

struct TerminalContainer: View {
    @Binding var terminalController: TerminalController?
    let snippetManager: SnippetManager
    @Binding var inputBuffer: String
    let onInput: (Data) -> Void
    let onSizeChange: (Int, Int) -> Void

    var body: some View {
        TerminalView(
            terminalController: $terminalController,
            onInput: onInput,
            onSizeChange: onSizeChange
        )
        .clipShape(RoundedRectangle(cornerRadius: GlassDesign.Radii.large, style: .continuous))
    }
}

// MARK: - Status Bar

struct StatusBar: View {
    let connectionStatus: SSHConnectionManager.ConnectionState
    let onSettingsTap: () -> Void
    let onSnippetsTap: () -> Void

    var body: some View {
        HStack(spacing: GlassDesign.Spacing.md) {
            // Connection status indicator
            ConnectionStatusIndicator(status: connectionStatus)

            Spacer()

            // Snippets button
            Button(action: onSnippetsTap) {
                Image(systemName: "command")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(GlassDesign.Colors.textSecondary)
                    .frame(width: 36, height: 36)
                    .glassMaterial(intensity: .subtle, cornerRadius: 10)
            }

            // Settings button
            Button(action: onSettingsTap) {
                Image(systemName: "gearshape")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(GlassDesign.Colors.textSecondary)
                    .frame(width: 36, height: 36)
                    .glassMaterial(intensity: .subtle, cornerRadius: 10)
            }
        }
        .padding(.horizontal, GlassDesign.Spacing.md)
        .padding(.vertical, GlassDesign.Spacing.sm)
    }
}

// MARK: - Connection Status Indicator

struct ConnectionStatusIndicator: View {
    let status: SSHConnectionManager.ConnectionState

    @State private var isPulsing = false

    var statusColor: Color {
        switch status {
        case .connected: return GlassDesign.Colors.terminalGreen
        case .connecting, .reconnecting: return GlassDesign.Colors.warningGlow
        case .disconnected: return GlassDesign.Colors.textTertiary
        case .failed: return GlassDesign.Colors.errorGlow
        }
    }

    var statusText: String {
        switch status {
        case .connected: return "Connected"
        case .connecting: return "Connecting..."
        case .reconnecting(let attempt): return "Reconnecting (\(attempt))"
        case .disconnected: return "Disconnected"
        case .failed(let error): return "Error: \(error.localizedDescription)"
        }
    }

    var shouldPulse: Bool {
        switch status {
        case .connecting, .reconnecting: return true
        default: return false
        }
    }

    var body: some View {
        HStack(spacing: GlassDesign.Spacing.xs) {
            // Pulsing dot
            Circle()
                .fill(statusColor)
                .frame(width: 8, height: 8)
                .shadow(color: statusColor.opacity(0.6), radius: isPulsing ? 8 : 4)
                .scaleEffect(isPulsing ? 1.2 : 1.0)
                .animation(
                    shouldPulse ?
                        .easeInOut(duration: 0.8).repeatForever(autoreverses: true) :
                        .default,
                    value: isPulsing
                )

            Text(statusText)
                .font(GlassDesign.Fonts.caption)
                .foregroundStyle(GlassDesign.Colors.textSecondary)
        }
        .padding(.horizontal, GlassDesign.Spacing.sm)
        .padding(.vertical, GlassDesign.Spacing.xs)
        .glassMaterial(intensity: .subtle, cornerRadius: GlassDesign.Radii.pill)
        .onAppear {
            isPulsing = shouldPulse
        }
        .onChange(of: shouldPulse) { _, newValue in
            isPulsing = newValue
        }
    }
}

// MARK: - Settings Sheet

struct SettingsSheet: View {
    @Environment(\.dismiss) private var dismiss

    @AppStorage("terminalFontSize") private var fontSize: Double = 14
    @AppStorage("hapticFeedback") private var hapticFeedback = true

    var body: some View {
        NavigationStack {
            Form {
                Section("Terminal") {
                    HStack {
                        Text("Font Size")
                        Slider(value: $fontSize, in: 10...24, step: 1)
                        Text("\(Int(fontSize))")
                            .monospacedDigit()
                    }
                }

                Section("Interaction") {
                    Toggle("Haptic Feedback", isOn: $hapticFeedback)
                }

                Section("About") {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text("1.0.0")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
