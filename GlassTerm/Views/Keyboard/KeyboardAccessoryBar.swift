import SwiftUI

// MARK: - Keyboard Accessory Bar

/// Custom keyboard accessory with special terminal keys
struct KeyboardAccessoryBar: View {
    @Binding var controlActive: Bool
    @Binding var altActive: Bool
    let onKeyTap: (SpecialKey) -> Void
    let onControlKeyTap: (String) -> Void

    @State private var showExtendedKeys = false

    private let primaryKeys: [SpecialKey] = [
        .escape, .tab, .control, .alt
    ]

    private let arrowKeys: [SpecialKey] = [
        .arrowUp, .arrowDown, .arrowLeft, .arrowRight
    ]

    private let extendedKeys: [SpecialKey] = [
        .home, .end, .pageUp, .pageDown, .delete
    ]

    var body: some View {
        VStack(spacing: 0) {
            // Main accessory bar
            HStack(spacing: GlassDesign.Spacing.xs) {
                // Primary function keys
                ForEach(primaryKeys, id: \.self) { key in
                    KeyboardButton(
                        key: key,
                        isModifier: key == .control || key == .alt,
                        isActive: isModifierActive(key),
                        onTap: { handleKeyTap(key) }
                    )
                }

                Divider()
                    .frame(height: 24)
                    .background(GlassDesign.Colors.glassBorder)

                // Arrow keys
                ForEach(arrowKeys, id: \.self) { key in
                    KeyboardButton(
                        key: key,
                        isModifier: false,
                        isActive: false,
                        onTap: { handleKeyTap(key) }
                    )
                }

                Divider()
                    .frame(height: 24)
                    .background(GlassDesign.Colors.glassBorder)

                // Common control sequences
                ControlSequenceButton(label: "C-c", onTap: { sendControlSequence("c") })
                ControlSequenceButton(label: "C-d", onTap: { sendControlSequence("d") })
                ControlSequenceButton(label: "C-z", onTap: { sendControlSequence("z") })

                Spacer()

                // Toggle extended keys
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        showExtendedKeys.toggle()
                    }
                } label: {
                    Image(systemName: showExtendedKeys ? "chevron.down" : "chevron.up")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(GlassDesign.Colors.textSecondary)
                        .frame(width: 32, height: 32)
                        .glassMaterial(intensity: .subtle, cornerRadius: 8)
                }
            }
            .padding(.horizontal, GlassDesign.Spacing.sm)
            .padding(.vertical, GlassDesign.Spacing.xs)

            // Extended keys row
            if showExtendedKeys {
                HStack(spacing: GlassDesign.Spacing.xs) {
                    ForEach(extendedKeys, id: \.self) { key in
                        KeyboardButton(
                            key: key,
                            isModifier: false,
                            isActive: false,
                            onTap: { handleKeyTap(key) }
                        )
                    }

                    Divider()
                        .frame(height: 24)
                        .background(GlassDesign.Colors.glassBorder)

                    // Common shortcuts
                    ControlSequenceButton(label: "C-a", onTap: { sendControlSequence("a") })
                    ControlSequenceButton(label: "C-e", onTap: { sendControlSequence("e") })
                    ControlSequenceButton(label: "C-k", onTap: { sendControlSequence("k") })
                    ControlSequenceButton(label: "C-l", onTap: { sendControlSequence("l") })
                    ControlSequenceButton(label: "C-r", onTap: { sendControlSequence("r") })
                    ControlSequenceButton(label: "C-w", onTap: { sendControlSequence("w") })

                    Spacer()
                }
                .padding(.horizontal, GlassDesign.Spacing.sm)
                .padding(.bottom, GlassDesign.Spacing.xs)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .background {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay {
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    .white.opacity(0.06),
                                    .white.opacity(0.02)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                }
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(GlassDesign.Colors.glassBorder)
                        .frame(height: 0.5)
                }
        }
    }

    private func isModifierActive(_ key: SpecialKey) -> Bool {
        switch key {
        case .control: return controlActive
        case .alt: return altActive
        default: return false
        }
    }

    private func handleKeyTap(_ key: SpecialKey) {
        // Haptic feedback
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()

        switch key {
        case .control:
            controlActive.toggle()
        case .alt:
            altActive.toggle()
        default:
            onKeyTap(key)
            // Reset modifiers after non-modifier key
            controlActive = false
            altActive = false
        }
    }

    private func sendControlSequence(_ char: String) {
        onControlKeyTap(char)
        controlActive = false
        altActive = false
    }
}

