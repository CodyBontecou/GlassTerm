import SwiftUI

// MARK: - Glass Design System for iOS 26

/// Liquid Glass design tokens
enum GlassDesign {

    // MARK: - Typography

    /// Terminal monospace font - JetBrains Mono for crisp rendering
    enum Fonts {
        static let terminalRegular = Font.custom("JetBrainsMono-Regular", size: 14)
        static let terminalBold = Font.custom("JetBrainsMono-Bold", size: 14)
        static let terminalSmall = Font.custom("JetBrainsMono-Regular", size: 12)

        /// UI display font - SF Pro Rounded for soft glass aesthetic
        static let displayLarge = Font.system(size: 28, weight: .semibold, design: .rounded)
        static let displayMedium = Font.system(size: 20, weight: .medium, design: .rounded)
        static let displaySmall = Font.system(size: 16, weight: .medium, design: .rounded)

        static let caption = Font.system(size: 12, weight: .regular, design: .rounded)
        static let keyboardKey = Font.system(size: 15, weight: .medium, design: .monospaced)
    }

    // MARK: - Colors

    enum Colors {
        // Deep void backgrounds
        static let voidBlack = Color(hex: "0A0A0C")
        static let deepSpace = Color(hex: "12121A")
        static let terminalBg = Color(hex: "0D0D12")

        // Glass tints
        static let glassTint = Color.white.opacity(0.08)
        static let glassHighlight = Color.white.opacity(0.15)
        static let glassBorder = Color.white.opacity(0.12)

        // Terminal colors - Phosphor-inspired palette
        static let terminalGreen = Color(hex: "4AE88C")
        static let terminalCyan = Color(hex: "6BE5E7")
        static let terminalAmber = Color(hex: "F5C76A")
        static let terminalRed = Color(hex: "FF6B7A")
        static let terminalPurple = Color(hex: "C792EA")
        static let terminalBlue = Color(hex: "7DCFFF")

        // Accent
        static let accentGlow = Color(hex: "4AE88C")
        static let warningGlow = Color(hex: "F5C76A")
        static let errorGlow = Color(hex: "FF6B7A")

        // Text
        static let textPrimary = Color.white.opacity(0.95)
        static let textSecondary = Color.white.opacity(0.6)
        static let textTertiary = Color.white.opacity(0.35)
    }

    // MARK: - Spacing

    enum Spacing {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let sm: CGFloat = 12
        static let md: CGFloat = 16
        static let lg: CGFloat = 24
        static let xl: CGFloat = 32
        static let xxl: CGFloat = 48
    }

    // MARK: - Radii

    enum Radii {
        static let small: CGFloat = 8
        static let medium: CGFloat = 12
        static let large: CGFloat = 20
        static let pill: CGFloat = 100
    }

    // MARK: - Shadows

    enum Shadows {
        static let glowSmall = Shadow(color: Colors.accentGlow.opacity(0.3), radius: 8, x: 0, y: 0)
        static let glowMedium = Shadow(color: Colors.accentGlow.opacity(0.4), radius: 16, x: 0, y: 0)
        static let dropSoft = Shadow(color: .black.opacity(0.4), radius: 20, x: 0, y: 10)
        static let innerVoid = Shadow(color: .black.opacity(0.8), radius: 30, x: 0, y: 15)
    }
}

// MARK: - Shadow Type

struct Shadow {
    let color: Color
    let radius: CGFloat
    let x: CGFloat
    let y: CGFloat
}

// MARK: - Color Extension

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

// MARK: - Glass Effect Modifiers

struct GlassMaterial: ViewModifier {
    var intensity: GlassIntensity = .regular
    var cornerRadius: CGFloat = GlassDesign.Radii.medium

    enum GlassIntensity {
        case subtle, regular, prominent

        var blur: CGFloat {
            switch self {
            case .subtle: return 20
            case .regular: return 40
            case .prominent: return 60
            }
        }

