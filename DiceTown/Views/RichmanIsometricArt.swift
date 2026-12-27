import SwiftUI

// MARK: - Reusable 2:1 Isometric Diamond Helper

public struct IsoDiamondShape: Shape {
    public init() {}

    public func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
        p.closeSubpath()
        return p
    }
}

// MARK: - Authentic Richman 4 Fun HD Square Isometric City Island Backdrop

public struct RichmanIslandBackdropView: View {
    public init() {}

    public var body: some View {
        ZStack {
            Canvas { ctx, size in
                drawOceanAndWaves(ctx: &ctx, size: size)
                drawSquareIslandBase(ctx: &ctx)
                drawCentralSquarePark(ctx: &ctx)
            }
            .frame(width: RichmanMapLayout.canvasWidth, height: RichmanMapLayout.canvasHeight)

            centralTownMonument
                .position(RichmanMapLayout.isoPoint(gx: 5.0, gy: 5.0))

            ForEach(RichmanMapLayout.sceneryProps) { prop in
                sceneryPropView(prop)
                    .position(prop.position)
                    .zIndex(prop.depth)
            }
        }
        .frame(width: RichmanMapLayout.canvasWidth, height: RichmanMapLayout.canvasHeight)
    }

    private func isoQuad(gx0: CGFloat, gy0: CGFloat, gx1: CGFloat, gy1: CGFloat, yOffset: CGFloat = 0) -> Path {
        let p0 = RichmanMapLayout.isoPoint(gx: gx0, gy: gy0)
        let p1 = RichmanMapLayout.isoPoint(gx: gx1, gy: gy0)
        let p2 = RichmanMapLayout.isoPoint(gx: gx1, gy: gy1)
        let p3 = RichmanMapLayout.isoPoint(gx: gx0, gy: gy1)
        var path = Path()
        path.move(to: CGPoint(x: p0.x, y: p0.y + yOffset))
        path.addLine(to: CGPoint(x: p1.x, y: p1.y + yOffset))
        path.addLine(to: CGPoint(x: p2.x, y: p2.y + yOffset))
        path.addLine(to: CGPoint(x: p3.x, y: p3.y + yOffset))
        path.closeSubpath()
        return path
    }

