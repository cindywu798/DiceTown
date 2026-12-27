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
            // 1. Ocean, 3D Square Seawall Island, Lush Emerald Courtyard, Cross Walkways & Koi Pond Bridge
            Canvas { ctx, size in
                drawOceanAndWaves(ctx: &ctx, size: size)
                drawSquareIslandBase(ctx: &ctx)
                drawCentralSquarePark(ctx: &ctx)
            }
            .frame(width: RichmanMapLayout.canvasWidth, height: RichmanMapLayout.canvasHeight)

            // 2. Central 4 FUN HD Marble Fountain Monument
            centralTownMonument
                .position(RichmanMapLayout.isoPoint(gx: 5.0, gy: 5.0))

            // 3. Decorative Landmarks (Ferris Wheel, Red City Tower), Sakura Trees, Pines & Boats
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
        // Shallow aqua reef glow around the square city island
        ctx.fill(isoQuad(gx0: -2.05, gy0: -2.05, gx1: 12.05, gy1: 12.05, yOffset: 24), with: .color(Color(hex: "#A8F0FC").opacity(0.5)))

        // 3D Extruded Square Stone Seawall Cliff Sides (Left-front & Right-front)
        let wallDepth: CGFloat = 34
        let pLeft  = RichmanMapLayout.isoPoint(gx: -1.7, gy: 11.7)
        let pBot   = RichmanMapLayout.isoPoint(gx: 11.7, gy: 11.7)
        let pRight = RichmanMapLayout.isoPoint(gx: 11.7, gy: -1.7)

        var leftCliff = Path()
        leftCliff.move(to: pLeft)
        leftCliff.addLine(to: pBot)
        leftCliff.addLine(to: CGPoint(x: pBot.x, y: pBot.y + wallDepth))
        leftCliff.addLine(to: CGPoint(x: pLeft.x, y: pLeft.y + wallDepth))
        leftCliff.closeSubpath()
        ctx.fill(leftCliff, with: .color(Color(hex: "#C59763")))
        ctx.stroke(leftCliff, with: .color(CartoonPalette.ink), lineWidth: 3.5)

        var rightCliff = Path()
        rightCliff.move(to: pBot)
        rightCliff.addLine(to: pRight)
        rightCliff.addLine(to: CGPoint(x: pRight.x, y: pRight.y + wallDepth))
        rightCliff.addLine(to: CGPoint(x: pBot.x, y: pBot.y + wallDepth))
        rightCliff.closeSubpath()
        ctx.fill(rightCliff, with: .color(Color(hex: "#9E7447")))
        ctx.stroke(rightCliff, with: .color(CartoonPalette.ink), lineWidth: 3.5)

        // Warm Cream Stone Seawall Boardwalk Deck
        let deck = isoQuad(gx0: -1.7, gy0: -1.7, gx1: 11.7, gy1: 11.7)
        ctx.fill(deck, with: .color(Color(hex: "#F5E6C4")))
        ctx.stroke(deck, with: .color(CartoonPalette.ink), lineWidth: 4.5)

        // Lush Sunny Emerald Isometric Grass City Base
        let turf = isoQuad(gx0: -1.5, gy0: -1.5, gx1: 11.5, gy1: 11.5)
        ctx.fill(
            turf,
            with: .radialGradient(
                Gradient(colors: [Color(hex: "#C4F29B"), Color(hex: "#8AD773"), Color(hex: "#67BE5D")]),
                center: RichmanMapLayout.islandCenter,
                startRadius: 80,
                endRadius: 980
            )
        )
        ctx.stroke(turf, with: .color(Color(hex: "#468944")), lineWidth: 4)

        // Crisp dark-gray city sidewalk apron directly under the 10x10 road loop
        let roadOuter = isoQuad(gx0: -0.58, gy0: -0.58, gx1: 10.58, gy1: 10.58)
        ctx.fill(roadOuter, with: .color(Color(hex: "#6C7888")))
        ctx.stroke(roadOuter, with: .color(CartoonPalette.ink), lineWidth: 3)
    }

    private func drawCentralSquarePark(ctx: inout GraphicsContext) {
        // Lush inner 9x9 square town park courtyard
        let innerPark = isoQuad(gx0: 0.62, gy0: 0.62, gx1: 9.38, gy1: 9.38)
        ctx.fill(
            innerPark,
            with: .linearGradient(
                Gradient(colors: [Color(hex: "#C5F59D"), Color(hex: "#8DDB76")]),
                startPoint: RichmanMapLayout.isoPoint(gx: 0.62, gy: 0.62),
                endPoint: RichmanMapLayout.isoPoint(gx: 9.38, gy: 9.38)
            )
        )
        ctx.stroke(innerPark, with: .color(Color(hex: "#F3E2A9")), lineWidth: 7)
        ctx.stroke(innerPark, with: .color(Color(hex: "#4A8746")), lineWidth: 2.5)

        // Subtle sunlit isometric grass checkerboard stripes inside the park
        var gridLines = Path()
        for g in 2...8 {
            let gf = CGFloat(g)
            gridLines.move(to: RichmanMapLayout.isoPoint(gx: gf, gy: 0.9))
            gridLines.addLine(to: RichmanMapLayout.isoPoint(gx: gf, gy: 9.1))
            gridLines.move(to: RichmanMapLayout.isoPoint(gx: 0.9, gy: gf))
            gridLines.addLine(to: RichmanMapLayout.isoPoint(gx: 9.1, gy: gf))
        }
        ctx.stroke(gridLines, with: .color(.white.opacity(0.22)), lineWidth: 2)

        // Isometric Cross Stone Walkways (+) leading to the Central Fountain Plaza
        let walkA = isoQuad(gx0: 4.55, gy0: 0.72, gx1: 5.45, gy1: 9.28)
        let walkB = isoQuad(gx0: 0.72, gy0: 4.55, gx1: 9.28, gy1: 5.45)
        ctx.fill(walkA, with: .color(Color(hex: "#F7ECCF")))
        ctx.fill(walkB, with: .color(Color(hex: "#F7ECCF")))
        ctx.stroke(walkA, with: .color(Color(hex: "#C4A472")), lineWidth: 2)
        ctx.stroke(walkB, with: .color(Color(hex: "#C4A472")), lineWidth: 2)

        // Central Square Marble Fountain Plaza
        let plaza = isoQuad(gx0: 3.85, gy0: 3.85, gx1: 6.15, gy1: 6.15)
        ctx.fill(plaza, with: .color(Color(hex: "#FFF8E4")))
        ctx.stroke(plaza, with: .color(Color(hex: "#D7A95A")), lineWidth: 5)
        ctx.stroke(plaza, with: .color(CartoonPalette.ink.opacity(0.6)), lineWidth: 2)

        // Shimmering Isometric Koi Pond in the South-West Park Quadrant + Red Arched Bridge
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
        ctx.stroke(pond, with: .color(CartoonPalette.ink.opacity(0.5)), lineWidth: 2)

        // Classic Richman Red Arched Footbridge spanning the pond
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
                VStack(spacing: 0) {
                    Text("🎡").font(.system(size: 62)).shadow(color: .black.opacity(0.24), radius: 3, y: 5)
                }
            case "tower":
                VStack(spacing: 0) {
                    Text("🗼").font(.system(size: 64)).shadow(color: .black.opacity(0.24), radius: 3, y: 5)
                }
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

// MARK: - 2:1 Isometric Square Road Tile (Richman 4 Fun HD Beveled Stone Square)

public struct RichmanRoadTileView: View {
    let tile: BoardTile
    let plotSide: Int
    let ownership: PropertyOwnership?
    let ownerPersona: AIPersona?
    let hasRoadblock: Bool
    let hasBomb: Bool
    let spirit: TownSpiritKind?
    let isCurrentTile: Bool
    let language: AppLanguage

    private let w: CGFloat = 142
    private let h: CGFloat = 71
    private let slab: CGFloat = 10

    public var body: some View {
        ZStack {
            // 1. 3D Extruded Square Slab Thickness (Left-Front & Right-Front Bevels)
            Canvas { ctx, size in
                let cx = size.width / 2
                let topY: CGFloat = 8
                let top   = CGPoint(x: cx,         y: topY)
                let right = CGPoint(x: cx + w / 2, y: topY + h / 2)
                let bot   = CGPoint(x: cx,         y: topY + h)
                let left  = CGPoint(x: cx - w / 2, y: topY + h / 2)

                // Left-front thickness
                var leftFace = Path()
                leftFace.move(to: left)
                leftFace.addLine(to: bot)
                leftFace.addLine(to: CGPoint(x: bot.x, y: bot.y + slab))
                leftFace.addLine(to: CGPoint(x: left.x, y: left.y + slab))
                leftFace.closeSubpath()
                ctx.fill(leftFace, with: .color(Color(hex: "#6D7B8E")))
                ctx.stroke(leftFace, with: .color(CartoonPalette.ink), lineWidth: 1.6)

                // Right-front thickness
                var rightFace = Path()
                rightFace.move(to: bot)
                rightFace.addLine(to: right)
                rightFace.addLine(to: CGPoint(x: right.x, y: right.y + slab))
                rightFace.addLine(to: CGPoint(x: bot.x, y: bot.y + slab))
                rightFace.closeSubpath()
                ctx.fill(rightFace, with: .color(Color(hex: "#505C6D")))
                ctx.stroke(rightFace, with: .color(CartoonPalette.ink), lineWidth: 1.6)

                // Top Square Stone Diamond Face
                var topFace = Path()
                topFace.move(to: top)
                topFace.addLine(to: right)
                topFace.addLine(to: bot)
                topFace.addLine(to: left)
                topFace.closeSubpath()
                ctx.fill(topFace, with: .color(roadTopColor))
                ctx.stroke(topFace, with: .color(isCurrentTile ? CartoonPalette.sunny : CartoonPalette.ink), lineWidth: isCurrentTile ? 4 : 2.2)

                // Inner crisp bevel diamond
                let inset: CGFloat = 8
                var inner = Path()
                inner.move(to: CGPoint(x: top.x, y: top.y + inset * 0.5))
                inner.addLine(to: CGPoint(x: right.x - inset, y: right.y))
                inner.addLine(to: CGPoint(x: bot.x, y: bot.y - inset * 0.5))
                inner.addLine(to: CGPoint(x: left.x + inset, y: left.y))
                inner.closeSubpath()
                ctx.stroke(inner, with: .color(.white.opacity(0.55)), lineWidth: 1.5)

                // District Color Strip along the road edge touching its square land plot!
                if let g = tile.colorGroup {
                    var edge = Path()
                    switch plotSide {
                    case 0: edge.move(to: left); edge.addLine(to: bot)
                    case 1: edge.move(to: left); edge.addLine(to: top)
                    case 2: edge.move(to: top);  edge.addLine(to: right)
                    default: edge.move(to: right); edge.addLine(to: bot)
                    }
                    ctx.stroke(edge, with: .color(Color(hex: g.hexColor)), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                }
            }
            .frame(width: w + 8, height: h + slab + 16)

            // 2. Center Medallion / Label printed directly on the isometric square road tile
            centerTileLabel
                .offset(y: -4)

            // 3. Floating Roaming Spirit / Time Bomb / Roadblock right on top of the road square!
            if let spirit {
                Text(spirit.emoji)
                    .font(.system(size: 26))
                    .padding(4)
                    .background(Circle().fill(.white.opacity(0.96)))
                    .overlay(Circle().stroke(Color(hex: spirit.accentHex), lineWidth: 2.5))
                    .shadow(color: Color(hex: spirit.accentHex).opacity(0.45), radius: 5, y: 2)
                    .offset(y: -30)
            } else if hasBomb {
                Text("💣")
                    .font(.system(size: 24))
                    .padding(4)
                    .background(Circle().fill(Color(hex: "#FEE2E2")))
                    .overlay(Circle().stroke(CartoonPalette.coral, lineWidth: 2.2))
                    .offset(y: -26)
            } else if hasRoadblock {
                Text("🚧")
                    .font(.system(size: 24))
                    .padding(4)
                    .background(Circle().fill(.white))
                    .overlay(Circle().stroke(CartoonPalette.ink, lineWidth: 2))
                    .offset(y: -26)
            }
        }
    }

    @ViewBuilder
    private var centerTileLabel: some View {
        let shortName = BoardDefinition.displayShortName(for: tile, mode: .richmanFunHD, lang: language)
        let emoji = BoardDefinition.displayEmoji(for: tile, mode: .richmanFunHD)

        if let medColor = specialMedallionColor {
            // Glossy Richman 4 Fun HD colored oval medallion embedded on the slate square tile!
            HStack(spacing: 3) {
                Text(emoji).font(.system(size: 14))
                Text(shortName)
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
            .padding(.horizontal, 9).padding(.vertical, 4)
            .background(Capsule().fill(medColor))
            .overlay(Capsule().stroke(.white.opacity(0.85), lineWidth: 1.5))
            .overlay(Capsule().stroke(CartoonPalette.ink, lineWidth: 1.4))
            .shadow(color: .black.opacity(0.22), radius: 2, y: 2)
        } else {
            VStack(spacing: 0) {
                HStack(spacing: 2) {
                    Text(emoji).font(.system(size: 13))
                    Text(shortName)
                        .font(.system(size: 9.5, weight: .black, design: .rounded))
                        .foregroundStyle(CartoonPalette.ink)
                        .lineLimit(1)
                }
                if tile.price > 0 {
                    Text("$\(tile.price)")
                        .font(.system(size: 8.5, weight: .black, design: .rounded))
                        .foregroundStyle(ownerPersona != nil ? Color(hex: ownerPersona!.accentHex) : Color(hex: "#4A5568"))
                } else if tile.taxAmount > 0 {
                    Text("-$\(tile.taxAmount)")
                        .font(.system(size: 8.5, weight: .black, design: .rounded))
                        .foregroundStyle(CartoonPalette.coral)
                }
            }
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(Capsule().fill(.white.opacity(0.82)))
        }
    }

    private var specialMedallionColor: Color? {
        if let ov = BoardDefinition.richmanOverlay(for: tile.id) {
            switch ov {
            case .cardShop:       return Color(hex: "#2563EB") // Royal blue Card Shop
            case .arcadeMiniGame: return Color(hex: "#DB2777") // Vivid pink Arcade
            case .townBank:       return Color(hex: "#D97706") // Golden Bank
            }
        }
        switch tile.kind {
        case .go:          return Color(hex: "#E11D48")
        case .jail:        return Color(hex: "#0284C7")
        case .freeParking: return Color(hex: "#10B981")
        case .goToJail:    return Color(hex: "#DC2626")
        case .chance, .treasure: return Color(hex: "#7C3AED") // Classic purple NEWS / Fate medallion!
        default:           return nil
        }
    }

    private var roadTopColor: Color {
        if ownership?.isMortgaged == true { return Color(hex: "#CBD5E1") }
        switch tile.kind {
        case .go:          return Color(hex: "#FFE082")
        case .jail:        return Color(hex: "#C5E8FF")
        case .freeParking: return Color(hex: "#B9F6CA")
        case .goToJail:    return Color(hex: "#FFCDD2")
        default:           return Color(hex: "#C9D4E2") // Authentic Richman slate-stone road square!
        }
    }
}

// MARK: - 2:1 Isometric Square Land Plot & Growing 3D Isometric Buildings

public struct RichmanIsometricPlotView: View {
    let tile: BoardTile
    let ownership: PropertyOwnership?
    let ownerPersona: AIPersona?
    let language: AppLanguage

    private let w: CGFloat = 140
    private let h: CGFloat = 70

    public var body: some View {
        ZStack(alignment: .center) {
            // 1. TRUE 2:1 ISOMETRIC SQUARE LAND PAD (Flush concrete/grass parcel with colored fence frame!)
            squareLandPad

            // 2. 3D Isometric Structure rising directly off the center of the square land pad!
            Group {
                if let ov = BoardDefinition.richmanOverlay(for: tile.id) {
                    specialSquarePavilion(overlay: ov)
                } else if tile.kind == .go {
                    specialSquareLandmark(emoji: "🚩", label: language == .zh ? "起点" : "START", roof: Color(hex: "#F43F5E"), wall: Color(hex: "#FFF4D6"))
                } else if tile.kind == .jail {
                    specialSquareLandmark(emoji: "🏥", label: language == .zh ? "小镇诊所" : "Clinic", roof: Color(hex: "#38BDF8"), wall: Color(hex: "#FFFFFF"))
                } else if tile.kind == .freeParking {
                    specialSquareLandmark(emoji: "⛲️", label: language == .zh ? "喷泉广场" : "Park", roof: Color(hex: "#2BB88E"), wall: Color(hex: "#F0FDF4"))
                } else if tile.kind == .goToJail {
                    specialSquareLandmark(emoji: "🚓", label: language == .zh ? "巡逻站" : "Patrol", roof: Color(hex: "#EF4444"), wall: Color(hex: "#EFF6FF"))
                } else if tile.isOwnable {
                    ownableSquareStructure
                }
            }
            .offset(y: -18)
        }
        .frame(width: 146, height: 120)
    }

    private var squareLandPad: some View {
        let ownerColor = ownerPersona.map { Color(hex: $0.accentHex) }
        let groupColor = tile.colorGroup.map { Color(hex: $0.hexColor) } ?? Color(hex: "#60A5FA")
        let isSpecial = !tile.isOwnable || BoardDefinition.richmanOverlay(for: tile.id) != nil

        return ZStack {
            // Subtle extruded square pad base thickness
            IsoDiamondShape()
                .fill(Color(hex: "#7F8C8D"))
                .frame(width: w, height: h)
                .offset(y: 6)

            // Main square pad surface (pale concrete when owned/special, bright manicured grass when unowned!)
            IsoDiamondShape()
                .fill(
                    isSpecial
                        ? Color(hex: "#F8F3E4")
                        : (ownership != nil ? Color(hex: "#F3F5F8") : Color(hex: "#DDF6B6"))
                )
                .frame(width: w, height: h)
                .overlay(
                    IsoDiamondShape()
                        .stroke(
                            ownerColor ?? (isSpecial ? Color(hex: "#C59E62") : groupColor),
                            lineWidth: ownerColor != nil ? 6.5 : 3.2
                        )
                )
                .overlay(
                    IsoDiamondShape()
                        .stroke(CartoonPalette.ink, lineWidth: 2)
                )
        }
        .opacity(ownership?.isMortgaged == true ? 0.62 : 1.0)
    }

    @ViewBuilder
    private var ownableSquareStructure: some View {
        let roofColor = tile.colorGroup.map { Color(hex: $0.hexColor) } ?? Color(hex: "#60A5FA")
        let ownerColor = ownerPersona.map { Color(hex: $0.accentHex) } ?? roofColor

        if let prop = ownership {
            let level = prop.houses
            if level == 0 {
                // Owned empty square land plot with waving owner flag + character badge!
                VStack(spacing: 1) {
                    HStack(spacing: 2) {
                        Text("🚩").font(.system(size: 20))
                        if let persona = ownerPersona {
                            CartoonAvatarView(persona: persona, size: 24, ringColor: ownerColor, showShadow: false)
                        }
                    }
                    Text(language == .zh ? "已购空地" : "OWNED")
                        .font(.system(size: 8.5, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6).padding(.vertical, 1.5)
                        .background(Capsule().fill(ownerColor))
                        .overlay(Capsule().stroke(CartoonPalette.ink, lineWidth: 1.2))
                }
                .offset(y: 6)
            } else {
                // True 3D Isometric Square Cube/Tower rising directly off the square plot!
                Iso3DBuildingView(
                    level: level,
                    roofColor: roofColor,
                    ownerColor: ownerColor,
                    landmarkEmoji: level >= 5 ? (prop.landmark?.emoji ?? "🏨") : nil
                )
            }
        } else {
            // Unowned Square Plot with crisp FOR-SALE price post!
            VStack(spacing: 0) {
                Text("$\(tile.price)")
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundStyle(CartoonPalette.ink)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color(hex: "#FFF8D6")))
                    .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).stroke(CartoonPalette.ink, lineWidth: 1.8))
                    .shadow(color: .black.opacity(0.18), radius: 2, y: 2)
                Rectangle()
                    .fill(Color(hex: "#8D5A36"))
                    .frame(width: 4, height: 11)
            }
            .offset(y: 10)
        }
    }

    private func specialSquarePavilion(overlay: RichmanTileOverlay) -> some View {
        switch overlay {
        case .cardShop:
            return specialSquareLandmark(emoji: "🏪", label: language == .zh ? "卡片屋" : "Shop", roof: Color(hex: "#2563EB"), wall: Color(hex: "#FFFBEB"))
        case .arcadeMiniGame:
            return specialSquareLandmark(emoji: "🕹️", label: language == .zh ? "游乐场" : "Arcade", roof: Color(hex: "#EC4899"), wall: Color(hex: "#FDF2F8"))
        case .townBank:
            return specialSquareLandmark(emoji: "🏦", label: language == .zh ? "大银行" : "Bank", roof: Color(hex: "#F59E0B"), wall: Color(hex: "#EFF6FF"))
        }
    }

    private func specialSquareLandmark(emoji: String, label: String, roof: Color, wall: Color) -> some View {
        ZStack(alignment: .bottom) {
            Iso3DBuildingView(level: 2, roofColor: roof, ownerColor: roof, landmarkEmoji: emoji, wallTint: wall)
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

// MARK: - True 3D Isometric Extruded Square Building (Lv.1 Cottage -> Lv.5 Skyscraper Landmark)

public struct Iso3DBuildingView: View {
    let level: Int
    let roofColor: Color
    let ownerColor: Color
    let landmarkEmoji: String?
    var wallTint: Color = Color(hex: "#FFFDF6")

    public var body: some View {
        let clamped = max(1, min(5, level))
        let rx: CGFloat = clamped >= 5 ? 35 : (clamped >= 3 ? 31 : 27)
        let ry: CGFloat = rx * 0.5
        let wallH: CGFloat = CGFloat(12 + clamped * 7 + (clamped >= 5 ? 4 : 0))
        let pitchH: CGFloat = clamped <= 2 ? 14 : (clamped >= 5 ? 12 : 6)
        let totalH: CGFloat = wallH + ry * 2 + pitchH + 14

        return ZStack(alignment: .top) {
            Canvas { ctx, size in
                let cx = size.width / 2
                let baseY = size.height - 6
                // Bottom diamond vertices of the 3D square footprint
                let bBot   = CGPoint(x: cx,      y: baseY)
                let bLeft  = CGPoint(x: cx - rx, y: baseY - ry)
                let bRight = CGPoint(x: cx + rx, y: baseY - ry)

                // Top diamond vertices of the walls
                let tBot   = CGPoint(x: cx,      y: baseY - wallH)
                let tLeft  = CGPoint(x: cx - rx, y: baseY - ry - wallH)
                let tRight = CGPoint(x: cx + rx, y: baseY - ry - wallH)
                let tTop   = CGPoint(x: cx,      y: baseY - ry * 2 - wallH)

                // Soft isometric ground shadow
                var shadow = Path()
                shadow.move(to: CGPoint(x: bLeft.x - 4, y: bLeft.y + 2))
                shadow.addLine(to: CGPoint(x: bBot.x, y: bBot.y + 4))
                shadow.addLine(to: CGPoint(x: bRight.x + 5, y: bRight.y + 2))
                shadow.addLine(to: CGPoint(x: cx, y: baseY - ry * 2))
                shadow.closeSubpath()
                ctx.fill(shadow, with: .color(.black.opacity(0.2)))

                // Left sunlit 3D facade
                var leftWall = Path()
                leftWall.move(to: bLeft); leftWall.addLine(to: bBot); leftWall.addLine(to: tBot); leftWall.addLine(to: tLeft); leftWall.closeSubpath()
                ctx.fill(leftWall, with: .color(clamped >= 4 ? Color(hex: "#E6F4FF") : wallTint))
                ctx.stroke(leftWall, with: .color(CartoonPalette.ink), lineWidth: 1.8)

                // Right shaded 3D facade
                var rightWall = Path()
                rightWall.move(to: bBot); rightWall.addLine(to: bRight); rightWall.addLine(to: tRight); rightWall.addLine(to: tBot); rightWall.closeSubpath()
                ctx.fill(rightWall, with: .color(clamped >= 4 ? Color(hex: "#BFDBFE") : Color(hex: "#EADBC6")))
                ctx.stroke(rightWall, with: .color(CartoonPalette.ink), lineWidth: 1.8)

                // Isometric perspective windows on both walls!
                let floors = min(4, clamped)
                for f in 0..<floors {
                    let frac = (CGFloat(f) + 0.52) / CGFloat(floors + 0)
                    let wy = baseY - wallH * frac + 2
                    for col in [0.30, 0.70] as [CGFloat] {
                        // Left wall window quad
                        let lx = bLeft.x + (bBot.x - bLeft.x) * col
                        let ly = wy - ry * (1 - col)
                        var lw = Path()
                        lw.move(to: CGPoint(x: lx - 4, y: ly - 5))
                        lw.addLine(to: CGPoint(x: lx + 4, y: ly - 1))
                        lw.addLine(to: CGPoint(x: lx + 4, y: ly + 5))
                        lw.addLine(to: CGPoint(x: lx - 4, y: ly + 1))
                        lw.closeSubpath()
                        ctx.fill(lw, with: .color(clamped >= 5 ? Color(hex: "#FDE047") : Color(hex: "#58C4F6")))
                        ctx.stroke(lw, with: .color(CartoonPalette.ink), lineWidth: 0.9)

                        // Right wall window quad
                        let rxp = bBot.x + (bRight.x - bBot.x) * col
                        let ryp = wy - ry * col
                        var rw = Path()
                        rw.move(to: CGPoint(x: rxp - 4, y: ryp - 1))
                        rw.addLine(to: CGPoint(x: rxp + 4, y: ryp - 5))
                        rw.addLine(to: CGPoint(x: rxp + 4, y: ryp + 1))
                        rw.addLine(to: CGPoint(x: rxp - 4, y: ryp + 5))
                        rw.closeSubpath()
                        ctx.fill(rw, with: .color(clamped >= 5 ? Color(hex: "#FACC15") : Color(hex: "#38BDF8")))
                        ctx.stroke(rw, with: .color(CartoonPalette.ink), lineWidth: 0.9)
                    }
                }

                // 3D Isometric Roof (Pitched Pyramid for Lv.1-2, Flat Colored Roof + Parapet for Lv.3-4, Golden Spire Crown for Lv.5!)
                if clamped <= 2 || clamped >= 5 {
                    let peak = CGPoint(x: cx, y: tTop.y + ry - pitchH)
                    var leftRoof = Path()
                    leftRoof.move(to: tLeft); leftRoof.addLine(to: tBot); leftRoof.addLine(to: peak); leftRoof.closeSubpath()
                    ctx.fill(leftRoof, with: .color(clamped >= 5 ? Color(hex: "#FBBF24") : roofColor))
                    ctx.stroke(leftRoof, with: .color(CartoonPalette.ink), lineWidth: 1.8)

                    var rightRoof = Path()
                    rightRoof.move(to: tBot); rightRoof.addLine(to: tRight); rightRoof.addLine(to: peak); rightRoof.closeSubpath()
                    ctx.fill(rightRoof, with: .color(clamped >= 5 ? Color(hex: "#D97706") : roofColor.opacity(0.82)))
                    ctx.stroke(rightRoof, with: .color(CartoonPalette.ink), lineWidth: 1.8)
                } else {
                    var flatRoof = Path()
                    flatRoof.move(to: tTop); flatRoof.addLine(to: tRight); flatRoof.addLine(to: tBot); flatRoof.addLine(to: tLeft); flatRoof.closeSubpath()
                    ctx.fill(flatRoof, with: .color(roofColor))
                    ctx.stroke(flatRoof, with: .color(CartoonPalette.ink), lineWidth: 1.8)
                }
            }
            .frame(width: rx * 2 + 16, height: totalH)

            if let em = landmarkEmoji {
                Text(em)
                    .font(.system(size: 20))
                    .padding(3)
                    .background(Circle().fill(.white.opacity(0.95)))
                    .overlay(Circle().stroke(ownerColor, lineWidth: 2))
                    .shadow(color: .black.opacity(0.22), radius: 2, y: 2)
                    .offset(y: -8)
            }
        }
    }
}
