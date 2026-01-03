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
        let terminalView = GlassTerminalView()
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

        func sizeChanged(source: TerminalView, newCols: Int, newRows: Int) {
            onSizeChange(newCols, newRows)
        }

        func send(source: TerminalView, data: ArraySlice<UInt8>) {
            onInput(Data(data))
        }

        func scrolled(source: TerminalView, position: Double) {}

        func setTerminalTitle(source: TerminalView, title: String) {}

        func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {}

        func requestOpenLink(source: TerminalView, link: String, params: [String: String]) {
            if let url = URL(string: link) {
                UIApplication.shared.open(url)
            }
        }

        func rangeChanged(source: TerminalView, startY: Int, endY: Int) {}

        func clipboardCopy(source: TerminalView, content: Data) {
            if let string = String(data: content, encoding: .utf8) {
                UIPasteboard.general.string = string
            }
        }

        func bell(source: TerminalView) {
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
        optionAsAlt = true

        // Cursor style
        terminal.setCursorStyle(.blinkBlock)

        // Background
        backgroundColor = UIColor(GlassDesign.Colors.terminalBg)
        nativeBackgroundColor = UIColor(GlassDesign.Colors.terminalBg)

        // Selection colors
        selectedTextBackgroundColor = UIColor(GlassDesign.Colors.terminalGreen.opacity(0.3))

        // Padding
        contentInset = UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
    }

    // MARK: - Context Menu

    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        switch action {
        case #selector(copy(_:)), #selector(paste(_:)), #selector(selectAll(_:)):
            return true
        default:
            return super.canPerformAction(action, withSender: sender)
        }
    }

    override func copy(_ sender: Any?) {
        let content = getSelectedText()
        if !content.isEmpty {
            UIPasteboard.general.string = content
        }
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
    static let phosphorTheme: [Color] = [
        // Standard colors (0-7)
        UIColor(GlassDesign.Colors.terminalBg),      // Black (background)
        UIColor(GlassDesign.Colors.terminalRed),      // Red
        UIColor(GlassDesign.Colors.terminalGreen),    // Green
        UIColor(GlassDesign.Colors.terminalAmber),    // Yellow
        UIColor(GlassDesign.Colors.terminalBlue),     // Blue
        UIColor(GlassDesign.Colors.terminalPurple),   // Magenta
        UIColor(GlassDesign.Colors.terminalCyan),     // Cyan
        UIColor(hex: "C5C8C6"),                       // White

        // Bright colors (8-15)
        UIColor(hex: "4D4D4D"),                       // Bright Black
        UIColor(hex: "FF8A8A"),                       // Bright Red
        UIColor(hex: "7EE7A4"),                       // Bright Green
        UIColor(hex: "FFE08A"),                       // Bright Yellow
        UIColor(hex: "A0D8FF"),                       // Bright Blue
        UIColor(hex: "DDA8EA"),                       // Bright Magenta
        UIColor(hex: "9EEEF2"),                       // Bright Cyan
        UIColor(hex: "FFFFFF"),                       // Bright White
    ].map { Color(uiColor: $0) }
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
}

// MARK: - Terminal Controller

/// Controller for programmatic terminal interactions
@Observable
@MainActor
final class TerminalController {
    private weak var terminalView: GlassTerminalView?

    var cols: Int { terminalView?.terminal.cols ?? 80 }
    var rows: Int { terminalView?.terminal.rows ?? 24 }

    init(terminalView: GlassTerminalView) {
        self.terminalView = terminalView
    }

    func feed(data: Data) {
        terminalView?.feed(byteArray: [UInt8](data))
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
        terminalView?.terminal.resetToInitialState()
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
