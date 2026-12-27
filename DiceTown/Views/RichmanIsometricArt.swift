import SwiftUI

// MARK: - 2.5D Isometric Island Terrain, Ocean, Central Lake, Winding Avenue & Scenery

public struct RichmanIslandBackdropView: View {
    public init() {}

    public var body: some View {
        ZStack {
            // 1. Sparkling Turquoise Candy Bay Ocean + Island Shoreline + Winding Avenue
            Canvas { ctx, size in
                drawOceanAndWaves(ctx: &ctx, size: size)
                drawIslandLandmass(ctx: &ctx)
                drawCentralParkLake(ctx: &ctx)
                drawWindingRoad(ctx: &ctx)
            }
            .frame(width: RichmanMapLayout.canvasWidth, height: RichmanMapLayout.canvasHeight)

            // 2. Central Park Town Monument & Fountain Plaza
            centralTownMonument
                .position(x: 1105, y: 745)

            // 3. Decorative Trees, Sailboats & Flower Beds
            ForEach(RichmanMapLayout.sceneryProps) { prop in
                sceneryPropView(prop)
                    .position(prop.position)
            }
        }
        .frame(width: RichmanMapLayout.canvasWidth, height: RichmanMapLayout.canvasHeight)
    }

    private func drawOceanAndWaves(ctx: inout GraphicsContext, size: CGSize) {
        let oceanRect = CGRect(origin: .zero, size: size)
        ctx.fill(
            Path(oceanRect),
            with: .linearGradient(
                Gradient(colors: [Color(hex: "#7AD7F0"), Color(hex: "#52C1E8"), Color(hex: "#3AA8DC")]),
                startPoint: .zero,
                endPoint: CGPoint(x: size.width, y: size.height)
            )
        )

        // Subtle cartoon wave ripples
        var wavePath = Path()
        for row in stride(from: 80.0, to: 1500.0, by: 140.0) {
            for col in stride(from: 60.0 + (Int(row) % 280 == 0 ? 70 : 0), to: 2120.0, by: 260.0) {
                wavePath.move(to: CGPoint(x: col, y: row))
                wavePath.addQuadCurve(to: CGPoint(x: col + 36, y: row), control: CGPoint(x: col + 18, y: row - 10))
                wavePath.addQuadCurve(to: CGPoint(x: col + 72, y: row), control: CGPoint(x: col + 54, y: row + 10))
            }
        }
        ctx.stroke(wavePath, with: .color(.white.opacity(0.32)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
    }

    private func drawIslandLandmass(ctx: inout GraphicsContext) {
        let roadPts = RichmanMapLayout.nodes.map(\.road)
        let c = RichmanMapLayout.islandCenter

        func scaledPolygon(_ factorX: CGFloat, _ factorY: CGFloat, yOffset: CGFloat = 0) -> Path {
            var p = Path()
            let pts = roadPts.map { pt in
                CGPoint(x: c.x + (pt.x - c.x) * factorX, y: c.y + (pt.y - c.y) * factorY + yOffset)
            }
            guard let first = pts.first else { return p }
            p.move(to: first)
            for i in 1..<pts.count {
                let prev = pts[i - 1]
                let cur = pts[i]
                let mid = CGPoint(x: (prev.x + cur.x) * 0.5, y: (prev.y + cur.y) * 0.5)
                p.addQuadCurve(to: mid, control: prev)
            }
            p.closeSubpath()
            return p
        }

        // Shallow turquoise reef glow
        ctx.fill(scaledPolygon(1.22, 1.24, yOffset: 16), with: .color(Color(hex: "#9EEAF7").opacity(0.55)))
        // Warm sandy beach & 3D cliff underside
        ctx.fill(scaledPolygon(1.16, 1.18, yOffset: 26), with: .color(Color(hex: "#D69E5C")))
        let beachPath = scaledPolygon(1.15, 1.17, yOffset: 4)
        ctx.fill(beachPath, with: .color(Color(hex: "#FFE7A8")))
        ctx.stroke(beachPath, with: .color(CartoonPalette.ink.opacity(0.6)), lineWidth: 5)

        // Lush vibrant emerald island grass
        let grassPath = scaledPolygon(1.10, 1.12, yOffset: 0)
        ctx.fill(
            grassPath,
            with: .radialGradient(
                Gradient(colors: [Color(hex: "#C5F29E"), Color(hex: "#8EDB78"), Color(hex: "#6BC463")]),
                center: c,
                startRadius: 80,
                endRadius: 960
            )
        )
        ctx.stroke(grassPath, with: .color(Color(hex: "#468944")), lineWidth: 5)

        // Lighter inner park meadow lawn
        let meadowRect = CGRect(x: 680, y: 500, width: 850, height: 495)
        let meadowPath = Path(roundedRect: meadowRect, cornerRadius: 210)
        ctx.fill(meadowPath, with: .color(Color(hex: "#D9F7B4").opacity(0.75)))
        ctx.stroke(meadowPath, with: .color(Color(hex: "#F4E1A1")), lineWidth: 10)
    }

    private func drawCentralParkLake(ctx: inout GraphicsContext) {
        // Shimmering heart-oval pond in the center of the town park
        let lakeRect = CGRect(x: 910, y: 635, width: 390, height: 225)
        let lakePath = Path(ellipseIn: lakeRect)
        ctx.fill(lakePath, with: .linearGradient(Gradient(colors: [Color(hex: "#80E2FF"), Color(hex: "#44BCE8")]), startPoint: CGPoint(x: 910, y: 635), endPoint: CGPoint(x: 1300, y: 860)))
        ctx.stroke(lakePath, with: .color(Color(hex: "#FFF3C4")), lineWidth: 8)
        ctx.stroke(lakePath, with: .color(CartoonPalette.ink.opacity(0.45)), lineWidth: 3)

        // Wooden arched footbridge over the west end of the lake
        let bridgeRect = CGRect(x: 965, y: 720, width: 92, height: 44)
        let bridgePath = Path(roundedRect: bridgeRect, cornerRadius: 10)
        ctx.fill(bridgePath, with: .color(Color(hex: "#C9854C")))
        ctx.stroke(bridgePath, with: .color(CartoonPalette.ink), lineWidth: 3)
    }

    private func drawWindingRoad(ctx: inout GraphicsContext) {
        let pts = RichmanMapLayout.nodes.map(\.road)
        guard let first = pts.first else { return }

        var roadPath = Path()
        roadPath.move(to: first)
        for i in 1...pts.count {
            let cur = pts[i % pts.count]
            roadPath.addLine(to: cur)
        }
        roadPath.closeSubpath()

        // Road curb shadow + warm cream-gray cartoon cobblestone boulevard + dashed lane line
        ctx.stroke(roadPath, with: .color(CartoonPalette.ink), style: StrokeStyle(lineWidth: 66, lineCap: .round, lineJoin: .round))
        ctx.stroke(roadPath, with: .color(Color(hex: "#FFF4D9")), style: StrokeStyle(lineWidth: 58, lineCap: .round, lineJoin: .round))
        ctx.stroke(roadPath, with: .color(Color(hex: "#EED6A5")), style: StrokeStyle(lineWidth: 46, lineCap: .round, lineJoin: .round))
        ctx.stroke(roadPath, with: .color(.white.opacity(0.75)), style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [14, 16]))
    }

    private var centralTownMonument: some View {
        VStack(spacing: 3) {
            ZStack {
                Circle()
                    .fill(Color(hex: "#FFF9E2"))
                    .frame(width: 96, height: 96)
                    .overlay(Circle().stroke(CartoonPalette.ink, lineWidth: 3))
                    .shadow(color: CartoonPalette.ink.opacity(0.25), radius: 5, y: 4)
                VStack(spacing: 1) {
                    Text("⛲️").font(.system(size: 38))
                    Text("4 FUN")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundStyle(CartoonPalette.coral)
                }
            }
        }
    }

    @ViewBuilder
    private func sceneryPropView(_ prop: RichmanSceneryProp) -> some View {
        Group {
            switch prop.kind {
            case "boat":
                Text("⛵️").font(.system(size: 36)).shadow(color: .black.opacity(0.18), radius: 2, y: 3)
            case "sakura":
                ZStack {
                    Ellipse().fill(.black.opacity(0.14)).frame(width: 44, height: 16).offset(y: 20)
                    Text("🌸").font(.system(size: 20)).offset(x: -10, y: -14)
                    Text("🌳").font(.system(size: 40))
                    Text("🌸").font(.system(size: 16)).offset(x: 12, y: -6)
                }
            case "pine":
                ZStack {
                    Ellipse().fill(.black.opacity(0.16)).frame(width: 42, height: 14).offset(y: 22)
                    Text("🌲").font(.system(size: 44))
                }
            case "palm":
                ZStack {
                    Ellipse().fill(.black.opacity(0.14)).frame(width: 42, height: 14).offset(y: 22)
                    Text("🌴").font(.system(size: 44))
                }
            default:
                Text("🌷🌼").font(.system(size: 20))
            }
        }
        .scaleEffect(prop.scale)
        .allowsHitTesting(false)
    }
}

// MARK: - 2.5D Isometric Road Stepping Stone Node

public struct RichmanRoadTileView: View {
    let tile: BoardTile
    let ownership: PropertyOwnership?
    let ownerPersona: AIPersona?
    let hasRoadblock: Bool
    let hasBomb: Bool
    let spirit: TownSpiritKind?
    let isCurrentTile: Bool
    let language: AppLanguage