// MARK: - Keyboard Button

struct KeyboardButton: View {
    let key: SpecialKey
    let isModifier: Bool
    let isActive: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Text(key.symbol)
                .font(GlassDesign.Fonts.keyboardKey)
                .foregroundStyle(isActive ? GlassDesign.Colors.terminalGreen : GlassDesign.Colors.textPrimary)
                .frame(minWidth: keyWidth, minHeight: 32)
                .padding(.horizontal, 6)
                .background {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isActive ?
                            GlassDesign.Colors.terminalGreen.opacity(0.2) :
                            GlassDesign.Colors.glassTint
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(
                                    isActive ?
                                        GlassDesign.Colors.terminalGreen.opacity(0.5) :
                                        GlassDesign.Colors.glassBorder,
                                    lineWidth: 0.5
                                )
                        }
                }
                .shadow(color: isActive ? GlassDesign.Colors.terminalGreen.opacity(0.3) : .clear, radius: 8)
        }
        .buttonStyle(.plain)
    }

    private var keyWidth: CGFloat {
        switch key {
        case .escape, .control, .alt, .tab, .home, .end, .delete:
            return 36
        case .pageUp, .pageDown:
            return 40
        default:
            return 28
        }
    }
}

// MARK: - Control Sequence Button

struct ControlSequenceButton: View {
    let label: String
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Text(label)
                .font(GlassDesign.Fonts.keyboardKey)
                .foregroundStyle(GlassDesign.Colors.terminalCyan)
                .frame(minWidth: 32, minHeight: 32)
                .padding(.horizontal, 4)
                .background {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(GlassDesign.Colors.terminalCyan.opacity(0.1))
                        .overlay {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(
                                    GlassDesign.Colors.terminalCyan.opacity(0.3),
                                    lineWidth: 0.5
                                )
                        }
                }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - UIKit Integration for Input Accessory

/// Bridges SwiftUI keyboard accessory to UIKit input accessory view
struct KeyboardAccessoryViewRepresentable: UIViewRepresentable {
    @Binding var controlActive: Bool
    @Binding var altActive: Bool
    let onKeyTap: (SpecialKey) -> Void
    let onControlKeyTap: (String) -> Void

    func makeUIView(context: Context) -> KeyboardAccessoryUIView {
        let accessoryView = KeyboardAccessoryUIView(frame: CGRect(x: 0, y: 0, width: UIScreen.main.bounds.width, height: 88))
        accessoryView.configure(
            controlActive: $controlActive,
            altActive: $altActive,
            onKeyTap: onKeyTap,
            onControlKeyTap: onControlKeyTap
        )
        return accessoryView
    }

    func updateUIView(_ uiView: KeyboardAccessoryUIView, context: Context) {
        uiView.updateModifiers(control: controlActive, alt: altActive)
    }
}

/// UIKit wrapper for the keyboard accessory
class KeyboardAccessoryUIView: UIView {
    private var hostingController: UIHostingController<KeyboardAccessoryBar>?

    func configure(
        controlActive: Binding<Bool>,
        altActive: Binding<Bool>,
        onKeyTap: @escaping (SpecialKey) -> Void,
        onControlKeyTap: @escaping (String) -> Void
    ) {
        let accessoryBar = KeyboardAccessoryBar(
            controlActive: controlActive,
            altActive: altActive,
            onKeyTap: onKeyTap,
            onControlKeyTap: onControlKeyTap
        )

        let hosting = UIHostingController(rootView: accessoryBar)
        hosting.view.backgroundColor = .clear
        hosting.view.frame = bounds
        hosting.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(hosting.view)

        hostingController = hosting
    }

    func updateModifiers(control: Bool, alt: Bool) {
        // Updates propagate through bindings
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: 88)
    }
}
