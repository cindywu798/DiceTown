import SwiftUI

// MARK: - Hex Color Helper

public extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (255, 248, 232)
        }
        self.init(.sRGB, red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255, opacity: 1)
    }
}

// MARK: - Cute Storybook Cartoon Palette

public enum CartoonPalette {
    public static let ink = Color(hex: "#472C1B")
    public static let inkSoft = Color(hex: "#7A5842")
    public static let creamBg = Color(hex: "#FFF9EC")
    public static let mintBg = Color(hex: "#E6F8F3")
    public static let boardTray = Color(hex: "#F6D198")
    public static let boardTrayDark = Color(hex: "#DFAC66")
    public static let tilePaper = Color(hex: "#FFFDF7")
    public static let parkGrass = Color(hex: "#E4F8E6")
    public static let parkGrassInner = Color(hex: "#F4FCEF")
    public static let coral = Color(hex: "#FF6B5C")
    public static let mint = Color(hex: "#2BB88E")
    public static let sunny = Color(hex: "#FFD147")
    public static let sky = Color(hex: "#58B9F5")
    public static let berry = Color(hex: "#F472B6")
    public static let grape = Color(hex: "#8B5CF6")
}

// MARK: - Cartoon Card Modifier & Tactile Pill Button Style

public struct CartoonCardModifier: ViewModifier {
    let fill: Color
    let cornerRadius: CGFloat
    let strokeWidth: CGFloat
    let shadowOffset: CGFloat

    public func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(fill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(CartoonPalette.ink, lineWidth: strokeWidth)
            )
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(CartoonPalette.ink.opacity(0.18))
                    .offset(x: 0, y: shadowOffset)
            )
    }
}

public extension View {
    func cartoonCard(
        fill: Color = .white,
        cornerRadius: CGFloat = 18,
        strokeWidth: CGFloat = 2.2,
        shadowOffset: CGFloat = 4
    ) -> some View {
        modifier(CartoonCardModifier(fill: fill, cornerRadius: cornerRadius, strokeWidth: strokeWidth, shadowOffset: shadowOffset))
    }
}

public struct CartoonButtonStyle: ButtonStyle {
    let fill: Color
    let textColor: Color
    let cornerRadius: CGFloat

    public init(fill: Color, textColor: Color = .white, cornerRadius: CGFloat = 14) {
        self.fill = fill
        self.textColor = textColor
        self.cornerRadius = cornerRadius
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.subheadline, design: .rounded).weight(.heavy))
            .foregroundStyle(textColor)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(CartoonPalette.ink)
                        .offset(y: configuration.isPressed ? 1 : 3.5)
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(fill)
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(CartoonPalette.ink, lineWidth: 2.2)
                }
            )
            .offset(y: configuration.isPressed ? 2.5 : 0)
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

// MARK: - Illustrated Character Avatar Medallion

public struct CartoonAvatarView: View {
    let persona: AIPersona
    let size: CGFloat
    var ringColor: Color? = nil
    var showShadow: Bool = true

    public init(persona: AIPersona, size: CGFloat, ringColor: Color? = nil, showShadow: Bool = true) {
        self.persona = persona
        self.size = size
        self.ringColor = ringColor
        self.showShadow = showShadow
    }

    public var body: some View {
        ZStack {
            Circle()
                .fill(ringColor ?? Color(hex: persona.accentHex))
                .frame(width: size, height: size)

            Image(persona.avatarAsset)
                .resizable()
                .scaledToFill()
                .frame(width: size - 4, height: size - 4)
                .clipShape(Circle())
        }
        .overlay(
            Circle()
                .stroke(CartoonPalette.ink, lineWidth: max(1.6, size * 0.055))
        )
        .shadow(color: showShadow ? CartoonPalette.ink.opacity(0.24) : .clear, radius: 2, y: 2)
    }
}

// MARK: - Chunky Cartoon 3D Pip Die