    public var body: some View {
        ZStack {
            // 2.5D rounded bevel road pad
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(CartoonPalette.ink)
                .frame(width: 64, height: 48)
                .offset(y: 4)

            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(padFillColor)
                .frame(width: 64, height: 48)
                .overlay(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .stroke(isCurrentTile ? CartoonPalette.sunny : CartoonPalette.ink, lineWidth: isCurrentTile ? 3.5 : 2.2)
                )

            // District color header pill or special icon
            VStack(spacing: 1) {
                if let g = tile.colorGroup {
                    Capsule()
                        .fill(Color(hex: g.hexColor))
                        .frame(width: 44, height: 6)
                        .overlay(Capsule().stroke(CartoonPalette.ink.opacity(0.5), lineWidth: 0.7))
                }
                HStack(spacing: 2) {
                    Text(BoardDefinition.displayEmoji(for: tile, mode: .richmanFunHD))
                        .font(.system(size: 13))
                    Text(BoardDefinition.displayShortName(for: tile, mode: .richmanFunHD, lang: language))
                        .font(.system(size: 8.5, weight: .black, design: .rounded))
                        .foregroundStyle(CartoonPalette.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                }
                if tile.price > 0 {
                    Text("$\(tile.price)")
                        .font(.system(size: 8, weight: .heavy, design: .rounded))
                        .foregroundStyle(ownerPersona != nil ? Color(hex: ownerPersona!.accentHex) : CartoonPalette.inkSoft)
                } else if tile.taxAmount > 0 {
                    Text("-$\(tile.taxAmount)")
                        .font(.system(size: 8, weight: .black, design: .rounded))
                        .foregroundStyle(CartoonPalette.coral)
                }
            }
            .padding(.horizontal, 4)

            // Floating Roadblock / Bomb / Roaming Spirit right on top of the road stone!
            if let spirit {
                VStack(spacing: 0) {
                    Text(spirit.emoji)
                        .font(.system(size: 24))
                        .padding(3)
                        .background(Circle().fill(Color.white.opacity(0.95)))
                        .overlay(Circle().stroke(Color(hex: spirit.accentHex), lineWidth: 2.2))
                        .shadow(color: Color(hex: spirit.accentHex).opacity(0.45), radius: 4, y: 2)
                }
                .offset(y: -26)
            } else if hasBomb {
                Text("💣")
                    .font(.system(size: 22))
                    .padding(3)
                    .background(Circle().fill(Color(hex: "#FEE2E2")))
                    .overlay(Circle().stroke(CartoonPalette.coral, lineWidth: 2))
                    .offset(y: -20)
            } else if hasRoadblock {
                Text("🚧")
                    .font(.system(size: 22))
                    .padding(3)
                    .background(Circle().fill(.white))
                    .overlay(Circle().stroke(CartoonPalette.ink, lineWidth: 1.8))
                    .offset(y: -20)
            }
        }
    }

    private var padFillColor: Color {
        if ownership?.isMortgaged == true { return Color(hex: "#E7E1D7") }
        if let ov = BoardDefinition.richmanOverlay(for: tile.id) {
            switch ov {
            case .cardShop:       return Color(hex: "#FFE7AD")
            case .arcadeMiniGame: return Color(hex: "#FFD6EC")
            case .townBank:       return Color(hex: "#CBE6FF")
            }
        }
        switch tile.kind {
        case .go:          return Color(hex: "#FFE88A")
        case .jail:        return Color(hex: "#D6F0FF")
        case .freeParking: return Color(hex: "#CCF7D4")
        case .goToJail:    return Color(hex: "#FFD6DC")
        case .tax:         return Color(hex: "#FDE7A8")
        default:           return Color(hex: "#FFFDF6")
        }
    }
}

// MARK: - 2.5D Isometric Miniature Building Standing Beside Each Road Tile

public struct RichmanIsometricPlotView: View {
    let tile: BoardTile
    let ownership: PropertyOwnership?
    let ownerPersona: AIPersona?
    let language: AppLanguage

