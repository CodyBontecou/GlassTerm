import SwiftUI
import SwiftTerm
import UIKit

// MARK: - Terminal View

/// SwiftUI wrapper for SwiftTerm with glass aesthetics
struct TerminalView: UIViewRepresentable {
    @Binding var terminalController: TerminalController?
    let onInput: (Data) -> Void
    let onSizeChange: (Int, Int) -> Void

    func makeUIView(context: Context) -> GlassTerminalView {
        let terminalView = GlassTerminalView(frame: .zero)
        terminalView.configureAppearance()

        // Set up delegate
        terminalView.terminalDelegate = context.coordinator

        // Store controller reference
        DispatchQueue.main.async {
            terminalController = TerminalController(terminalView: terminalView)
        }

        return terminalView
    }

    func updateUIView(_ uiView: GlassTerminalView, context: Context) {
        // Updates handled via controller
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onInput: onInput, onSizeChange: onSizeChange)
    }

    // MARK: - Coordinator

    class Coordinator: NSObject, TerminalViewDelegate {
        let onInput: (Data) -> Void
        let onSizeChange: (Int, Int) -> Void

        init(onInput: @escaping (Data) -> Void, onSizeChange: @escaping (Int, Int) -> Void) {
            self.onInput = onInput
            self.onSizeChange = onSizeChange
        }

        func sizeChanged(source: SwiftTerm.TerminalView, newCols: Int, newRows: Int) {
            onSizeChange(newCols, newRows)
        }

        func send(source: SwiftTerm.TerminalView, data: ArraySlice<UInt8>) {
            onInput(Data(data))
        }

        func scrolled(source: SwiftTerm.TerminalView, position: Double) {}

        func setTerminalTitle(source: SwiftTerm.TerminalView, title: String) {}

        func hostCurrentDirectoryUpdate(source: SwiftTerm.TerminalView, directory: String?) {}

        func requestOpenLink(source: SwiftTerm.TerminalView, link: String, params: [String: String]) {
            if let url = URL(string: link) {
                UIApplication.shared.open(url)
            }
        }

        func rangeChanged(source: SwiftTerm.TerminalView, startY: Int, endY: Int) {}

        func clipboardCopy(source: SwiftTerm.TerminalView, content: Data) {
            if let string = String(data: content, encoding: .utf8) {
                UIPasteboard.general.string = string
            }
        }

        func bell(source: SwiftTerm.TerminalView) {
            // Haptic feedback for bell
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.warning)
        }
    }
}

// MARK: - Glass Terminal View

/// Custom TerminalView with glass-inspired styling
class GlassTerminalView: SwiftTerm.TerminalView {

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupView()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupView()
    }

    private func setupView() {
        backgroundColor = .clear
        layer.masksToBounds = true
    }

    func configureAppearance() {
        // Font configuration - JetBrains Mono for crisp terminal rendering
        let fontSize: CGFloat = UIDevice.current.userInterfaceIdiom == .pad ? 15 : 13

        if let jetBrainsMono = UIFont(name: "JetBrainsMono-Regular", size: fontSize) {
            font = jetBrainsMono
        } else {
            // Fallback to SF Mono
            font = UIFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
        }

        // Color scheme - Phosphor-inspired palette
        installColors(GlassTerminalColors.phosphorTheme)

        // Terminal options
        // TODO: optionAsAlt property not available in current SwiftTerm version

        // Cursor style
        // TODO: terminal property is internal in current SwiftTerm version

        // Background
        backgroundColor = UIColor(GlassDesign.Colors.terminalBg)
        nativeBackgroundColor = UIColor(GlassDesign.Colors.terminalBg)

        // Selection colors
        selectedTextBackgroundColor = UIColor(GlassDesign.Colors.terminalGreen.opacity(0.3))

        // Padding
        contentInset = UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
    }

    // MARK: - Context Menu

    // Note: canPerformAction is not open in SwiftTerm.TerminalView
    // Custom context menu functionality would need to be implemented differently

    override func copy(_ sender: Any?) {
        // TODO: getSelectedText() not available in current SwiftTerm version
        // Need to implement selection text retrieval differently
    }

    override func paste(_ sender: Any?) {
        if let content = UIPasteboard.general.string {
            insertText(content)
        }
    }
}

// MARK: - Terminal Colors