        var opacity: CGFloat {
            switch self {
            case .subtle: return 0.05
            case .regular: return 0.08
            case .prominent: return 0.12
            }
        }
    }

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        .white.opacity(intensity.opacity * 1.5),
                                        .white.opacity(intensity.opacity * 0.5)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        .white.opacity(0.2),
                                        .white.opacity(0.05)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    }
            }
    }
}

struct TerminalWell: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: GlassDesign.Radii.large, style: .continuous)
                    .fill(GlassDesign.Colors.terminalBg)
                    .overlay {
                        // Inner shadow effect for recessed look
                        RoundedRectangle(cornerRadius: GlassDesign.Radii.large, style: .continuous)
                            .stroke(Color.black.opacity(0.6), lineWidth: 2)
                            .blur(radius: 4)
                            .offset(x: 0, y: 2)
                            .mask {
                                RoundedRectangle(cornerRadius: GlassDesign.Radii.large, style: .continuous)
                                    .fill(LinearGradient(
                                        colors: [.black, .clear],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ))
                            }
                    }
                    .overlay {
                        // Subtle outer glow
                        RoundedRectangle(cornerRadius: GlassDesign.Radii.large, style: .continuous)
                            .strokeBorder(
                                GlassDesign.Colors.glassBorder,
                                lineWidth: 0.5
                            )
                    }
            }
            .shadow(color: .black.opacity(0.5), radius: 30, x: 0, y: 15)
    }
}

struct GlowingBorder: ViewModifier {
    let color: Color
    let isActive: Bool

    func body(content: Content) -> some View {
        content
            .overlay {
                RoundedRectangle(cornerRadius: GlassDesign.Radii.medium, style: .continuous)
                    .strokeBorder(color.opacity(isActive ? 0.6 : 0), lineWidth: 1.5)
            }
            .shadow(color: color.opacity(isActive ? 0.4 : 0), radius: 12, x: 0, y: 0)
            .animation(.easeInOut(duration: 0.3), value: isActive)
    }
}

// MARK: - View Extensions

extension View {
    func glassMaterial(
        intensity: GlassMaterial.GlassIntensity = .regular,
        cornerRadius: CGFloat = GlassDesign.Radii.medium
    ) -> some View {
        modifier(GlassMaterial(intensity: intensity, cornerRadius: cornerRadius))
    }

    func terminalWell() -> some View {
        modifier(TerminalWell())
    }

    func glowingBorder(color: Color, isActive: Bool) -> some View {
        modifier(GlowingBorder(color: color, isActive: isActive))
    }
}

// MARK: - Animated Background

struct LiquidGlassBackground: View {
    @State private var phase: CGFloat = 0

    var body: some View {
        Canvas { context, size in
            // Deep void base
            context.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .color(GlassDesign.Colors.voidBlack)
            )

            // Subtle animated gradient orbs
            let orb1Center = CGPoint(
                x: size.width * 0.2 + sin(phase) * 50,
                y: size.height * 0.3 + cos(phase * 0.7) * 30
            )
            let orb2Center = CGPoint(
                x: size.width * 0.8 + cos(phase * 0.5) * 40,
                y: size.height * 0.7 + sin(phase * 0.8) * 50
            )

            // Draw gradient orbs
            context.drawLayer { ctx in
                ctx.addFilter(.blur(radius: 100))
                ctx.fill(
                    Circle().path(in: CGRect(
                        x: orb1Center.x - 150,
                        y: orb1Center.y - 150,
                        width: 300,
                        height: 300
                    )),
                    with: .color(GlassDesign.Colors.terminalGreen.opacity(0.08))
                )
                ctx.fill(
                    Circle().path(in: CGRect(
                        x: orb2Center.x - 200,
                        y: orb2Center.y - 200,
                        width: 400,
                        height: 400
                    )),
                    with: .color(GlassDesign.Colors.terminalCyan.opacity(0.05))
                )
            }

            // Noise texture overlay
            context.addFilter(.blur(radius: 0.5))
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.linear(duration: 20).repeatForever(autoreverses: false)) {
                phase = .pi * 2
            }
        }
    }
}