    public var body: some View {
        ZStack(alignment: .bottom) {
            if let ov = BoardDefinition.richmanOverlay(for: tile.id) {
                specialBuilding(overlay: ov)
            } else if tile.kind == .go {
                landmarkArch(emoji: "🚩", label: language == .zh ? "起点拱门" : "START", tint: Color(hex: "#FF6B5C"))
            } else if tile.kind == .jail {
                landmarkArch(emoji: "🏥", label: language == .zh ? "小镇诊所" : "Clinic", tint: Color(hex: "#38BDF8"))
            } else if tile.kind == .freeParking {
                landmarkArch(emoji: "⛲️", label: language == .zh ? "喷泉广场" : "Fountain", tint: Color(hex: "#2BB88E"))
            } else if tile.kind == .goToJail {
                landmarkArch(emoji: "🚓", label: language == .zh ? "巡逻岗亭" : "Patrol", tint: Color(hex: "#F43F5E"))
            } else if tile.isOwnable {
                ownablePlotBuilding
            }
        }
        .frame(width: 72, height: 74, alignment: .bottom)
    }

    @ViewBuilder
    private var ownablePlotBuilding: some View {
        let baseColor = tile.colorGroup.map { Color(hex: $0.hexColor) } ?? Color(hex: "#60A5FA")
        let ownerColor = ownerPersona.map { Color(hex: $0.accentHex) }

        if let prop = ownership {
            let level = prop.houses
            VStack(spacing: 0) {
                ZStack(alignment: .bottom) {
                    // Ground grassy plot shadow
                    Ellipse()
                        .fill(CartoonPalette.ink.opacity(0.2))
                        .frame(width: 58, height: 22)
                        .offset(y: 4)

                    // Colored owner lawn base
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill((ownerColor ?? baseColor).opacity(prop.isMortgaged ? 0.35 : 0.92))
                        .frame(width: 54, height: 18)
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(CartoonPalette.ink, lineWidth: 1.8))

                    if level == 0 {
                        // Owned empty fenced plot with cute owner flag!
                        HStack(spacing: 2) {
                            Text("⛳️").font(.system(size: 18))
                            if let persona = ownerPersona {
                                Text(persona.tokenEmoji).font(.system(size: 13))
                            }
                        }
                        .offset(y: -10)
                    } else if level >= 5 {
                        // Towering Lv.5 Commercial Landmark!
                        isometricTower(floors: 4, roofColor: baseColor, wallColor: Color(hex: "#FFF6DE"), isLandmark: true, landmarkEmoji: prop.landmark?.emoji ?? "🏨")
                            .offset(y: -8)
                    } else {
                        // Lv.1..4 multi-story cartoon 2.5D house/apartment/tower!
                        isometricTower(floors: level, roofColor: baseColor, wallColor: Color(hex: "#FFFDF5"), isLandmark: false, landmarkEmoji: nil)
                            .offset(y: -8)
                    }
                }
            }
            .opacity(prop.isMortgaged ? 0.65 : 1.0)
        } else {
            // Unowned For-Sale grassy lot with wooden price sign!
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(hex: "#DDF7B8"))
                    .frame(width: 48, height: 20)
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(baseColor, style: StrokeStyle(lineWidth: 2, dash: [4, 3])))