enum GlassTerminalColors {
    /// Phosphor-inspired color theme with deep blacks and vibrant accents
    nonisolated(unsafe) static let phosphorTheme: [SwiftTerm.Color] = [
        // Standard colors (0-7)
        UIColor(GlassDesign.Colors.terminalBg).toTerminalColor(),      // Black (background)
        UIColor(GlassDesign.Colors.terminalRed).toTerminalColor(),      // Red
        UIColor(GlassDesign.Colors.terminalGreen).toTerminalColor(),    // Green
        UIColor(GlassDesign.Colors.terminalAmber).toTerminalColor(),    // Yellow
        UIColor(GlassDesign.Colors.terminalBlue).toTerminalColor(),     // Blue
        UIColor(GlassDesign.Colors.terminalPurple).toTerminalColor(),   // Magenta
        UIColor(GlassDesign.Colors.terminalCyan).toTerminalColor(),     // Cyan
        UIColor(hex: "C5C8C6").toTerminalColor(),                       // White

        // Bright colors (8-15)
        UIColor(hex: "4D4D4D").toTerminalColor(),                       // Bright Black
        UIColor(hex: "FF8A8A").toTerminalColor(),                       // Bright Red
        UIColor(hex: "7EE7A4").toTerminalColor(),                       // Bright Green
        UIColor(hex: "FFE08A").toTerminalColor(),                       // Bright Yellow
        UIColor(hex: "A0D8FF").toTerminalColor(),                       // Bright Blue
        UIColor(hex: "DDA8EA").toTerminalColor(),                       // Bright Magenta
        UIColor(hex: "9EEEF2").toTerminalColor(),                       // Bright Cyan
        UIColor(hex: "FFFFFF").toTerminalColor(),                       // Bright White
    ]
}

// MARK: - UIColor Extension

extension UIColor {
    convenience init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            red: CGFloat(r) / 255,
            green: CGFloat(g) / 255,
            blue: CGFloat(b) / 255,
            alpha: CGFloat(a) / 255
        )
    }

    func toTerminalColor() -> SwiftTerm.Color {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0

        getRed(&red, green: &green, blue: &blue, alpha: &alpha)

        return SwiftTerm.Color(
            red: UInt16(red * 65535),
            green: UInt16(green * 65535),
            blue: UInt16(blue * 65535)
        )
    }
}

// MARK: - Terminal Controller

/// Controller for programmatic terminal interactions
@Observable
@MainActor
final class TerminalController {
    private weak var terminalView: GlassTerminalView?

    // TODO: terminal property is internal in current SwiftTerm version
    var cols: Int { 80 }
    var rows: Int { 24 }

    init(terminalView: GlassTerminalView) {
        self.terminalView = terminalView
    }

    func feed(data: Data) {
        let bytes = [UInt8](data)
        terminalView?.feed(byteArray: bytes[...])
    }

    func feed(text: String) {
        if let data = text.data(using: .utf8) {
            feed(data: data)
        }
    }

    func insertText(_ text: String) {
        terminalView?.insertText(text)
    }

    func sendSpecialKey(_ key: SpecialKey) {
        terminalView?.insertText(key.escapeSequence)
    }

    func clear() {
        // TODO: terminal property is internal in current SwiftTerm version
        // Need alternative way to clear terminal
    }

    func becomeFirstResponder() {
        terminalView?.becomeFirstResponder()
    }

    func resignFirstResponder() {
        terminalView?.resignFirstResponder()
    }

    func copy() {
        terminalView?.copy(nil)
    }

    func paste() {
        terminalView?.paste(nil)
    }
}

// MARK: - Special Keys

enum SpecialKey: CaseIterable {
    case escape
    case tab
    case control
    case alt
    case arrowUp
    case arrowDown
    case arrowLeft
    case arrowRight
    case home
    case end
    case pageUp
    case pageDown
    case delete

    var escapeSequence: String {
        switch self {
        case .escape: return "\u{1B}"
        case .tab: return "\t"
        case .control: return "" // Modifier, handled separately
        case .alt: return "" // Modifier, handled separately
        case .arrowUp: return "\u{1B}[A"
        case .arrowDown: return "\u{1B}[B"
        case .arrowRight: return "\u{1B}[C"
        case .arrowLeft: return "\u{1B}[D"
        case .home: return "\u{1B}[H"
        case .end: return "\u{1B}[F"
        case .pageUp: return "\u{1B}[5~"
        case .pageDown: return "\u{1B}[6~"
        case .delete: return "\u{1B}[3~"
        }
    }

    var symbol: String {
        switch self {
        case .escape: return "esc"
        case .tab: return "tab"
        case .control: return "ctrl"
        case .alt: return "alt"
        case .arrowUp: return "\u{2191}"
        case .arrowDown: return "\u{2193}"
        case .arrowLeft: return "\u{2190}"
        case .arrowRight: return "\u{2192}"
        case .home: return "home"
        case .end: return "end"
        case .pageUp: return "pgup"
        case .pageDown: return "pgdn"
        case .delete: return "del"
        }
    }
}