public struct CartoonDieView: View {
    let value: Int
    let pipColor: Color
    let size: CGFloat
    let isRolling: Bool

    public init(value: Int, pipColor: Color = CartoonPalette.coral, size: CGFloat = 52, isRolling: Bool = false) {
        self.value = max(1, min(6, value))
        self.pipColor = pipColor
        self.size = size
        self.isRolling = isRolling
    }

    public var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                .fill(CartoonPalette.ink)
                .offset(x: 1, y: 4)

            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [.white, Color(hex: "#FFF5E0")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                        .stroke(CartoonPalette.ink, lineWidth: 2.5)
                )

            pipGrid
                .padding(size * 0.16)
        }
        .frame(width: size, height: size)
        .rotationEffect(.degrees(isRolling ? Double((value * 47) % 30 - 15) : 0))
        .scaleEffect(isRolling ? 1.08 : 1.0)
        .animation(.spring(response: 0.24, dampingFraction: 0.55), value: value)
    }

    @ViewBuilder
    private var pipGrid: some View {
        let spots = pipPositions(for: value)
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let r = size * 0.16
            ForEach(0..<spots.count, id: \.self) { i in
                Circle()
                    .fill(pipColor)
                    .overlay(Circle().stroke(CartoonPalette.ink, lineWidth: 1.2))
                    .frame(width: r, height: r)
                    .position(x: w * spots[i].x, y: h * spots[i].y)
            }
        }
    }

    private func pipPositions(for val: Int) -> [CGPoint] {
        switch val {
        case 1: return [CGPoint(x: 0.5, y: 0.5)]
        case 2: return [CGPoint(x: 0.24, y: 0.24), CGPoint(x: 0.76, y: 0.76)]
        case 3: return [CGPoint(x: 0.22, y: 0.22), CGPoint(x: 0.5, y: 0.5), CGPoint(x: 0.78, y: 0.78)]
        case 4: return [CGPoint(x: 0.24, y: 0.24), CGPoint(x: 0.76, y: 0.24), CGPoint(x: 0.24, y: 0.76), CGPoint(x: 0.76, y: 0.76)]
        case 5: return [CGPoint(x: 0.22, y: 0.22), CGPoint(x: 0.78, y: 0.22), CGPoint(x: 0.5, y: 0.5), CGPoint(x: 0.22, y: 0.78), CGPoint(x: 0.78, y: 0.78)]
        default: return [CGPoint(x: 0.25, y: 0.20), CGPoint(x: 0.75, y: 0.20), CGPoint(x: 0.25, y: 0.50), CGPoint(x: 0.75, y: 0.50), CGPoint(x: 0.25, y: 0.80), CGPoint(x: 0.75, y: 0.80)]
        }
    }
}

// MARK: - Miniature Houses & Hotel Indicator Strip

public struct BuildingStripView: View {
    let houses: Int
    let compact: Bool

    public var body: some View {
        HStack(spacing: compact ? 1.5 : 3) {
            if houses >= 5 {
                HStack(spacing: 2) {
                    Image(systemName: "building.2.fill")
                        .font(.system(size: compact ? 8 : 11, weight: .black))
                    if !compact {
                        Text("HOTEL")
                            .font(.system(size: 8, weight: .black, design: .rounded))
                    }
                }
                .foregroundStyle(.white)
                .padding(.horizontal, compact ? 3 : 6)
                .padding(.vertical, 1.5)
                .background(Capsule().fill(CartoonPalette.coral))
                .overlay(Capsule().stroke(CartoonPalette.ink, lineWidth: 1.2))
            } else {
                ForEach(0..<houses, id: \.self) { _ in
                    Image(systemName: "house.fill")
                        .font(.system(size: compact ? 7.5 : 10, weight: .black))
                        .foregroundStyle(Color(hex: "#2BB88E"))
                        .shadow(color: .white, radius: 0.6)
                }
            }
        }
    }
}