                VStack(spacing: 0) {
                    Text("$\(tile.price)")
                        .font(.system(size: 9, weight: .black, design: .rounded))
                        .foregroundStyle(CartoonPalette.ink)
                        .padding(.horizontal, 5).padding(.vertical, 2)
                        .background(RoundedRectangle(cornerRadius: 5).fill(Color(hex: "#FFF6D6")))
                        .overlay(RoundedRectangle(cornerRadius: 5).stroke(CartoonPalette.ink, lineWidth: 1.3))
                    Rectangle()
                        .fill(Color(hex: "#9A6238"))
                        .frame(width: 3, height: 8)
                }
                .offset(y: -6)
            }
        }
    }

    private func isometricTower(floors: Int, roofColor: Color, wallColor: Color, isLandmark: Bool, landmarkEmoji: String?) -> some View {
        let h = CGFloat(14 + floors * 10 + (isLandmark ? 6 : 0))
        let w = CGFloat(isLandmark ? 44 : 36)

        return VStack(spacing: -3) {
            if let em = landmarkEmoji {
                Text(em).font(.system(size: 16)).shadow(radius: 1)
            }
            // Pitched cartoon roof
            ZStack {
                Path { p in
                    p.move(to: CGPoint(x: w / 2, y: 0))
                    p.addLine(to: CGPoint(x: w + 6, y: 12))
                    p.addLine(to: CGPoint(x: -6, y: 12))
                    p.closeSubpath()
                }
                .fill(roofColor)
                .overlay(
                    Path { p in
                        p.move(to: CGPoint(x: w / 2, y: 0))
                        p.addLine(to: CGPoint(x: w + 6, y: 12))
                        p.addLine(to: CGPoint(x: -6, y: 12))
                        p.closeSubpath()
                    }
                    .stroke(CartoonPalette.ink, lineWidth: 1.8)
                )
            }
            .frame(width: w, height: 12)

            // Shaded 2.5D building body with windows
            ZStack {
                HStack(spacing: 0) {
                    Rectangle().fill(wallColor)
                    Rectangle().fill(wallColor.opacity(0.84))
                }
                .frame(width: w, height: h)
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(CartoonPalette.ink, lineWidth: 1.8))

                VStack(spacing: 4) {
                    ForEach(0..<min(4, floors), id: \.self) { _ in
                        HStack(spacing: 5) {
                            RoundedRectangle(cornerRadius: 1.5).fill(Color(hex: "#8CE0FF")).frame(width: 7, height: 6)
                                .overlay(RoundedRectangle(cornerRadius: 1.5).stroke(CartoonPalette.ink, lineWidth: 0.8))
                            RoundedRectangle(cornerRadius: 1.5).fill(Color(hex: "#8CE0FF")).frame(width: 7, height: 6)
                                .overlay(RoundedRectangle(cornerRadius: 1.5).stroke(CartoonPalette.ink, lineWidth: 0.8))
                        }
                    }
                }
            }
        }
    }

    private func specialBuilding(overlay: RichmanTileOverlay) -> some View {
        switch overlay {
        case .cardShop:
            return AnyView(landmarkArch(emoji: "🏪", label: language == .zh ? "卡片屋" : "Shop", tint: Color(hex: "#F59E0B")))
        case .arcadeMiniGame:
            return AnyView(landmarkArch(emoji: "🕹️", label: language == .zh ? "游乐场" : "Arcade", tint: Color(hex: "#EC4899")))
        case .townBank:
            return AnyView(landmarkArch(emoji: "🏦", label: language == .zh ? "大银行" : "Bank", tint: Color(hex: "#3B82F6")))
        }
    }

    private func landmarkArch(emoji: String, label: String, tint: Color) -> some View {
        VStack(spacing: 1) {
            Text(emoji)
                .font(.system(size: 26))
                .padding(5)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(tint.opacity(0.24))
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.white.opacity(0.95)))
                )
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(CartoonPalette.ink, lineWidth: 2))
                .shadow(color: CartoonPalette.ink.opacity(0.22), radius: 3, y: 3)

            Text(label)
                .font(.system(size: 8.5, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 6).padding(.vertical, 1.5)
                .background(Capsule().fill(tint))
                .overlay(Capsule().stroke(CartoonPalette.ink, lineWidth: 1.2))
        }
    }
}