    private func drawOceanAndWaves(ctx: inout GraphicsContext, size: CGSize) {
        ctx.fill(
            Path(CGRect(origin: .zero, size: size)),
            with: .linearGradient(
                Gradient(colors: [Color(hex: "#6BD2F2"), Color(hex: "#46B7E5"), Color(hex: "#2E9DD4")]),
                startPoint: .zero,
                endPoint: CGPoint(x: size.width, y: size.height)
            )
        )

        var wavePath = Path()
        for row in stride(from: 90.0, to: 1510.0, by: 140.0) {
            for col in stride(from: 70.0 + (Int(row) % 280 == 0 ? 80 : 0), to: 2300.0, by: 280.0) {
                wavePath.move(to: CGPoint(x: col, y: row))
                wavePath.addQuadCurve(to: CGPoint(x: col + 36, y: row), control: CGPoint(x: col + 18, y: row - 9))
                wavePath.addQuadCurve(to: CGPoint(x: col + 72, y: row), control: CGPoint(x: col + 54, y: row + 9))
            }
        }
        ctx.stroke(wavePath, with: .color(.white.opacity(0.32)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
    }

    private func drawSquareIslandBase(ctx: inout GraphicsContext) {
        ctx.fill(isoQuad(gx0: -2.05, gy0: -2.05, gx1: 12.05, gy1: 12.05, yOffset: 24), with: .color(Color(hex: "#A8F0FC").opacity(0.5)))

        let wallDepth: CGFloat = 34
        let pLeft  = RichmanMapLayout.isoPoint(gx: -1.7, gy: 11.7)
        let pBot   = RichmanMapLayout.isoPoint(gx: 11.7, gy: 11.7)
        let pRight = RichmanMapLayout.isoPoint(gx: 11.7, gy: -1.7)

        var leftCliff = Path()
        leftCliff.move(to: pLeft); leftCliff.addLine(to: pBot)
        leftCliff.addLine(to: CGPoint(x: pBot.x, y: pBot.y + wallDepth))
        leftCliff.addLine(to: CGPoint(x: pLeft.x, y: pLeft.y + wallDepth))
        leftCliff.closeSubpath()
        ctx.fill(leftCliff, with: .color(Color(hex: "#B58E63")))
        ctx.stroke(leftCliff, with: .color(CartoonPalette.ink), lineWidth: 3.5)

        var rightCliff = Path()
        rightCliff.move(to: pBot); rightCliff.addLine(to: pRight)
        rightCliff.addLine(to: CGPoint(x: pRight.x, y: pRight.y + wallDepth))
        rightCliff.addLine(to: CGPoint(x: pBot.x, y: pBot.y + wallDepth))
        rightCliff.closeSubpath()
        ctx.fill(rightCliff, with: .color(Color(hex: "#8F6B46")))
        ctx.stroke(rightCliff, with: .color(CartoonPalette.ink), lineWidth: 3.5)

        let deck = isoQuad(gx0: -1.7, gy0: -1.7, gx1: 11.7, gy1: 11.7)
        ctx.fill(deck, with: .color(Color(hex: "#F2E6CC")))
        ctx.stroke(deck, with: .color(CartoonPalette.ink), lineWidth: 4.5)

        // Bright clean Richman city lawn framing the avenues and outer parcels
        let turf = isoQuad(gx0: -1.52, gy0: -1.52, gx1: 11.52, gy1: 11.52)
        ctx.fill(
            turf,
            with: .radialGradient(
                Gradient(colors: [Color(hex: "#D5F7B4"), Color(hex: "#9EE084"), Color(hex: "#78C96C")]),
                center: RichmanMapLayout.islandCenter,
                startRadius: 80,
                endRadius: 980
            )
        )
        ctx.stroke(turf, with: .color(Color(hex: "#4B8B49")), lineWidth: 3.5)

        // Continuous dark-slate curb apron beneath the 10x10 gray Richman road ribbon
        let roadOuter = isoQuad(gx0: -0.56, gy0: -0.56, gx1: 10.56, gy1: 10.56)
        ctx.fill(roadOuter, with: .color(Color(hex: "#586372")))
        ctx.stroke(roadOuter, with: .color(Color(hex: "#38414D")), lineWidth: 3)
    }

    private func drawCentralSquarePark(ctx: inout GraphicsContext) {
        let innerPark = isoQuad(gx0: 0.56, gy0: 0.56, gx1: 9.44, gy1: 9.44)
        ctx.fill(
            innerPark,
            with: .linearGradient(
                Gradient(colors: [Color(hex: "#D2F7AD"), Color(hex: "#98DF7E")]),
                startPoint: RichmanMapLayout.isoPoint(gx: 0.56, gy: 0.56),
                endPoint: RichmanMapLayout.isoPoint(gx: 9.44, gy: 9.44)
            )
        )
        ctx.stroke(innerPark, with: .color(Color(hex: "#F5E5B0")), lineWidth: 7)
        ctx.stroke(innerPark, with: .color(Color(hex: "#4D8A4B")), lineWidth: 2.5)

        var gridLines = Path()
        for g in 2...8 {
            let gf = CGFloat(g)
            gridLines.move(to: RichmanMapLayout.isoPoint(gx: gf, gy: 0.9))
            gridLines.addLine(to: RichmanMapLayout.isoPoint(gx: gf, gy: 9.1))
            gridLines.move(to: RichmanMapLayout.isoPoint(gx: 0.9, gy: gf))
            gridLines.addLine(to: RichmanMapLayout.isoPoint(gx: 9.1, gy: gf))
        }
        ctx.stroke(gridLines, with: .color(.white.opacity(0.22)), lineWidth: 2)

        let walkA = isoQuad(gx0: 4.55, gy0: 0.66, gx1: 5.45, gy1: 9.34)
        let walkB = isoQuad(gx0: 0.66, gy0: 4.55, gx1: 9.34, gy1: 5.45)
        ctx.fill(walkA, with: .color(Color(hex: "#F8EFD6")))
        ctx.fill(walkB, with: .color(Color(hex: "#F8EFD6")))
        ctx.stroke(walkA, with: .color(Color(hex: "#C4A472")), lineWidth: 2)
        ctx.stroke(walkB, with: .color(Color(hex: "#C4A472")), lineWidth: 2)

        let plaza = isoQuad(gx0: 3.85, gy0: 3.85, gx1: 6.15, gy1: 6.15)
        ctx.fill(plaza, with: .color(Color(hex: "#FFF9E8")))
        ctx.stroke(plaza, with: .color(Color(hex: "#D7A95A")), lineWidth: 5)
        ctx.stroke(plaza, with: .color(CartoonPalette.ink.opacity(0.55)), lineWidth: 2)

        let pond = isoQuad(gx0: 1.55, gy0: 5.85, gx1: 4.15, gy1: 7.75)
        ctx.fill(
            pond,
            with: .linearGradient(
                Gradient(colors: [Color(hex: "#7EE3FF"), Color(hex: "#3DB6E6")]),
                startPoint: RichmanMapLayout.isoPoint(gx: 1.55, gy: 5.85),
                endPoint: RichmanMapLayout.isoPoint(gx: 4.15, gy: 7.75)
            )
        )
        ctx.stroke(pond, with: .color(Color(hex: "#FFF0BF")), lineWidth: 6)
        ctx.stroke(pond, with: .color(CartoonPalette.ink.opacity(0.45)), lineWidth: 2)

        let bridge = isoQuad(gx0: 2.55, gy0: 5.65, gx1: 3.25, gy1: 7.95)
        ctx.fill(bridge, with: .color(Color(hex: "#E84848")))
        ctx.stroke(bridge, with: .color(CartoonPalette.ink), lineWidth: 2.8)
    }

    private var centralTownMonument: some View {
        ZStack {
            IsoDiamondShape()
                .fill(Color(hex: "#7EE3FF"))
                .frame(width: 126, height: 63)
                .overlay(IsoDiamondShape().stroke(Color(hex: "#FFF3B0"), lineWidth: 5))
                .overlay(IsoDiamondShape().stroke(CartoonPalette.ink, lineWidth: 2.2))
                .shadow(color: CartoonPalette.ink.opacity(0.22), radius: 4, y: 4)

            VStack(spacing: 1) {
                Text("⛲️").font(.system(size: 40))
                Text("4 FUN HD")
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8).padding(.vertical, 2)
                    .background(Capsule().fill(CartoonPalette.coral))
                    .overlay(Capsule().stroke(CartoonPalette.ink, lineWidth: 1.5))
            }
            .offset(y: -14)
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func sceneryPropView(_ prop: RichmanSceneryProp) -> some View {
        Group {
            switch prop.kind {
            case "boat":
                Text("⛵️").font(.system(size: 40)).shadow(color: .black.opacity(0.2), radius: 2, y: 3)
            case "ferris":
                Text("🎡").font(.system(size: 62)).shadow(color: .black.opacity(0.24), radius: 3, y: 5)
            case "tower":
                Text("🗼").font(.system(size: 64)).shadow(color: .black.opacity(0.24), radius: 3, y: 5)
            case "sakura":
                ZStack {
                    Ellipse().fill(.black.opacity(0.16)).frame(width: 44, height: 18).offset(y: 22)
                    Text("🌸").font(.system(size: 20)).offset(x: -11, y: -14)
                    Text("🌳").font(.system(size: 42))
                    Text("🌸").font(.system(size: 17)).offset(x: 12, y: -6)
                }
            case "pine":
                ZStack {
                    Ellipse().fill(.black.opacity(0.18)).frame(width: 42, height: 16).offset(y: 22)
                    Text("🌲").font(.system(size: 46))
                }
            default:
                Text("🌷🌼").font(.system(size: 22))
            }
        }
        .scaleEffect(prop.scale)
        .allowsHitTesting(false)
    }
}

// MARK: - Authentic Richman 4 Fun HD Smooth Gray Road Square + Glossy Event Discs

public struct RichmanRoadTileView: View {
    let tile: BoardTile
    let plotSide: Int
    let ownership: PropertyOwnership?
    let ownerPersona: AIPersona?
    let hasRoadblock: Bool
    let hasBomb: Bool
    let spirit: TownSpiritKind?
    let isCurrentTile: Bool
    let cardTargetBadge: String?
    let cardTargetColor: Color?
    let language: AppLanguage

    private let w: CGFloat = 148
    private let h: CGFloat = 74
    private let slab: CGFloat = 8

    public init(
        tile: BoardTile,
        plotSide: Int,
        ownership: PropertyOwnership?,
        ownerPersona: AIPersona?,
        hasRoadblock: Bool,
        hasBomb: Bool,
        spirit: TownSpiritKind?,
        isCurrentTile: Bool,
        cardTargetBadge: String? = nil,
        cardTargetColor: Color? = nil,
        language: AppLanguage
    ) {
        self.tile = tile
        self.plotSide = plotSide
        self.ownership = ownership
        self.ownerPersona = ownerPersona
        self.hasRoadblock = hasRoadblock
        self.hasBomb = hasBomb
        self.spirit = spirit
        self.isCurrentTile = isCurrentTile
        self.cardTargetBadge = cardTargetBadge
        self.cardTargetColor = cardTargetColor
        self.language = language
    }

    public var body: some View {
        ZStack {
            // 1. Flush Medium-Gray Richman Asphalt Square Tile (clean seams, zero pill clutter!)
            Canvas { ctx, size in
                let cx = size.width / 2
                let topY: CGFloat = 8
                let top   = CGPoint(x: cx,         y: topY)
                let right = CGPoint(x: cx + w / 2, y: topY + h / 2)
                let bot   = CGPoint(x: cx,         y: topY + h)
                let left  = CGPoint(x: cx - w / 2, y: topY + h / 2)

                var leftFace = Path()
                leftFace.move(to: left); leftFace.addLine(to: bot)
                leftFace.addLine(to: CGPoint(x: bot.x, y: bot.y + slab))
                leftFace.addLine(to: CGPoint(x: left.x, y: left.y + slab))
                leftFace.closeSubpath()
                ctx.fill(leftFace, with: .color(Color(hex: "#677382")))

                var rightFace = Path()
                rightFace.move(to: bot); rightFace.addLine(to: right)
                rightFace.addLine(to: CGPoint(x: right.x, y: right.y + slab))
                rightFace.addLine(to: CGPoint(x: bot.x, y: bot.y + slab))
                rightFace.closeSubpath()
                ctx.fill(rightFace, with: .color(Color(hex: "#4E5968")))

                var topFace = Path()
                topFace.move(to: top); topFace.addLine(to: right); topFace.addLine(to: bot); topFace.addLine(to: left)
                topFace.closeSubpath()
                let fillColor: Color
                if let targetColor = cardTargetColor {
                    fillColor = targetColor.opacity(0.42)
                } else {
                    fillColor = isCurrentTile ? Color(hex: "#AAB8C8") : Color(hex: "#939FA9")
                }
                ctx.fill(topFace, with: .color(fillColor))
                ctx.stroke(
                    topFace,
                    with: .color(cardTargetColor ?? (isCurrentTile ? CartoonPalette.sunny : Color(hex: "#6B7684"))),
                    lineWidth: cardTargetColor != nil ? 4.8 : (isCurrentTile ? 3.5 : 1.6)
                )

                // Subtle inner asphalt sheen
                let inset: CGFloat = 7
                var inner = Path()
                inner.move(to: CGPoint(x: top.x, y: top.y + inset * 0.5))
                inner.addLine(to: CGPoint(x: right.x - inset, y: right.y))
                inner.addLine(to: CGPoint(x: bot.x, y: bot.y - inset * 0.5))
                inner.addLine(to: CGPoint(x: left.x + inset, y: left.y))
                inner.closeSubpath()
                ctx.stroke(inner, with: .color(.white.opacity(cardTargetColor != nil ? 0.65 : 0.24)), lineWidth: cardTargetColor != nil ? 2.0 : 1.2)

                // Bright owner curb strip facing the bought lot (extra obvious ownership cue!)
                if let ownerPersona {
                    var edge = Path()
                    switch plotSide {
                    case 0: edge.move(to: left);  edge.addLine(to: bot)
                    case 1: edge.move(to: left);  edge.addLine(to: top)
                    case 2: edge.move(to: top);   edge.addLine(to: right)
                    default: edge.move(to: right); edge.addLine(to: bot)
                    }
                    ctx.stroke(edge, with: .color(Color(hex: ownerPersona.accentHex)), style: StrokeStyle(lineWidth: 6.5, lineCap: .round))
                }
            }
            .frame(width: w + 8, height: h + slab + 16)

            // 2. Iconic Glossy 2:1 Foreshortened Richman Event Discs embedded right on the gray road!
            if let disc = eventDiscSpec {
                ZStack {
                    Ellipse()
                        .fill(Color.black.opacity(0.26))
                        .frame(width: 82, height: 42)
                        .offset(y: 3)

                    Ellipse()
                        .fill(LinearGradient(colors: [disc.top, disc.bot], startPoint: .top, endPoint: .bottom))
                        .frame(width: 80, height: 40)
                        .overlay(Ellipse().stroke(.white.opacity(0.75), lineWidth: 2))
                        .overlay(Ellipse().stroke(CartoonPalette.ink, lineWidth: 1.6))

                    Ellipse()
                        .fill(.white.opacity(0.28))
                        .frame(width: 52, height: 14)
                        .offset(y: -8)

                    Text(disc.label)
                        .font(.system(size: disc.fontSize, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.45), radius: 1, y: 1)
                }
                .offset(y: -4)
            } else if tile.isOwnable, let ownerPersona {
                // Subtle colored ownership gem on the clean gray street
                Circle()
                    .fill(Color(hex: ownerPersona.accentHex))
                    .frame(width: 14, height: 14)
                    .overlay(Circle().stroke(.white, lineWidth: 2))
                    .shadow(color: Color(hex: ownerPersona.accentHex).opacity(0.55), radius: 3)
                    .offset(y: -4)
            }

            // 3. Floating Illustrated Roaming Spirit / Time Bomb / Roadblock right on top of the gray road!
            if let spirit {
                ZStack {
                    Ellipse()
                        .fill(Color(hex: spirit.accentHex).opacity(0.32))
                        .frame(width: 68, height: 30)
                        .overlay(Ellipse().stroke(spirit.isGood ? CartoonPalette.sunny : Color(hex: "#C084FC"), lineWidth: 2.2))
                        .offset(y: 2)
                    RichmanSpiritSpriteView(kind: spirit, size: 54, showLabel: true, turnsLeft: nil, language: language)
                        .offset(y: -34)
                }
            } else if hasBomb {
                VStack(spacing: 1) {
                    Text("💣")
                        .font(.system(size: 27))
                        .padding(5)
                        .background(Circle().fill(Color(hex: "#FEE2E2")))
                        .overlay(Circle().stroke(CartoonPalette.coral, lineWidth: 2.5))
                        .shadow(color: CartoonPalette.coral.opacity(0.5), radius: 5, y: 2)
                }
                .offset(y: -26)
            } else if hasRoadblock {
                VStack(spacing: 1) {
                    Text("🚧")
                        .font(.system(size: 27))
                        .padding(5)
                        .background(Circle().fill(Color(hex: "#FFF7ED")))
                        .overlay(Circle().stroke(Color(hex: "#F97316"), lineWidth: 2.5))
                        .shadow(color: Color(hex: "#F97316").opacity(0.45), radius: 5, y: 2)
                }
                .offset(y: -26)
            }

            // 4. Direct On-Map Tap Target Reticle & Distance/Action Pill (Roadblock, Time Bomb, Remote Dice)
            if let badge = cardTargetBadge, let targetColor = cardTargetColor {
                VStack(spacing: 2) {
                    Text(badge)
                        .font(.system(size: 12.5, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Capsule().fill(targetColor))
                        .overlay(Capsule().stroke(Color(hex: "#FFF9DB"), lineWidth: 2.2))
                        .overlay(Capsule().stroke(CartoonPalette.ink, lineWidth: 1.4))
                        .shadow(color: targetColor.opacity(0.6), radius: 6, y: 3)
                }
                .offset(y: spirit != nil || hasRoadblock || hasBomb ? -58 : -24)
            }
        }
    }

    private struct DiscSpec {
        let top: Color
        let bot: Color
        let label: String
        let fontSize: CGFloat
    }

    private var eventDiscSpec: DiscSpec? {
        if let ov = BoardDefinition.richmanOverlay(for: tile.id) {
            switch ov {
            case .cardShop:
                return DiscSpec(top: Color(hex: "#3B82F6"), bot: Color(hex: "#1D4ED8"), label: language == .zh ? "🎴卡片" : "CARD", fontSize: 12)
            case .arcadeMiniGame:
                return DiscSpec(top: Color(hex: "#34D399"), bot: Color(hex: "#059669"), label: language == .zh ? "🎮游戏" : "PLAY", fontSize: 12)
            case .townBank:
                return DiscSpec(top: Color(hex: "#FBBF24"), bot: Color(hex: "#D97706"), label: language == .zh ? "🏦银行" : "BANK", fontSize: 12)
            }
        }
        switch tile.kind {
        case .go:
            return DiscSpec(top: Color(hex: "#FB7185"), bot: Color(hex: "#E11D48"), label: "GO!", fontSize: 14)
        case .jail:
            return DiscSpec(top: Color(hex: "#38BDF8"), bot: Color(hex: "#0284C7"), label: language == .zh ? "🏥诊所" : "HOSP", fontSize: 12)
        case .freeParking:
            return DiscSpec(top: Color(hex: "#4ADE80"), bot: Color(hex: "#16A34A"), label: language == .zh ? "⛲️公园" : "PARK", fontSize: 12)
        case .goToJail:
            return DiscSpec(top: Color(hex: "#F87171"), bot: Color(hex: "#DC2626"), label: language == .zh ? "🚓巡逻" : "STOP", fontSize: 12)
        case .tax, .chance, .treasure:
            return DiscSpec(top: Color(hex: "#A855F7"), bot: Color(hex: "#6D28D9"), label: "NEWS", fontSize: 13)
        default:
            return nil
        }
    }
}

// MARK: - 1-Tile Square Land Plot (Starts NEUTRAL GRAY -> Bold Owner Color Rim & Richman Buildings!)

public struct RichmanIsometricPlotView: View {
    let tile: BoardTile
    let ownership: PropertyOwnership?
    let ownerPersona: AIPersona?
    let isTargetHighlight: Bool
    let isJustBought: Bool
    let cardTargetLabel: String?
    let cardTargetColor: Color?
    let language: AppLanguage

    private let w: CGFloat = 140
    private let h: CGFloat = 70

    public init(
        tile: BoardTile,
        ownership: PropertyOwnership?,
        ownerPersona: AIPersona?,
        isTargetHighlight: Bool,
        isJustBought: Bool,
        cardTargetLabel: String? = nil,
        cardTargetColor: Color? = nil,
        language: AppLanguage
    ) {
        self.tile = tile
        self.ownership = ownership
        self.ownerPersona = ownerPersona
        self.isTargetHighlight = isTargetHighlight
        self.isJustBought = isJustBought
        self.cardTargetLabel = cardTargetLabel
        self.cardTargetColor = cardTargetColor
        self.language = language
    }

    public var body: some View {
        ZStack(alignment: .center) {
            // 1. TRUE 2:1 ISOMETRIC SQUARE LAND PAD (Starts NEUTRAL GRAY -> Vibrant Owner Rim!)
            squareLandPad

            // 2. Pulsing Target Highlight when player can Buy/Upgrade OR direct-tap target this plot with a card!
            if let cardColor = cardTargetColor {
                IsoDiamondShape()
                    .fill(cardColor.opacity(0.28))
                    .frame(width: w + 10, height: h + 6)
                IsoDiamondShape()
                    .stroke(cardColor, lineWidth: 6.5)
                    .frame(width: w + 10, height: h + 6)
                    .shadow(color: cardColor, radius: 10)
            } else if isTargetHighlight {
                IsoDiamondShape()
                    .stroke(Color(hex: "#FFE600"), lineWidth: 6)
                    .frame(width: w + 8, height: h + 4)
                    .shadow(color: Color(hex: "#FFD000"), radius: 10)
            }

            // 3. 3D Structure / Owned Totem / Gray Price Sign
            Group {
                if let ov = BoardDefinition.richmanOverlay(for: tile.id) {
                    specialSquarePavilion(overlay: ov)
                } else if tile.kind == .go {
                    specialSquareLandmark(emoji: "🚩", label: language == .zh ? "起点" : "START", roof: Color(hex: "#E11D48"), wall: Color(hex: "#FFF8E7"))
                } else if tile.kind == .jail {
                    specialSquareLandmark(emoji: "🏥", label: language == .zh ? "小镇诊所" : "Clinic", roof: Color(hex: "#0284C7"), wall: Color(hex: "#FFFFFF"))
                } else if tile.kind == .freeParking {
                    specialSquareLandmark(emoji: "⛲️", label: language == .zh ? "市民公园" : "Park", roof: Color(hex: "#16A34A"), wall: Color(hex: "#F0FDF4"))
                } else if tile.kind == .goToJail {
                    specialSquareLandmark(emoji: "🚓", label: language == .zh ? "巡逻站" : "Patrol", roof: Color(hex: "#DC2626"), wall: Color(hex: "#EFF6FF"))
                } else if tile.isOwnable {
                    ownableSquareStructure
                }
            }
            .offset(y: -16)

            // 4. Floating Callout right above the plot!
            if let label = cardTargetLabel, let cardColor = cardTargetColor {
                Text(label)
                    .font(.system(size: 11.5, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10).padding(.vertical, 3.5)
                    .background(Capsule().fill(cardColor))
                    .overlay(Capsule().stroke(Color(hex: "#FFF9DB"), lineWidth: 2))
                    .overlay(Capsule().stroke(CartoonPalette.ink, lineWidth: 1.4))
                    .shadow(color: cardColor.opacity(0.6), radius: 5, y: 2)
                    .offset(y: -56)
            } else if isTargetHighlight && ownership == nil && tile.isOwnable {
                Text(language == .zh ? "👇 买下 $\(tile.price)!" : "👇 BUY $\(tile.price)!")
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundStyle(CartoonPalette.ink)
                    .padding(.horizontal, 9).padding(.vertical, 3)
                    .background(Capsule().fill(CartoonPalette.sunny))
                    .overlay(Capsule().stroke(CartoonPalette.ink, lineWidth: 1.8))
                    .shadow(color: .black.opacity(0.28), radius: 3, y: 2)
                    .offset(y: -48)
            } else if isJustBought {
                Text(language == .zh ? "✨ 已购入!" : "✨ OWNED!")
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 9).padding(.vertical, 3)
                    .background(Capsule().fill(ownerPersona.map { Color(hex: $0.accentHex) } ?? CartoonPalette.mint))
                    .overlay(Capsule().stroke(.white, lineWidth: 1.6))
                    .shadow(color: .black.opacity(0.25), radius: 3, y: 2)
                    .offset(y: -48)
            }
        }
        .frame(width: 152, height: 128)
    }

    private var squareLandPad: some View {
        let ownerColor = ownerPersona.map { Color(hex: $0.accentHex) }
        let isSpecial = !tile.isOwnable || BoardDefinition.richmanOverlay(for: tile.id) != nil

        return ZStack {
            // Extruded 3D concrete base edge
            IsoDiamondShape()
                .fill(ownerColor?.opacity(0.75) ?? Color(hex: "#717C8A"))
                .frame(width: w, height: h)
                .offset(y: 7)

            // Main square pad:
            // - UNOWNED = NEUTRAL GRAY CONCRETE (#D0D7E0 with #8C97A6 gray border)
            // - OWNED   = CRISP PURE WHITE CONCRETE with BOLD 8.5pt OWNER-COLORED FRAME (exact image.png style!)
            IsoDiamondShape()
                .fill(
                    isSpecial
                        ? Color(hex: "#F6F2E7")
                        : (ownership != nil ? Color.white : Color(hex: "#D0D7E0"))
                )
                .frame(width: w, height: h)
                .overlay(
                    IsoDiamondShape()
                        .stroke(
                            ownerColor ?? (isSpecial ? Color(hex: "#B59560") : Color(hex: "#8F9AA8")),
                            lineWidth: ownerColor != nil ? 8.5 : 3.2
                        )
                )
                .overlay(
                    IsoDiamondShape()
                        .stroke(CartoonPalette.ink.opacity(ownership != nil ? 0.9 : 0.65), lineWidth: 2)
                )

            // Subtle gray concrete seam cross on unowned gray plots
            if !isSpecial && ownership == nil {
                Path { p in
                    p.move(to: CGPoint(x: w * 0.28, y: h * 0.28))
                    p.addLine(to: CGPoint(x: w * 0.72, y: h * 0.72))
                    p.move(to: CGPoint(x: w * 0.72, y: h * 0.28))
                    p.addLine(to: CGPoint(x: w * 0.28, y: h * 0.72))
                }
                .stroke(Color.white.opacity(0.35), lineWidth: 1.2)
                .frame(width: w, height: h)
            }
        }
        .opacity(ownership?.isMortgaged == true ? 0.58 : 1.0)
    }

    @ViewBuilder
    private var ownableSquareStructure: some View {
        let ownerColor = ownerPersona.map { Color(hex: $0.accentHex) } ?? Color(hex: "#E63946")

        if let prop = ownership {
            let level = prop.houses
            if level == 0 {
                // SUPER OBVIOUS OWNED EMPTY SQUARE: Glowing owner totem + avatar badge + owner color banner!
                VStack(spacing: 1) {
                    ZStack {
                        Circle()
                            .fill(ownerColor)
                            .frame(width: 38, height: 38)
                            .overlay(Circle().stroke(.white, lineWidth: 2.5))
                            .overlay(Circle().stroke(CartoonPalette.ink, lineWidth: 1.5))
                            .shadow(color: ownerColor.opacity(0.5), radius: 4, y: 3)
                        if let persona = ownerPersona {
                            Image(persona.avatarAsset)
                                .resizable().scaledToFill()
                                .frame(width: 30, height: 30)
                                .clipShape(Circle())
                        }
                    }
                    Text("\(ownerPersona?.defaultName.text(language) ?? "")")
                        .font(.system(size: 9, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7).padding(.vertical, 1.5)
                        .background(Capsule().fill(ownerColor))
                        .overlay(Capsule().stroke(CartoonPalette.ink, lineWidth: 1.3))
                }
                .offset(y: 4)
            } else {
                // Authentic Richman 4 Fun HD Lv.1-5 3D Buildings (blue skylight shop -> red townhouse -> gold-blue skyscraper!)
                RichmanSmallBuilding3DView(
                    level: level,
                    ownerColor: ownerColor,
                    landmarkEmoji: level >= 5 ? (prop.landmark?.emoji ?? "🏨") : nil
                )
            }
        } else {
            // Unowned Neutral GRAY Square Lot Price Sign
            VStack(spacing: 0) {
                Text(tile.shortName.text(language))
                    .font(.system(size: 8.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(Color(hex: "#475569"))
                Text("$\(tile.price)")
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundStyle(Color(hex: "#334155"))
                    .padding(.horizontal, 7).padding(.vertical, 2)
                    .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color(hex: "#F1F5F9")))
                    .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(Color(hex: "#64748B"), lineWidth: 1.6))
            }
            .offset(y: 12)
        }
    }

    private func specialSquarePavilion(overlay: RichmanTileOverlay) -> some View {
        switch overlay {
        case .cardShop:
            return specialSquareLandmark(emoji: "🏪", label: language == .zh ? "卡片屋" : "Shop", roof: Color(hex: "#2563EB"), wall: Color(hex: "#FFFFFF"))
        case .arcadeMiniGame:
            return specialSquareLandmark(emoji: "🕹️", label: language == .zh ? "游乐场" : "Arcade", roof: Color(hex: "#10B981"), wall: Color(hex: "#F0FDF4"))
        case .townBank:
            return specialSquareLandmark(emoji: "🏦", label: language == .zh ? "大银行" : "Bank", roof: Color(hex: "#D97706"), wall: Color(hex: "#FFFBEB"))
        }
    }

    private func specialSquareLandmark(emoji: String, label: String, roof: Color, wall: Color) -> some View {
        ZStack(alignment: .bottom) {
            RichmanSmallBuilding3DView(level: 2, ownerColor: roof, landmarkEmoji: emoji, forcedRoof: roof, forcedWall: wall)
            Text(label)
                .font(.system(size: 9.5, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 7).padding(.vertical, 2)
                .background(Capsule().fill(roof))
                .overlay(Capsule().stroke(CartoonPalette.ink, lineWidth: 1.4))
                .offset(y: 16)
        }
    }
}

// MARK: - 2-Tile BIG COMMERCIAL LOT (占两个格子的大型商业用地 — Fused 2x1 Isometric Concrete Plaza + Mega Complex!)

public struct RichmanBigCommercialPlotView: View {
    let lot: BigCommercialLot
    let primaryNode: RichmanMapNode
    let secondaryNode: RichmanMapNode
    let ownership: PropertyOwnership?
    let ownerPersona: AIPersona?
    let isTargetHighlight: Bool
    let isJustBought: Bool
    let cardTargetLabel: String?
    let cardTargetColor: Color?
    let language: AppLanguage

    public init(
        lot: BigCommercialLot,
        primaryNode: RichmanMapNode,
        secondaryNode: RichmanMapNode,
        ownership: PropertyOwnership?,
        ownerPersona: AIPersona?,
        isTargetHighlight: Bool,
        isJustBought: Bool,
        cardTargetLabel: String? = nil,
        cardTargetColor: Color? = nil,
        language: AppLanguage
    ) {
        self.lot = lot
        self.primaryNode = primaryNode
        self.secondaryNode = secondaryNode
        self.ownership = ownership
        self.ownerPersona = ownerPersona
        self.isTargetHighlight = isTargetHighlight
        self.isJustBought = isJustBought
        self.cardTargetLabel = cardTargetLabel
        self.cardTargetColor = cardTargetColor
        self.language = language
    }

    /// True if the 2-tile lot extends along grid X (gx); false if it extends along grid Y (gy).
    private var spansGridX: Bool { primaryNode.plotGY == secondaryNode.plotGY }

    public var body: some View {
        let ownerColor = ownerPersona.map { Color(hex: $0.accentHex) }
        let halfW = RichmanMapLayout.halfW
        let halfH = RichmanMapLayout.halfH

        return ZStack {
            // 1. Giant Seamless 2x1 Isometric Parallelogram Concrete Slab (GRAY when unowned -> Bold Owner Color Rim!)
            Canvas { ctx, size in
                let cx = size.width / 2
                let cy = size.height / 2

                // Build exact 2x1 fused parallelogram vertices relative to midpoint (cx, cy)
                let pts: [CGPoint]
                if spansGridX {
                    // Spans 2 units along gx (down-right) and 1 unit along gy (down-left)
                    let dx = halfW * 0.96
                    let dy = halfH * 0.96
                    let pTop   = CGPoint(x: cx - dx * 0.5, y: cy - dy * 1.5)
                    let pRight = CGPoint(x: cx + dx * 1.5, y: cy + dy * 0.5)
                    let pBot   = CGPoint(x: cx + dx * 0.5, y: cy + dy * 1.5)
                    let pLeft  = CGPoint(x: cx - dx * 1.5, y: cy - dy * 0.5)
                    pts = [pTop, pRight, pBot, pLeft]
                } else {
                    // Spans 1 unit along gx (down-right) and 2 units along gy (down-left)
                    let dx = halfW * 0.96
                    let dy = halfH * 0.96
                    let pTop   = CGPoint(x: cx + dx * 0.5, y: cy - dy * 1.5)
                    let pRight = CGPoint(x: cx + dx * 1.5, y: cy - dy * 0.5)
                    let pBot   = CGPoint(x: cx - dx * 0.5, y: cy + dy * 1.5)
                    let pLeft  = CGPoint(x: cx - dx * 1.5, y: cy + dy * 0.5)
                    pts = [pTop, pRight, pBot, pLeft]
                }

                func poly(_ list: [CGPoint], yo: CGFloat = 0) -> Path {
                    var p = Path()
                    p.move(to: CGPoint(x: list[0].x, y: list[0].y + yo))
                    for pt in list.dropFirst() { p.addLine(to: CGPoint(x: pt.x, y: pt.y + yo)) }
                    p.closeSubpath()
                    return p
                }

                // 3D base slab thickness
                ctx.fill(poly(pts, yo: 9), with: .color(ownerColor?.opacity(0.78) ?? Color(hex: "#677280")))

                // Main 2x1 concrete slab (NEUTRAL GRAY when unowned, PURE WHITE + BOLD OWNER RIM when owned!)
                let mainSlab = poly(pts)
                ctx.fill(mainSlab, with: .color(ownership != nil ? .white : Color(hex: "#C7D0DC")))
                ctx.stroke(mainSlab, with: .color(ownerColor ?? Color(hex: "#8491A2")), lineWidth: ownerColor != nil ? 9.5 : 4)
                ctx.stroke(mainSlab, with: .color(CartoonPalette.ink.opacity(ownership != nil ? 0.92 : 0.7)), lineWidth: 2.2)

                // Golden pulsing purchase highlight ring or Card Direct-Tap highlight ring
                if let cardColor = cardTargetColor {
                    ctx.fill(mainSlab, with: .color(cardColor.opacity(0.26)))
                    ctx.stroke(mainSlab, with: .color(cardColor), lineWidth: 7.5)
                } else if isTargetHighlight {
                    ctx.stroke(mainSlab, with: .color(Color(hex: "#FFE600")), lineWidth: 6.5)
                }

                // Subtle construction markings when unowned gray 2-tile lot
                if ownership == nil {
                    var dash = Path()
                    dash.move(to: CGPoint(x: (pts[0].x + pts[3].x) * 0.5, y: (pts[0].y + pts[3].y) * 0.5))
                    dash.addLine(to: CGPoint(x: (pts[1].x + pts[2].x) * 0.5, y: (pts[1].y + pts[2].y) * 0.5))
                    ctx.stroke(dash, with: .color(.white.opacity(0.42)), style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                }
            }
            .frame(width: 280, height: 180)

            // 2. Giant 2-Tile Commercial Structure / Unowned Big-Lot Sign / Owned Mega Plaza Totem
            if let prop = ownership {
                if prop.houses == 0 {
                    VStack(spacing: 2) {
                        HStack(spacing: 4) {
                            Text("🏗️").font(.system(size: 22))
                            if let persona = ownerPersona {
                                Image(persona.avatarAsset)
                                    .resizable().scaledToFill()
                                    .frame(width: 34, height: 34)
                                    .clipShape(Circle())
                                    .overlay(Circle().stroke(.white, lineWidth: 2))
                                    .overlay(Circle().stroke(CartoonPalette.ink, lineWidth: 1.5))
                            }
                        }
                        Text(language == .zh ? "2格商业地 · \(ownerPersona?.defaultName.text(language) ?? "")" : "2-Tile · \(ownerPersona?.defaultName.text(language) ?? "")")
                            .font(.system(size: 10, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 9).padding(.vertical, 2)
                            .background(Capsule().fill(ownerColor ?? CartoonPalette.coral))
                            .overlay(Capsule().stroke(CartoonPalette.ink, lineWidth: 1.4))
                    }
                    .offset(y: -4)
                } else {
                    // GIANT 2-TILE COMMERCIAL MEGA-COMPLEX (Shopping Mall dome / Grand Hotel / Research Lab / Energy Station!)
                    RichmanBigComplex3DView(
                        landmark: prop.landmark ?? .shoppingMall,
                        level: prop.houses,
                        spansGridX: spansGridX,
                        ownerColor: ownerColor ?? CartoonPalette.coral,
                        language: language
                    )
                    .offset(y: -CGFloat(28 + max(1, min(5, prop.houses)) * 7) * 0.5 - 1)
                }
            } else {
                VStack(spacing: 2) {
                    Text(language == .zh ? "🏗️ 大型用地 (占2格)" : "🏗️ BIG LOT (2-TILE)")
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8).padding(.vertical, 2)
                        .background(Capsule().fill(Color(hex: "#64748B")))
                        .overlay(Capsule().stroke(CartoonPalette.ink, lineWidth: 1.3))
                    Text("$\(lot.price)")
                        .font(.system(size: 12.5, weight: .black, design: .rounded))
                        .foregroundStyle(Color(hex: "#1E293B"))
                        .padding(.horizontal, 9).padding(.vertical, 2)
                        .background(RoundedRectangle(cornerRadius: 7).fill(Color(hex: "#F1F5F9")))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(Color(hex: "#64748B"), lineWidth: 1.8))
                }
                .offset(y: 0)
            }

            if let label = cardTargetLabel, let cardColor = cardTargetColor {
                Text(label)
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 11).padding(.vertical, 4)
                    .background(Capsule().fill(cardColor))
                    .overlay(Capsule().stroke(Color(hex: "#FFF9DB"), lineWidth: 2))
                    .overlay(Capsule().stroke(CartoonPalette.ink, lineWidth: 1.5))
                    .shadow(color: cardColor.opacity(0.6), radius: 6, y: 2)
                    .offset(y: -62)
            } else if isTargetHighlight && ownership == nil {
                Text(language == .zh ? "👇 2格商业大地 $\(lot.price)!" : "👇 2-TILE LOT $\(lot.price)!")
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .foregroundStyle(CartoonPalette.ink)
                    .padding(.horizontal, 10).padding(.vertical, 3.5)
                    .background(Capsule().fill(CartoonPalette.sunny))
                    .overlay(Capsule().stroke(CartoonPalette.ink, lineWidth: 2))
                    .shadow(color: .black.opacity(0.3), radius: 4, y: 2)
                    .offset(y: -52)
            } else if isJustBought {
                Text(language == .zh ? "✨ 购得2格大地!" : "✨ 2-TILE OWNED!")
                    .font(.system(size: 11.5, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10).padding(.vertical, 3)
                    .background(Capsule().fill(ownerColor ?? CartoonPalette.mint))
                    .overlay(Capsule().stroke(.white, lineWidth: 1.6))
                    .offset(y: -52)
            }
        }
        .frame(width: 280, height: 180)
        .opacity(ownership?.isMortgaged == true ? 0.58 : 1.0)
    }
}

// MARK: - Authentic Richman 4 Fun HD 1-Tile 3D Buildings (Modeled on image.png!)

public struct RichmanSmallBuilding3DView: View {
    let level: Int
    let ownerColor: Color
    let landmarkEmoji: String?
    var forcedRoof: Color? = nil
    var forcedWall: Color? = nil

    public var body: some View {
        let lv = max(1, min(5, level))
        let rx: CGFloat = lv >= 4 ? 32 : 28
        let ry: CGFloat = rx * 0.5
        let wallH: CGFloat = CGFloat(16 + lv * 8 + (lv >= 4 ? 4 : 0))
        let spireH: CGFloat = lv >= 4 ? 18 : (lv == 2 ? 10 : 0)
        let totalH: CGFloat = wallH + ry * 2 + spireH + 16

        // Authentic image.png building palettes by tier:
        // Lv.1 = Crisp white + sky-blue solar skylight shop
        // Lv.2 = Crisp white + red roof townhouse
        // Lv.3 = Warm stone + blue glass city apartment
        // Lv.4-5 = Golden-framed blue-glass skyscraper tower with crystal blue pyramid spire!
        let isGoldTower = lv >= 4 && forcedRoof == nil
        let leftWallCol: Color = forcedWall ?? (isGoldTower ? Color(hex: "#FBBF24") : Color(hex: "#FFFFFF"))
        let rightWallCol: Color = isGoldTower ? Color(hex: "#D97706") : Color(hex: "#E2E8F0")
        let roofCol: Color = forcedRoof ?? (lv == 1 ? Color(hex: "#38BDF8") : (lv == 2 ? Color(hex: "#E11D48") : (lv == 3 ? Color(hex: "#64748B") : Color(hex: "#38BDF8"))))

        return ZStack(alignment: .top) {
            Canvas { ctx, size in
                let cx = size.width / 2
                let baseY = size.height - 6
                let bBot   = CGPoint(x: cx,      y: baseY)
                let bLeft  = CGPoint(x: cx - rx, y: baseY - ry)
                let bRight = CGPoint(x: cx + rx, y: baseY - ry)
                let tBot   = CGPoint(x: cx,      y: baseY - wallH)
                let tLeft  = CGPoint(x: cx - rx, y: baseY - ry - wallH)
                let tRight = CGPoint(x: cx + rx, y: baseY - ry - wallH)
                let tTop   = CGPoint(x: cx,      y: baseY - ry * 2 - wallH)

                var shadow = Path()
                shadow.move(to: CGPoint(x: bLeft.x - 4, y: bLeft.y + 2))
                shadow.addLine(to: CGPoint(x: bBot.x, y: bBot.y + 4))
                shadow.addLine(to: CGPoint(x: bRight.x + 5, y: bRight.y + 2))
                shadow.addLine(to: CGPoint(x: cx, y: baseY - ry * 2))
                shadow.closeSubpath()
                ctx.fill(shadow, with: .color(.black.opacity(0.2)))

                var lWall = Path()
                lWall.move(to: bLeft); lWall.addLine(to: bBot); lWall.addLine(to: tBot); lWall.addLine(to: tLeft); lWall.closeSubpath()
                ctx.fill(lWall, with: .color(leftWallCol))
                ctx.stroke(lWall, with: .color(CartoonPalette.ink), lineWidth: 1.8)

                var rWall = Path()
                rWall.move(to: bBot); rWall.addLine(to: bRight); rWall.addLine(to: tRight); rWall.addLine(to: tBot); rWall.closeSubpath()
                ctx.fill(rWall, with: .color(rightWallCol))
                ctx.stroke(rWall, with: .color(CartoonPalette.ink), lineWidth: 1.8)

                // Sunlit blue glass windows (tall vertical glass curtain on Lv.4-5 gold tower!)
                let rows = min(4, lv)
                for f in 0..<rows {
                    let frac = (CGFloat(f) + 0.5) / CGFloat(rows)
                    let wy = baseY - wallH * frac + 2
                    for col in [0.30, 0.70] as [CGFloat] {
                        let lx = bLeft.x + (bBot.x - bLeft.x) * col
                        let ly = wy - ry * (1 - col)
                        var lw = Path()
                        lw.move(to: CGPoint(x: lx - 4, y: ly - 5))
                        lw.addLine(to: CGPoint(x: lx + 4, y: ly - 1))
                        lw.addLine(to: CGPoint(x: lx + 4, y: ly + 5))
                        lw.addLine(to: CGPoint(x: lx - 4, y: ly + 1))
                        lw.closeSubpath()
                        ctx.fill(lw, with: .color(isGoldTower ? Color(hex: "#7DD3FC") : Color(hex: "#38BDF8")))
                        ctx.stroke(lw, with: .color(CartoonPalette.ink), lineWidth: 0.9)

                        let rxp = bBot.x + (bRight.x - bBot.x) * col
                        let ryp = wy - ry * col
                        var rw = Path()
                        rw.move(to: CGPoint(x: rxp - 4, y: ryp - 1))
                        rw.addLine(to: CGPoint(x: rxp + 4, y: ryp - 5))
                        rw.addLine(to: CGPoint(x: rxp + 4, y: ryp + 1))
                        rw.addLine(to: CGPoint(x: rxp - 4, y: ryp + 5))
                        rw.closeSubpath()
                        ctx.fill(rw, with: .color(isGoldTower ? Color(hex: "#38BDF8") : Color(hex: "#0EA5E9")))
                        ctx.stroke(rw, with: .color(CartoonPalette.ink), lineWidth: 0.9)
                    }
                }

                // Roof: Flat blue skylight deck (Lv.1/3), pitched red cap (Lv.2), or crystal blue glass spire (Lv.4-5)!
                if spireH > 0 {
                    let pk = CGPoint(x: cx, y: tTop.y + ry - spireH)
                    var lr = Path()
                    lr.move(to: tLeft); lr.addLine(to: tBot); lr.addLine(to: pk); lr.closeSubpath()
                    ctx.fill(lr, with: .color(roofCol))
                    ctx.stroke(lr, with: .color(CartoonPalette.ink), lineWidth: 1.8)
                    var rr = Path()
                    rr.move(to: tBot); rr.addLine(to: tRight); rr.addLine(to: pk); rr.closeSubpath()
                    ctx.fill(rr, with: .color(roofCol.opacity(0.8)))
                    ctx.stroke(rr, with: .color(CartoonPalette.ink), lineWidth: 1.8)
                } else {
                    var flat = Path()
                    flat.move(to: tTop); flat.addLine(to: tRight); flat.addLine(to: tBot); flat.addLine(to: tLeft); flat.closeSubpath()
                    ctx.fill(flat, with: .color(roofCol))
                    ctx.stroke(flat, with: .color(CartoonPalette.ink), lineWidth: 1.8)
                    // Skylight grid cross on Lv.1 blue glass roof!
                    var cross = Path()
                    cross.move(to: CGPoint(x: (tTop.x + tLeft.x) * 0.5, y: (tTop.y + tLeft.y) * 0.5))
                    cross.addLine(to: CGPoint(x: (tRight.x + tBot.x) * 0.5, y: (tRight.y + tBot.y) * 0.5))
                    ctx.stroke(cross, with: .color(.white.opacity(0.75)), lineWidth: 1.6)
                }
            }
            .frame(width: rx * 2 + 16, height: totalH)

            if let em = landmarkEmoji {
                Text(em)
                    .font(.system(size: 19))
                    .padding(3)
                    .background(Circle().fill(.white.opacity(0.95)))
                    .overlay(Circle().stroke(ownerColor, lineWidth: 2))
                    .shadow(color: .black.opacity(0.22), radius: 2, y: 2)
                    .offset(y: -8)
            }
        }
    }
}

// MARK: - Giant 2-Tile Commercial Mega-Complex (Modeled on image.png's Glass Dome Mall & Luxury Hotel!)

public struct RichmanBigComplex3DView: View {
    let landmark: CommercialLandmark
    let level: Int
    let spansGridX: Bool
    let ownerColor: Color
    let language: AppLanguage

    public var body: some View {
        let lv = max(1, min(5, level))
        let h: CGFloat = CGFloat(28 + lv * 7)
        let primaryTrim: Color = {
            switch landmark {
            case .shoppingMall:  return Color(hex: "#F59E0B") // Iconic image.png Gold & Blue Glass Mall!
            case .resortHotel:   return Color(hex: "#E11D48") // Crimson & Gold Luxury Resort Hotel!
            case .researchLab:   return Color(hex: "#06B6D4") // Futuristic Cyan Twin-Dome Lab!
            case .energyStation: return Color(hex: "#22C55E") // Bright Solar Canopy Energy Plaza!
            }
        }()

        return ZStack(alignment: .top) {
            Canvas { ctx, size in
                let cx = size.width / 2
                let cy = size.height - 54 // exact base center of 2x1 elongated footprint
                let dx: CGFloat = 74
                let dy: CGFloat = 37
                let longSpan: CGFloat = 0.72
                let shortSpan: CGFloat = 0.34

                let bT: CGPoint
                let bR: CGPoint
                let bB: CGPoint
                let bL: CGPoint
                if spansGridX {
                    bT = CGPoint(x: cx + (-longSpan + shortSpan) * dx, y: cy + (-longSpan - shortSpan) * dy)
                    bR = CGPoint(x: cx + ( longSpan + shortSpan) * dx, y: cy + ( longSpan - shortSpan) * dy)
                    bB = CGPoint(x: cx + ( longSpan - shortSpan) * dx, y: cy + ( longSpan + shortSpan) * dy)
                    bL = CGPoint(x: cx + (-longSpan - shortSpan) * dx, y: cy + (-longSpan + shortSpan) * dy)
                } else {
                    bT = CGPoint(x: cx + (-shortSpan + longSpan) * dx, y: cy + (-shortSpan - longSpan) * dy)
                    bR = CGPoint(x: cx + ( shortSpan + longSpan) * dx, y: cy + ( shortSpan - longSpan) * dy)
                    bB = CGPoint(x: cx + ( shortSpan - longSpan) * dx, y: cy + ( shortSpan + longSpan) * dy)
                    bL = CGPoint(x: cx + (-shortSpan - longSpan) * dx, y: cy + (-shortSpan + longSpan) * dy)
                }

                let tT = CGPoint(x: bT.x, y: bT.y - h)
                let tR = CGPoint(x: bR.x, y: bR.y - h)
                let tB = CGPoint(x: bB.x, y: bB.y - h)
                let tL = CGPoint(x: bL.x, y: bL.y - h)

                // Ground shadow
                var sh = Path()
                sh.move(to: CGPoint(x: bL.x - 5, y: bL.y + 4))
                sh.addLine(to: CGPoint(x: bB.x, y: bB.y + 6))
                sh.addLine(to: CGPoint(x: bR.x + 5, y: bR.y + 4))
                sh.addLine(to: CGPoint(x: bT.x, y: bT.y + 2))
                sh.closeSubpath()
                ctx.fill(sh, with: .color(.black.opacity(0.24)))

                // Main wide 2-tile left & right glass-and-gold facades
                var lw = Path()
                lw.move(to: bL); lw.addLine(to: bB); lw.addLine(to: tB); lw.addLine(to: tL); lw.closeSubpath()
                ctx.fill(lw, with: .color(Color(hex: "#FFF9E6")))
                ctx.stroke(lw, with: .color(CartoonPalette.ink), lineWidth: 2)

                var rw = Path()
                rw.move(to: bB); rw.addLine(to: bR); rw.addLine(to: tR); rw.addLine(to: tB); rw.closeSubpath()
                ctx.fill(rw, with: .color(Color(hex: "#E2ECF7")))
                ctx.stroke(rw, with: .color(CartoonPalette.ink), lineWidth: 2)

                func lerp(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
                    CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
                }

                // Wide panoramic blue-glass bands across both elongated facades
                for band in [0.30, 0.68] as [CGFloat] {
                    let yOff = h * band
                    let l0 = lerp(bL, bB, 0.08), l1 = lerp(bL, bB, 0.92)
                    var glL = Path()
                    glL.move(to: CGPoint(x: l0.x, y: l0.y - yOff))
                    glL.addLine(to: CGPoint(x: l1.x, y: l1.y - yOff))
                    glL.addLine(to: CGPoint(x: l1.x, y: l1.y - yOff - 10))
                    glL.addLine(to: CGPoint(x: l0.x, y: l0.y - yOff - 10))
                    glL.closeSubpath()
                    ctx.fill(glL, with: .color(Color(hex: "#38BDF8")))
                    ctx.stroke(glL, with: .color(primaryTrim), lineWidth: 1.5)

                    let r0 = lerp(bB, bR, 0.08), r1 = lerp(bB, bR, 0.92)
                    var glR = Path()
                    glR.move(to: CGPoint(x: r0.x, y: r0.y - yOff))
                    glR.addLine(to: CGPoint(x: r1.x, y: r1.y - yOff))
                    glR.addLine(to: CGPoint(x: r1.x, y: r1.y - yOff - 10))
                    glR.addLine(to: CGPoint(x: r0.x, y: r0.y - yOff - 10))
                    glR.closeSubpath()
                    ctx.fill(glR, with: .color(Color(hex: "#0EA5E9")))
                    ctx.stroke(glR, with: .color(primaryTrim), lineWidth: 1.5)
                }

                // Golden-rimmed skylight roof deck
                var roof = Path()
                roof.move(to: tT); roof.addLine(to: tR); roof.addLine(to: tB); roof.addLine(to: tL); roof.closeSubpath()
                ctx.fill(roof, with: .color(primaryTrim))
                ctx.stroke(roof, with: .color(CartoonPalette.ink), lineWidth: 2)

                // Iconic image.png Curved Crystal Blue Glass Dome crowning the 2-tile plaza!
                let domeRect = CGRect(x: cx - 30, y: cy - h - 18, width: 60, height: 32)
                ctx.fill(
                    Path(ellipseIn: domeRect),
                    with: .linearGradient(
                        Gradient(colors: [Color(hex: "#BAE6FD"), Color(hex: "#0284C7")]),
                        startPoint: CGPoint(x: cx, y: domeRect.minY),
                        endPoint: CGPoint(x: cx, y: domeRect.maxY)
                    )
                )
                ctx.stroke(Path(ellipseIn: domeRect), with: .color(.white), lineWidth: 1.8)
            }
            .frame(width: 220, height: h + 110)

            VStack(spacing: 1) {
                Text(landmark.emoji)
                    .font(.system(size: 21))
                    .padding(4)
                    .background(Circle().fill(.white.opacity(0.96)))
                    .overlay(Circle().stroke(primaryTrim, lineWidth: 2.5))
                    .shadow(color: .black.opacity(0.25), radius: 3, y: 2)

                Text("Lv.\(lv) \(landmark.title.text(language))")
                    .font(.system(size: 9, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 7).padding(.vertical, 2)
                    .background(Capsule().fill(ownerColor))
                    .overlay(Capsule().stroke(CartoonPalette.ink, lineWidth: 1.4))
            }
            .offset(y: 4)
        }
    }
}

// MARK: - Illustrated 2.5D Floating Richman Spirit Sprite (财神 / 福神 / 土地公 / 衰神 / 穷神)

public struct RichmanSpiritSpriteView: View {
    let kind: TownSpiritKind
    let size: CGFloat
    var showLabel: Bool = true
    var turnsLeft: Int? = nil
    let language: AppLanguage

    @State private var floatUp: Bool = false

    public init(kind: TownSpiritKind, size: CGFloat = 52, showLabel: Bool = true, turnsLeft: Int? = nil, language: AppLanguage) {
        self.kind = kind
        self.size = size
        self.showLabel = showLabel
        self.turnsLeft = turnsLeft
        self.language = language
    }

    public var body: some View {
        let accent = Color(hex: kind.accentHex)
        let auraColor: Color = kind.isGood ? Color(hex: "#FDE047") : Color(hex: "#A855F7")

        VStack(spacing: 1) {
            ZStack {
                // Luminous deity aura / stormy gloom halo
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [auraColor.opacity(0.62), accent.opacity(0.22), .clear],
                            center: .center,
                            startRadius: size * 0.1,
                            endRadius: size * 0.62
                        )
                    )
                    .frame(width: size * 1.25, height: size * 1.25)

                // Cute vector-illustrated 2.5D cartoon deity figure
                Canvas { ctx, canvasSize in
                    let w = canvasSize.width
                    let h = canvasSize.height
                    let cx = w * 0.5

                    // Robe / cloak torso
                    let robeRect = CGRect(x: cx - w * 0.28, y: h * 0.50, width: w * 0.56, height: h * 0.40)
                    let robePath = Path(roundedRect: robeRect, cornerRadius: w * 0.16)
                    let robeColor: Color = {
                        switch kind {
                        case .wealth:     return Color(hex: "#DC2626")
                        case .blessing:   return Color(hex: "#10B981")
                        case .land:       return Color(hex: "#D97706")
                        case .misfortune: return Color(hex: "#581C87")
                        case .broke:      return Color(hex: "#475569")
                        }
                    }()
                    ctx.fill(robePath, with: .color(robeColor))
                    ctx.stroke(robePath, with: .color(CartoonPalette.ink), lineWidth: 2)

                    // Gold trim sash for good gods / ragged X-stitch for bad gods
                    if kind.isGood {
                        let sash = Path(roundedRect: CGRect(x: cx - w * 0.08, y: h * 0.54, width: w * 0.16, height: h * 0.34), cornerRadius: 3)
                        ctx.fill(sash, with: .color(Color(hex: "#FACC15")))
                    } else {
                        var storm = Path()
                        storm.addEllipse(in: CGRect(x: cx - w * 0.34, y: h * 0.02, width: w * 0.68, height: h * 0.24))
                        ctx.fill(storm, with: .color(kind == .misfortune ? Color(hex: "#4C1D95") : Color(hex: "#64748B")))
                        ctx.stroke(storm, with: .color(CartoonPalette.ink), lineWidth: 1.5)
                    }

                    // Head
                    let headR = w * 0.23
                    let headCenter = CGPoint(x: cx, y: h * 0.38)
                    let headPath = Path(ellipseIn: CGRect(x: headCenter.x - headR, y: headCenter.y - headR, width: headR * 2, height: headR * 2))
                    let skinColor: Color = kind.isGood ? Color(hex: "#FFE4C4") : (kind == .misfortune ? Color(hex: "#DDD6FE") : Color(hex: "#CBD5E1"))
                    ctx.fill(headPath, with: .color(skinColor))
                    ctx.stroke(headPath, with: .color(CartoonPalette.ink), lineWidth: 2)

                    // Iconic Deity Headgear
                    switch kind {
                    case .wealth:
                        // Festive Mandarin Wealth Hat with golden ingot + side wings!
                        let wingL = Path(roundedRect: CGRect(x: cx - w * 0.44, y: h * 0.19, width: w * 0.20, height: h * 0.10), cornerRadius: 4)
                        let wingR = Path(roundedRect: CGRect(x: cx + w * 0.24, y: h * 0.19, width: w * 0.20, height: h * 0.10), cornerRadius: 4)
                        ctx.fill(wingL, with: .color(Color(hex: "#F59E0B")))
                        ctx.fill(wingR, with: .color(Color(hex: "#F59E0B")))
                        ctx.stroke(wingL, with: .color(CartoonPalette.ink), lineWidth: 1.5)
                        ctx.stroke(wingR, with: .color(CartoonPalette.ink), lineWidth: 1.5)
                        let hat = Path(roundedRect: CGRect(x: cx - w * 0.25, y: h * 0.10, width: w * 0.50, height: h * 0.19), cornerRadius: 6)
                        ctx.fill(hat, with: .color(Color(hex: "#DC2626")))
                        ctx.stroke(hat, with: .color(CartoonPalette.ink), lineWidth: 1.8)
                        let ingot = Path(ellipseIn: CGRect(x: cx - w * 0.11, y: h * 0.13, width: w * 0.22, height: h * 0.11))
                        ctx.fill(ingot, with: .color(Color(hex: "#FDE047")))

                    case .blessing:
                        let cap = Path(roundedRect: CGRect(x: cx - w * 0.25, y: h * 0.11, width: w * 0.50, height: h * 0.17), cornerRadius: 7)
                        ctx.fill(cap, with: .color(Color(hex: "#059669")))
                        ctx.stroke(cap, with: .color(CartoonPalette.ink), lineWidth: 1.8)
                        let gem = Path(ellipseIn: CGRect(x: cx - w * 0.08, y: h * 0.14, width: w * 0.16, height: h * 0.10))
                        ctx.fill(gem, with: .color(Color(hex: "#FDE047")))

                    case .land:
                        let cap = Path(roundedRect: CGRect(x: cx - w * 0.24, y: h * 0.12, width: w * 0.48, height: h * 0.16), cornerRadius: 8)
                        ctx.fill(cap, with: .color(Color(hex: "#F59E0B")))
                        ctx.stroke(cap, with: .color(CartoonPalette.ink), lineWidth: 1.8)
                        // Fluffy white beard!
                        let beard = Path(ellipseIn: CGRect(x: cx - w * 0.18, y: h * 0.46, width: w * 0.36, height: h * 0.20))
                        ctx.fill(beard, with: .color(.white))
                        ctx.stroke(beard, with: .color(CartoonPalette.ink), lineWidth: 1.4)

                    case .misfortune:
                        // Cute little purple devil horns!
                        var lHorn = Path()
                        lHorn.move(to: CGPoint(x: cx - w * 0.18, y: h * 0.24))
                        lHorn.addLine(to: CGPoint(x: cx - w * 0.28, y: h * 0.09))
                        lHorn.addLine(to: CGPoint(x: cx - w * 0.08, y: h * 0.18))
                        lHorn.closeSubpath()
                        var rHorn = Path()
                        rHorn.move(to: CGPoint(x: cx + w * 0.18, y: h * 0.24))
                        rHorn.addLine(to: CGPoint(x: cx + w * 0.28, y: h * 0.09))
                        rHorn.addLine(to: CGPoint(x: cx + w * 0.08, y: h * 0.18))
                        rHorn.closeSubpath()
                        ctx.fill(lHorn, with: .color(Color(hex: "#A855F7")))
                        ctx.fill(rHorn, with: .color(Color(hex: "#A855F7")))
                        ctx.stroke(lHorn, with: .color(CartoonPalette.ink), lineWidth: 1.4)
                        ctx.stroke(rHorn, with: .color(CartoonPalette.ink), lineWidth: 1.4)

                    case .broke:
                        let hood = Path(roundedRect: CGRect(x: cx - w * 0.24, y: h * 0.14, width: w * 0.48, height: h * 0.14), cornerRadius: 6)
                        ctx.fill(hood, with: .color(Color(hex: "#334155")))
                        ctx.stroke(hood, with: .color(CartoonPalette.ink), lineWidth: 1.6)
                    }

                    // Expressive cartoon eyes & mouth
                    let eyeY = h * 0.37
                    let eyeR = w * 0.036
                    ctx.fill(Path(ellipseIn: CGRect(x: cx - w * 0.10 - eyeR, y: eyeY - eyeR, width: eyeR * 2, height: eyeR * 2)), with: .color(CartoonPalette.ink))
                    ctx.fill(Path(ellipseIn: CGRect(x: cx + w * 0.10 - eyeR, y: eyeY - eyeR, width: eyeR * 2, height: eyeR * 2)), with: .color(CartoonPalette.ink))

                    if kind.isGood {
                        // Rosy cheeks + happy smile
                        ctx.fill(Path(ellipseIn: CGRect(x: cx - w * 0.17, y: h * 0.40, width: w * 0.08, height: h * 0.05)), with: .color(Color(hex: "#FB7185").opacity(0.65)))
                        ctx.fill(Path(ellipseIn: CGRect(x: cx + w * 0.09, y: h * 0.40, width: w * 0.08, height: h * 0.05)), with: .color(Color(hex: "#FB7185").opacity(0.65)))
                        var smile = Path()
                        smile.move(to: CGPoint(x: cx - w * 0.07, y: h * 0.44))
                        smile.addQuadCurve(to: CGPoint(x: cx + w * 0.07, y: h * 0.44), control: CGPoint(x: cx, y: h * 0.50))
                        ctx.stroke(smile, with: .color(CartoonPalette.ink), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                    } else {
                        // Mischievous zigzag grin
                        var smirk = Path()
                        smirk.move(to: CGPoint(x: cx - w * 0.08, y: h * 0.45))
                        smirk.addQuadCurve(to: CGPoint(x: cx + w * 0.08, y: h * 0.45), control: CGPoint(x: cx, y: h * 0.40))
                        ctx.stroke(smirk, with: .color(CartoonPalette.ink), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                    }
                }
                .frame(width: size, height: size)
                .shadow(color: accent.opacity(0.45), radius: 4, y: 2)

                // Tiny floating sparkle or lightning badge at top-right
                Text(kind.isGood ? "✨" : "⚡")
                    .font(.system(size: max(10, size * 0.25)))
                    .offset(x: size * 0.36, y: -size * 0.34)
            }
            .offset(y: floatUp ? -4 : 2)
            .onAppear {
                withAnimation(.easeInOut(duration: 1.15).repeatForever(autoreverses: true)) {
                    floatUp = true
                }
            }

            if showLabel {
                let tagText: String = {
                    let base = kind.shortLabel.text(language)
                    if let t = turnsLeft {
                        return language == .zh ? "\(base)·\(t)天" : "\(base)·\(t)d"
                    }
                    return base
                }()
                Text(tagText)
                    .font(.system(size: max(8.5, size * 0.175), weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6).padding(.vertical, 1.5)
                    .background(Capsule().fill(accent))
                    .overlay(Capsule().stroke(kind.isGood ? Color(hex: "#FFF3B0") : Color(hex: "#E9D5FF"), lineWidth: 1.4))
                    .overlay(Capsule().stroke(CartoonPalette.ink, lineWidth: 1.1))
                    .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
            }
        }
    }
}

// MARK: - Cute Map Vehicle Badge for Motorcycle (2 Dice) & Sports Car (3 Dice)

public struct RichmanVehicleRideBadgeView: View {
    let vehicle: VehicleKind
    var facingRight: Bool = false

    public init(vehicle: VehicleKind, facingRight: Bool = false) {
        self.vehicle = vehicle
        self.facingRight = facingRight
    }

    public var body: some View {
        HStack(spacing: 2) {
            Text(vehicle.emoji)
                .font(.system(size: 17))
                .scaleEffect(x: facingRight ? -1 : 1, y: 1) // Apple 🏍️/🚗 emoji naturally face left
            Text("\(vehicle.maxDice)🎲")
                .font(.system(size: 9.5, weight: .black, design: .rounded))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 6).padding(.vertical, 2.5)
        .background(
            Capsule().fill(
                LinearGradient(
                    colors: vehicle == .car
                        ? [Color(hex: "#FB7185"), Color(hex: "#DC2626")]
                        : [Color(hex: "#FB923C"), Color(hex: "#EA580C")],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        )
        .overlay(Capsule().stroke(Color(hex: "#FFF3B0"), lineWidth: 1.6))
        .overlay(Capsule().stroke(CartoonPalette.ink, lineWidth: 1.3))
        .shadow(color: .black.opacity(0.32), radius: 3, y: 2)
    }
}
