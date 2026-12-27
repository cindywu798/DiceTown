import SwiftUI

/// Full-screen 2.5D Isometric Richman 4 Fun HD Scene with smooth auto-follow camera,
/// free pan & pinch-to-zoom, roadside growing buildings, roaming spirits, and classic
/// Richman 4 Fun HD floating corner HUD (top-left glossy character plate, top-center news
/// ticker, bottom-left pop-up card pouch, and bottom-right iconic big GO dice stage).
public struct Richman4FunSceneView: View {
    @EnvironmentObject var engine: GameEngine
    @EnvironmentObject var orchestrator: AgentOrchestrator

    let onOpenTrade: () -> Void
    let onOpenStocks: () -> Void
    let onOpenBank: () -> Void
    let onOpenRules: () -> Void
    let onOpenCardPicker: (StrategyCardInstance) -> Void

    // Camera state
    @State private var cameraScale: CGFloat = 0.88
    @State private var gestureScaleBase: CGFloat = 0.88
    @State private var cameraFocus: CGPoint = RichmanMapLayout.node(0).road
    @State private var dragStartFocus: CGPoint? = nil
    @State private var isOverviewMode: Bool = false

    // HUD drawer, direct on-map card aiming & log sheet state
    @State private var isCardDrawerOpen: Bool = true
    @State private var showingFullFeed: Bool = false
    @State private var aimingCard: StrategyCardInstance? = nil

    public init(
        onOpenTrade: @escaping () -> Void,
        onOpenStocks: @escaping () -> Void,
        onOpenBank: @escaping () -> Void,
        onOpenRules: @escaping () -> Void,
        onOpenCardPicker: @escaping (StrategyCardInstance) -> Void
    ) {
        self.onOpenTrade = onOpenTrade
        self.onOpenStocks = onOpenStocks
        self.onOpenBank = onOpenBank
        self.onOpenRules = onOpenRules
        self.onOpenCardPicker = onOpenCardPicker
    }

    public var body: some View {
        ZStack {
            // 1. Full-Screen Edge-to-Edge Pan/Zoom 2.5D Isometric Island Map (strictly clipped to screen bounds!)
            GeometryReader { mapGeo in
                mapViewport(viewportSize: mapGeo.size)
                    .frame(width: mapGeo.size.width, height: mapGeo.size.height)
                    .clipped()
                    .onAppear {
                        let defaultScale: CGFloat = mapGeo.size.width > 900 ? 0.92 : 0.68
                        cameraScale = defaultScale
                        gestureScaleBase = defaultScale
                        focusOnCurrentPlayer(animated: false)
                    }
            }
            .ignoresSafeArea()

            // 2. Floating Celebratory Toast + Classic Richman 4 Fun HD Four-Corner Floating HUD (safe-area aware!)
            GeometryReader { geo in
                ZStack {
                    if let spiritNotice = engine.activeSpiritNotice {
                        VStack {
                            spiritPossessionBanner(spiritNotice)
                                .padding(.top, 82)
                                .padding(.horizontal, 16)
                            Spacer()
                        }
                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                        .animation(.spring(response: 0.34, dampingFraction: 0.74), value: engine.activeSpiritNotice)
                        .allowsHitTesting(false)
                    } else if let toast = engine.activeToast {
                        VStack {
                            HStack(spacing: 8) {
                                Text(toast.emoji).font(.title3)
                                Text(toast.text)
                                    .font(.system(.subheadline, design: .rounded).weight(.black))
                                    .foregroundStyle(CartoonPalette.ink)
                            }
                            .padding(.horizontal, 18).padding(.vertical, 9)
                            .cartoonCard(fill: Color(hex: "#FFFDF2"), cornerRadius: 22, strokeWidth: 2.4, shadowOffset: 3)
                            .padding(.top, 78)
                            Spacer()
                        }
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .animation(.spring(response: 0.3, dampingFraction: 0.72), value: engine.activeToast)
                        .allowsHitTesting(false)
                    }

                    VStack(spacing: 0) {
                        topHUDRow(viewportSize: geo.size)
                            .padding(.horizontal, 14)
                            .padding(.top, 8)

                        // Direct On-Map Card Targeting HUD Banner (Roadblock / Bomb / Remote Dice / Monster / Upgrade / Player / Instant)
                        if let activeCard = aimingCard {
                            mapTargetingBanner(card: activeCard, viewportSize: geo.size)
                                .padding(.horizontal, 14)
                                .padding(.top, 8)
                                .transition(.move(edge: .top).combined(with: .opacity))
                        }

                        Spacer()

                        // Lower-center Richman Speech Bubble Dialog (Buy / Auction / Event / Debt / Trade)
                        if hasCenterDialog && aimingCard == nil {
                            richmanDialogOverlay
                                .padding(.horizontal, 16)
                                .padding(.bottom, 10)
                                .transition(.scale(scale: 0.92).combined(with: .opacity))
                        }

                        bottomHUDRow(viewportSize: geo.size)
                            .padding(.horizontal, 14)
                            .padding(.bottom, 10)
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
        }
        .background(Color(hex: "#52C1E8").ignoresSafeArea())
        .onChange(of: engine.currentPlayerIndex) { _ in
            aimingCard = nil
            if !isOverviewMode { focusOnCurrentPlayer(animated: true) }
        }
        .onChange(of: engine.phase) { newPhase in
            if newPhase != .preRoll && newPhase != .postRoll {
                if case .debtResolution = newPhase, aimingCard?.kind == .rentShield {
                    // allow reactive rent shield
                } else {
                    aimingCard = nil
                }
            }
        }
        .onChange(of: currentPlayerPositionKey) { _ in
            if !isOverviewMode { focusOnCurrentPlayer(animated: true) }
        }
        .sheet(isPresented: $showingFullFeed) {
            townFeedSheet
        }
    }

    private var currentPlayerPositionKey: Int {
        guard engine.players.indices.contains(engine.currentPlayerIndex) else { return 0 }
        return engine.players[engine.currentPlayerIndex].position
    }

    private func focusOnPlayer(_ playerId: Int, animated: Bool) {
        guard engine.players.indices.contains(playerId) else { return }
        let pos = engine.players[playerId].position
        let target = RichmanMapLayout.node(pos).road
        if animated {
            withAnimation(.easeInOut(duration: 0.35)) {
                cameraFocus = target
            }
        } else {
            cameraFocus = target
        }
    }

    private func focusOnCurrentPlayer(animated: Bool) {
        focusOnPlayer(engine.currentPlayerIndex, animated: animated)
    }

    private func toggleOverview(viewportSize: CGSize) {
        engine.playEffect(.popTap)
        isOverviewMode.toggle()
        withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) {
            if isOverviewMode {
                let fitX = viewportSize.width / RichmanMapLayout.canvasWidth
                let fitY = viewportSize.height / RichmanMapLayout.canvasHeight
                cameraScale = max(0.36, min(fitX, fitY) * 0.94)
                gestureScaleBase = cameraScale
                cameraFocus = RichmanMapLayout.islandCenter
            } else {
                cameraScale = viewportSize.width > 900 ? 0.92 : 0.68
                gestureScaleBase = cameraScale
                focusOnCurrentPlayer(animated: false)
            }
        }
    }

    // MARK: - Direct On-Map Card Targeting Helpers

    private func isRoadTapCard(_ kind: StrategyCardKind) -> Bool {
        kind == .roadblock || kind == .timeBomb || kind == .remoteDice
    }

    private func isPlotTapCard(_ kind: StrategyCardKind) -> Bool {
        kind == .monsterCard || kind == .upgradeCard
    }

    private func isPlayerTapCard(_ kind: StrategyCardKind) -> Bool {
        kind == .turtleCard || kind == .stayCard || kind == .banishSpirit
    }

    private func isStockSheetCard(_ kind: StrategyCardKind) -> Bool {
        kind == .redStockCard || kind == .blackStockCard
    }

    private var activeAimTargetTiles: Set<Int> {
        guard let card = aimingCard else { return [] }
        return engine.validMapTargetTiles(for: card.kind, playerId: engine.currentPlayerIndex)
    }

    private func validTargetPlayers(for kind: StrategyCardKind) -> [PlayerState] {
        let pid = engine.currentPlayerIndex
        switch kind {
        case .stayCard:
            return engine.activePlayers.filter { $0.id != pid }
        case .turtleCard:
            return engine.activePlayers
        case .banishSpirit:
            let withSpirits = engine.activePlayers.filter { $0.attachedSpirit != nil }
            return withSpirits.isEmpty ? engine.activePlayers : withSpirits
        default:
            return []
        }
    }

    private func roadTargetVisual(for tileId: Int, validSet: Set<Int>) -> (badge: String, color: Color)? {
        guard let card = aimingCard, isRoadTapCard(card.kind), validSet.contains(tileId) else { return nil }
        let pos = engine.currentPlayer.position
        let n = BoardDefinition.tileCount
        let fwd = (tileId - pos + n) % n
        let bwd = (pos - tileId + n) % n
        let color = Color(hex: card.kind.accentHex)

        switch card.kind {
        case .remoteDice:
            let stepText = engine.language == .zh ? "🎯 \(fwd)步" : "🎯 \(fwd)"
            return (stepText, color)
        case .roadblock, .timeBomb:
            let distText = fwd <= 10 ? "+\(fwd)" : "-\(bwd)"
            return ("\(card.kind.emoji) \(distText)", color)
        default:
            return nil
        }
    }

    private func plotTargetVisual(for tileIds: [Int], validSet: Set<Int>) -> (label: String, color: Color)? {
        guard let card = aimingCard, isPlotTapCard(card.kind), tileIds.contains(where: { validSet.contains($0) }) else { return nil }
        let color = Color(hex: card.kind.accentHex)
        switch card.kind {
        case .monsterCard:
            return (engine.language == .zh ? "🦖 点我拆2级" : "🦖 Tap Stomp", color)
        case .upgradeCard:
            return (engine.language == .zh ? "🏗️ 点我免费+1" : "🏗️ Tap +1 Lv", color)
        default:
            return nil
        }
    }

    private func handleCardButtonTap(_ card: StrategyCardInstance, viewportSize: CGSize) {
        engine.playEffect(.popTap)
        if aimingCard?.id == card.id {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) { aimingCard = nil }
            return
        }
        if isStockSheetCard(card.kind) {
            aimingCard = nil
            onOpenCardPicker(card)
            return
        }

        let pid = engine.currentPlayerIndex
        if isPlotTapCard(card.kind) {
            let valid = engine.validMapTargetTiles(for: card.kind, playerId: pid)
            if valid.isEmpty {
                engine.playEffect(.softError)
                let msg = card.kind == .monsterCard
                    ? (engine.language == .zh ? "场上暂无已建房的对手建筑可拆！" : "No rival buildings to stomp yet!")
                    : (engine.language == .zh ? "你还没有可免费升级的自有地产！" : "No upgradable properties owned yet!")
                engine.showToast(msg, emoji: card.kind.emoji, accentHex: card.kind.accentHex)
                return
            }
        }

        withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
            aimingCard = card
            if isRoadTapCard(card.kind) {
                isOverviewMode = false
                let aimScale = min(cameraScale, viewportSize.width > 900 ? 0.78 : 0.56)
                cameraScale = aimScale
                gestureScaleBase = aimScale
                focusOnCurrentPlayer(animated: false)
            } else if isPlotTapCard(card.kind) && !isOverviewMode {
                let fitX = viewportSize.width / RichmanMapLayout.canvasWidth
                let fitY = viewportSize.height / RichmanMapLayout.canvasHeight
                cameraScale = max(0.38, min(fitX, fitY) * 0.94)
                gestureScaleBase = cameraScale
                cameraFocus = RichmanMapLayout.islandCenter
                isOverviewMode = true
            }
        }
    }

    private func handleRoadTileTap(_ tileId: Int) {
        guard let card = aimingCard else {
            engine.playEffect(.popTap)
            engine.selectedTileId = tileId
            return
        }
        let pid = engine.currentPlayerIndex
        let valid = activeAimTargetTiles

        if isRoadTapCard(card.kind) {
            guard valid.contains(tileId) else {
                engine.playEffect(.softError)
                let hint = engine.language == .zh ? "请点击地图上发光高亮的马路格子！" : "Tap one of the glowing highlighted road tiles!"
                engine.showToast(hint, emoji: card.kind.emoji, accentHex: card.kind.accentHex)
                return
            }
            let ok: Bool
            if card.kind == .remoteDice {
                let step = (tileId - engine.players[pid].position + BoardDefinition.tileCount) % BoardDefinition.tileCount
                ok = engine.playStrategyCard(cardId: card.id, by: pid, remoteTotal: step)
            } else {
                ok = engine.playStrategyCard(cardId: card.id, by: pid, roadblockTileId: tileId)
            }
            if ok {
                withAnimation(.easeOut(duration: 0.2)) { aimingCard = nil }
            }
            return
        }

        if isPlotTapCard(card.kind) && valid.contains(tileId) {
            if engine.playStrategyCard(cardId: card.id, by: pid, targetTileId: tileId) {
                withAnimation(.easeOut(duration: 0.2)) { aimingCard = nil }
            }
            return
        }

        if isPlayerTapCard(card.kind) {
            let candidates = validTargetPlayers(for: card.kind)
            if let hit = candidates.first(where: { $0.position == tileId }) {
                executePlayerTargetedCard(card, targetPlayerId: hit.id)
                return
            }
        }

        engine.playEffect(.softError)
    }

    private func handlePlotTap(_ tileId: Int) {
        guard let card = aimingCard else {
            engine.playEffect(.popTap)
            engine.selectedTileId = tileId
            return
        }
        let pid = engine.currentPlayerIndex
        let valid = activeAimTargetTiles

        if isPlotTapCard(card.kind) {
            let linked = BoardDefinition.linkedTileIds(for: tileId, mode: .richmanFunHD)
            if let target = linked.first(where: { valid.contains($0) }) {
                if engine.playStrategyCard(cardId: card.id, by: pid, targetTileId: target) {
                    withAnimation(.easeOut(duration: 0.2)) { aimingCard = nil }
                }
                return
            }
            engine.playEffect(.softError)
            let hint = engine.language == .zh ? "请点击地图上发光高亮的地块！" : "Tap a highlighted plot on the map!"
            engine.showToast(hint, emoji: card.kind.emoji, accentHex: card.kind.accentHex)
            return
        }

        // Forgiving UX: if user aimed a road card and accidentally tapped the adjacent lot, route to that road tile if valid!
        if isRoadTapCard(card.kind) && valid.contains(tileId) {
            handleRoadTileTap(tileId)
            return
        }

        engine.playEffect(.softError)
    }

    private func executePlayerTargetedCard(_ card: StrategyCardInstance, targetPlayerId: Int) {
        let pid = engine.currentPlayerIndex
        if engine.playStrategyCard(cardId: card.id, by: pid, targetPlayerId: targetPlayerId) {
            withAnimation(.easeOut(duration: 0.2)) { aimingCard = nil }
        }
    }

    // MARK: - 2.5D Isometric Map Viewport

    private var activeTargetTileId: Int? {
        switch engine.phase {
        case .landingBuyOrAuction(let tid), .landingOwnUpgrade(let tid), .landmarkChoice(let tid):
            return tid
        default:
            return nil
        }
    }

    private func mapViewport(viewportSize: CGSize) -> some View {
        let mapW = RichmanMapLayout.canvasWidth
        let mapH = RichmanMapLayout.canvasHeight
        let offsetX = (mapW / 2 - cameraFocus.x) * cameraScale
        let offsetY = (mapH / 2 - cameraFocus.y) * cameraScale
        let targetTid = activeTargetTileId
        let validAimTiles = activeAimTargetTiles

        return ZStack {
            // Seamless outer ocean color behind edges
            Color(hex: "#46B7E5")

            ZStack {
                RichmanIslandBackdropView()
                    .zIndex(-100)

                // A. 1-Tile Square Land Plots (skip tiles belonging to the 4 fused 2-Tile Big Commercial Lots!)
                ForEach(RichmanMapLayout.nodes) { node in
                    if BoardDefinition.bigLot(for: node.id) == nil {
                        let tile = BoardDefinition.tile(node.id)
                        let prop = engine.ownership[node.id]
                        let ownerPersona = prop.flatMap { engine.players.indices.contains($0.ownerId) ? engine.players[$0.ownerId].persona : nil }
                        let plotAim = plotTargetVisual(for: [node.id], validSet: validAimTiles)
                        RichmanIsometricPlotView(
                            tile: tile,
                            ownership: prop,
                            ownerPersona: ownerPersona,
                            isTargetHighlight: targetTid == node.id,
                            isJustBought: engine.lastPurchasedTileId == node.id && prop != nil,
                            cardTargetLabel: plotAim?.label,
                            cardTargetColor: plotAim?.color,
                            language: engine.language
                        )
                        .position(node.plot)
                        .zIndex(node.plotDepth * 10 + (plotAim != nil ? 5.5 : 3))
                        .onTapGesture {
                            handlePlotTap(node.id)
                        }
                    }
                }

                // B. 4 Fused 2-Tile BIG COMMERCIAL LOTS (占两个格子的大型商业用地!)
                ForEach(BoardDefinition.bigCommercialLots) { lot in
                    let n1 = RichmanMapLayout.node(lot.primaryTileId)
                    let n2 = RichmanMapLayout.node(lot.secondaryTileId)
                    let midPt = CGPoint(x: (n1.plot.x + n2.plot.x) * 0.5, y: (n1.plot.y + n2.plot.y) * 0.5)
                    let prop = engine.ownership[lot.primaryTileId] ?? engine.ownership[lot.secondaryTileId]
                    let ownerPersona = prop.flatMap { engine.players.indices.contains($0.ownerId) ? engine.players[$0.ownerId].persona : nil }
                    let isTarget = targetTid == lot.primaryTileId || targetTid == lot.secondaryTileId
                    let isBought = (engine.lastPurchasedTileId == lot.primaryTileId || engine.lastPurchasedTileId == lot.secondaryTileId) && prop != nil
                    let plotAim = plotTargetVisual(for: [lot.primaryTileId, lot.secondaryTileId], validSet: validAimTiles)

                    RichmanBigCommercialPlotView(
                        lot: lot,
                        primaryNode: n1,
                        secondaryNode: n2,
                        ownership: prop,
                        ownerPersona: ownerPersona,
                        isTargetHighlight: isTarget,
                        isJustBought: isBought,
                        cardTargetLabel: plotAim?.label,
                        cardTargetColor: plotAim?.color,
                        language: engine.language
                    )
                    .position(midPt)
                    .zIndex(max(n1.plotDepth, n2.plotDepth) * 10 + (plotAim != nil ? 6.0 : 3.5))
                    .onTapGesture {
                        handlePlotTap(lot.primaryTileId)
                    }
                }

                // C. 40 Smooth Gray Richman Square Road Slabs (+ Glossy Event Discs, Illustrated Spirits, Traps & Direct Tap Targets!)
                ForEach(RichmanMapLayout.nodes) { node in
                    let tile = BoardDefinition.tile(node.id)
                    let prop = engine.ownership[node.id]
                    let ownerPersona = prop.flatMap { engine.players.indices.contains($0.ownerId) ? engine.players[$0.ownerId].persona : nil }
                    let roadAim = roadTargetVisual(for: node.id, validSet: validAimTiles)
                    RichmanRoadTileView(
                        tile: tile,
                        plotSide: node.plotSide,
                        ownership: prop,
                        ownerPersona: ownerPersona,
                        hasRoadblock: engine.roadblocks.contains(node.id),
                        hasBomb: engine.timeBombs.contains(node.id),
                        spirit: engine.boardSpirits[node.id],
                        isCurrentTile: !engine.players.isEmpty && engine.currentPlayer.position == node.id,
                        cardTargetBadge: roadAim?.badge,
                        cardTargetColor: roadAim?.color,
                        language: engine.language
                    )
                    .position(node.road)
                    .zIndex(node.roadDepth * 10 + (roadAim != nil ? 6.5 : 1))
                    .onTapGesture {
                        handleRoadTileTap(node.id)
                    }
                }

                // D. Full-Body Standing Richman 4 Fun Chibi Characters + Hovering Spirits + Vehicle Badges on the Gray Road!
                standingPawnsLayer
            }
            .frame(width: mapW, height: mapH)
            .scaleEffect(cameraScale)
            .offset(x: offsetX, y: offsetY)
        }
        .frame(width: viewportSize.width, height: viewportSize.height)
        .contentShape(Rectangle())
        .gesture(
            DragGesture()
                .onChanged { value in
                    if dragStartFocus == nil { dragStartFocus = cameraFocus }
                    guard let start = dragStartFocus else { return }
                    let nx = min(mapW - 120, max(120, start.x - value.translation.width / max(0.3, cameraScale)))
                    let ny = min(mapH - 120, max(120, start.y - value.translation.height / max(0.3, cameraScale)))
                    cameraFocus = CGPoint(x: nx, y: ny)
                }
                .onEnded { _ in dragStartFocus = nil }
        )
        .simultaneousGesture(
            MagnificationGesture()
                .onChanged { val in
                    cameraScale = min(1.55, max(0.38, gestureScaleBase * val))
                }
                .onEnded { _ in gestureScaleBase = cameraScale }
        )
    }

    @ViewBuilder
    private var standingPawnsLayer: some View {
        let active = engine.activePlayers
        let grouped = Dictionary(grouping: active, by: \.position)
        let targetablePlayerIds: Set<Int> = {
            guard let card = aimingCard, isPlayerTapCard(card.kind) else { return [] }
            return Set(validTargetPlayers(for: card.kind).map(\.id))
        }()

        ForEach(active) { player in
            let node = RichmanMapLayout.node(player.position)
            let roadPt = node.road
            let peers = grouped[player.position] ?? [player]
            let idx = peers.firstIndex(where: { $0.id == player.id }) ?? 0
            let spread: CGFloat = peers.count > 1 ? 26 : 0
            let dx: CGFloat = peers.count > 1 ? (idx % 2 == 0 ? -spread : spread) : 0
            let dy: CGFloat = peers.count > 2 ? (idx < 2 ? -spread * 0.45 : spread * 0.45) : 0
            let isTurn = player.id == engine.currentPlayerIndex
            let spriteSize: CGFloat = isTurn ? 96 : 82
            let isCardTarget = targetablePlayerIds.contains(player.id)

            ZStack(alignment: .bottom) {
                // Spirit Possession Aura Ring right around the character's feet!
                if let spirit = player.attachedSpirit {
                    Ellipse()
                        .fill(Color(hex: spirit.kind.accentHex).opacity(spirit.kind.isGood ? 0.30 : 0.36))
                        .frame(width: 78, height: 34)
                        .overlay(
                            Ellipse().stroke(
                                spirit.kind.isGood ? CartoonPalette.sunny : Color(hex: "#A855F7"),
                                style: StrokeStyle(lineWidth: 3.5, dash: spirit.kind.isGood ? [] : [6, 4])
                            )
                        )
                        .shadow(color: Color(hex: spirit.kind.accentHex).opacity(0.65), radius: 8)
                        .offset(y: 7)
                }

                // Soft elliptical shadow + golden active-turn floor ring under shoes
                if isCardTarget, let card = aimingCard {
                    Ellipse()
                        .stroke(Color(hex: card.kind.accentHex), lineWidth: 5)
                        .background(Ellipse().fill(Color(hex: card.kind.accentHex).opacity(0.32)))
                        .frame(width: 76, height: 34)
                        .offset(y: 7)
                } else if isTurn {
                    Ellipse()
                        .stroke(CartoonPalette.sunny, lineWidth: 3.5)
                        .background(Ellipse().fill(Color(hex: player.persona.accentHex).opacity(0.28)))
                        .frame(width: 58, height: 26)
                        .offset(y: 6)
                }
                Ellipse()
                    .fill(.black.opacity(0.32))
                    .frame(width: 44, height: 15)
                    .offset(y: 4)

                VStack(spacing: -4) {
                    if isCardTarget, let card = aimingCard {
                        Text(engine.language == .zh ? "\(card.kind.emoji) 点我" : "\(card.kind.emoji) Tap")
                            .font(.system(size: 11.5, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(Capsule().fill(Color(hex: card.kind.accentHex)))
                            .overlay(Capsule().stroke(Color(hex: "#FFF9DB"), lineWidth: 1.8))
                            .shadow(color: .black.opacity(0.3), radius: 3, y: 2)
                    } else if isTurn {
                        Text("▼")
                            .font(.system(size: 14, weight: .black))
                            .foregroundStyle(CartoonPalette.sunny)
                            .shadow(color: CartoonPalette.ink, radius: 1.5)
                    }
                    ZStack {
                        let movingRight = RichmanMapLayout.movesRight(from: player.position)
                        let flipPawn = movingRight != player.persona.naturallyFacesRight
                        Image(player.persona.pawnAsset)
                            .resizable()
                            .scaledToFit()
                            .frame(width: spriteSize, height: spriteSize)
                            .scaleEffect(x: flipPawn ? -1 : 1, y: 1)
                            .shadow(color: .black.opacity(0.26), radius: 2, y: 3)

                        // Hovering Illustrated 财神 / 衰神 Spirit floating right beside the character's shoulder!
                        if let spirit = player.attachedSpirit {
                            RichmanSpiritSpriteView(
                                kind: spirit.kind,
                                size: 48,
                                showLabel: true,
                                turnsLeft: spirit.remainingTurns,
                                language: engine.language
                            )
                            .offset(x: spriteSize * 0.44, y: -spriteSize * 0.22)
                        } else if player.hasRentShield {
                            Text("🛡️").font(.system(size: 20)).offset(x: spriteSize * 0.34, y: -spriteSize * 0.22)
                        }

                        // Motorcycle (2🎲) or Sports Car (3🎲) ride badge right beside the character!
                        if player.vehicle != .foot {
                            RichmanVehicleRideBadgeView(vehicle: player.vehicle, facingRight: movingRight)
                                .offset(x: -spriteSize * 0.36, y: spriteSize * 0.26)
                        }
                    }
                }
                .offset(y: -4)
            }
            .position(x: roadPt.x + dx, y: roadPt.y + dy - spriteSize * 0.34)
            .zIndex(node.roadDepth * 10 + (isCardTarget ? 12 : (isTurn ? 9 : 7)))
            .animation(.spring(response: 0.24, dampingFraction: 0.72), value: player.position)
            .allowsHitTesting(isCardTarget)
            .onTapGesture {
                if isCardTarget, let card = aimingCard {
                    executePlayerTargetedCard(card, targetPlayerId: player.id)
                }
            }
        }
    }

    // MARK: - Top HUD Bar (Left Glossy Character Plate + Center News Ticker + Right Rivals & Tools)

    private func topHUDRow(viewportSize: CGSize) -> some View {
        let lang = engine.language
        let cur = engine.currentPlayer
        let rivals = engine.players.filter { $0.id != cur.id }

        return HStack(alignment: .top, spacing: 10) {
            // TOP-LEFT: Iconic Richman 4 Fun HD Glossy Blue-Gold Active Character Frame + Vehicle & Spirit Possession Strip
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 10) {
                    ZStack {
                        CartoonAvatarView(persona: cur.persona, size: 60, ringColor: CartoonPalette.sunny)
                        if let sp = cur.attachedSpirit {
                            Text("\(sp.kind.emoji)\(sp.remainingTurns)")
                                .font(.system(size: 10, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 5).padding(.vertical, 2)
                                .background(Capsule().fill(Color(hex: sp.kind.accentHex)))
                                .overlay(Capsule().stroke(.white, lineWidth: 1.5))
                                .offset(x: 22, y: 24)
                        }
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 5) {
                            Text(cur.name)
                                .font(.system(size: 14.5, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text(lang == .zh ? "第\(engine.roundNumber)天" : "Day \(engine.roundNumber)")
                                .font(.system(size: 10, weight: .black, design: .rounded))
                                .foregroundStyle(CartoonPalette.ink)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Capsule().fill(CartoonPalette.sunny))
                            Text("\(cur.vehicle.emoji) \(cur.vehicle.maxDice)🎲")
                                .font(.system(size: 10, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Capsule().fill(Color(hex: cur.vehicle.accentHex)))
                                .overlay(Capsule().stroke(.white.opacity(0.7), lineWidth: 1))
                        }

                        HStack(spacing: 8) {
                            hudMoneyTag("💵", "$\(cur.cash)", Color(hex: "#A7F3D0"))
                            hudMoneyTag("🏦", "$\(cur.bankDeposit)", Color(hex: "#BFDBFE"))
                            hudMoneyTag("🎫", "\(cur.pointTickets)", Color(hex: "#FDE68A"))
                        }
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(LinearGradient(colors: [Color(hex: "#38BDF8"), Color(hex: "#0284C7")], startPoint: .top, endPoint: .bottom))
                )
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color(hex: "#FFF3B0"), lineWidth: 3))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(CartoonPalette.ink, lineWidth: 1.6))
                .shadow(color: CartoonPalette.ink.opacity(0.32), radius: 5, y: 4)
                .onTapGesture {
                    engine.playEffect(.popTap)
                    if isOverviewMode {
                        toggleOverview(viewportSize: viewportSize)
                    } else {
                        focusOnCurrentPlayer(animated: true)
                    }
                }

                // Unmistakable Spirit Possession Status Strip (财神 / 衰神 / 福神 / 土地公 / 穷神 附身状态栏!)
                if let sp = cur.attachedSpirit {
                    HStack(spacing: 6) {
                        RichmanSpiritSpriteView(kind: sp.kind, size: 30, showLabel: false, language: lang)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(lang == .zh
                                 ? "\(sp.kind.title.zh)附身 · 剩 \(sp.remainingTurns) 天"
                                 : "\(sp.kind.title.en) Attached · \(sp.remainingTurns)d left")
                                .font(.system(size: 11.5, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                            Text(sp.kind.detail.text(lang))
                                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                .foregroundStyle(.white.opacity(0.92))
                                .lineLimit(1)
                        }
                    }
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .frame(maxWidth: 320, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: sp.kind.isGood
                                        ? [Color(hex: sp.kind.accentHex), Color(hex: "#B91C1C")]
                                        : [Color(hex: "#7C3AED"), Color(hex: "#4C1D95")],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                    )
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(sp.kind.isGood ? CartoonPalette.sunny : Color(hex: "#E9D5FF"), lineWidth: 2))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(CartoonPalette.ink, lineWidth: 1.2))
                    .shadow(color: Color(hex: sp.kind.accentHex).opacity(0.45), radius: 5, y: 3)
                }
            }

            // TOP-CENTER: Sleek News Ticker Banner (tappable for full log!)
            if viewportSize.width > 740 {
                Button {
                    engine.playEffect(.popTap)
                    showingFullFeed = true
                } label: {
                    HStack(spacing: 6) {
                        Text("📰")
                        Text(engine.feed.first?.text ?? engine.lastMarketHeadline)
                            .font(.system(size: 12, weight: .black, design: .rounded))
                            .foregroundStyle(CartoonPalette.ink)
                            .lineLimit(1)
                        Image(systemName: "list.bullet.rectangle")
                            .font(.caption)
                            .foregroundStyle(CartoonPalette.inkSoft)
                    }
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .frame(maxWidth: 360)
                    .cartoonCard(fill: Color(hex: "#FFFDF2").opacity(0.95), cornerRadius: 18, strokeWidth: 2.2, shadowOffset: 3)
                }
                .buttonStyle(.plain)
            }

            Spacer(minLength: 4)

            // TOP-RIGHT: Compact Rival Chips + Glossy Round System Buttons
            VStack(alignment: .trailing, spacing: 6) {
                HStack(spacing: 6) {
                    if viewportSize.width > 760 {
                        ForEach(rivals) { rival in
                            HStack(spacing: 4) {
                                CartoonAvatarView(persona: rival.persona, size: 26, showShadow: false)
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(rival.isBankrupt ? "💀 破产" : "$\(rival.cash)")
                                        .font(.system(size: 10.5, weight: .black, design: .rounded))
                                        .foregroundStyle(rival.isBankrupt ? CartoonPalette.coral : CartoonPalette.ink)
                                    Text(rival.hotelStayTurns > 0 ? "🏨\(rival.hotelStayTurns)d" : "∑$\(engine.netWorth(of: rival.id))")
                                        .font(.system(size: 8.5, weight: .bold, design: .rounded))
                                        .foregroundStyle(rival.hotelStayTurns > 0 ? Color(hex: "#E11D48") : CartoonPalette.inkSoft)
                                }
                                if rival.vehicle != .foot {
                                    Text(rival.vehicle.emoji).font(.caption2)
                                }
                                if let sp = rival.attachedSpirit {
                                    Text("\(sp.kind.emoji)\(sp.remainingTurns)")
                                        .font(.system(size: 9, weight: .black, design: .rounded))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 4).padding(.vertical, 1)
                                        .background(Capsule().fill(Color(hex: sp.kind.accentHex)))
                                }
                            }
                            .padding(.horizontal, 7).padding(.vertical, 4)
                            .cartoonCard(fill: .white.opacity(0.94), cornerRadius: 13, strokeWidth: 1.8, shadowOffset: 2)
                            .opacity(rival.isBankrupt ? 0.5 : 1)
                            .onTapGesture {
                                engine.playEffect(.popTap)
                                isOverviewMode = false
                                let targetScale: CGFloat = viewportSize.width > 900 ? 0.92 : 0.68
                                withAnimation(.easeInOut(duration: 0.35)) {
                                    cameraScale = targetScale
                                    gestureScaleBase = targetScale
                                }
                                focusOnPlayer(rival.id, animated: true)
                            }
                        }
                    }

                    Button {
                        toggleOverview(viewportSize: viewportSize)
                    } label: {
                        Label(isOverviewMode ? (lang == .zh ? "跟随" : "Follow") : (lang == .zh ? "全图" : "Map"),
                              systemImage: isOverviewMode ? "location.fill" : "map.fill")
                            .font(.system(size: 11.5, weight: .black, design: .rounded))
                    }
                    .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.sunny, textColor: CartoonPalette.ink, cornerRadius: 14))
                }

                // Second row of crisp glossy Richman tools
                HStack(spacing: 6) {
                    Button {
                        engine.playEffect(.popTap)
                        onOpenStocks()
                    } label: {
                        Label(lang == .zh ? "股市" : "Stocks", systemImage: "chart.line.uptrend.xyaxis")
                            .font(.system(size: 11.5, weight: .black, design: .rounded))
                    }
                    .buttonStyle(CartoonButtonStyle(fill: Color(hex: "#F43F5E"), cornerRadius: 12))

                    Button {
                        engine.playEffect(.popTap)
                        onOpenBank()
                    } label: {
                        Label(lang == .zh ? "银行" : "Bank", systemImage: "building.columns.fill")
                            .font(.system(size: 11.5, weight: .black, design: .rounded))
                    }
                    .buttonStyle(CartoonButtonStyle(fill: Color(hex: "#3B82F6"), cornerRadius: 12))

                    Button {
                        engine.playEffect(.popTap)
                        onOpenTrade()
                    } label: {
                        Image(systemName: "arrow.left.arrow.right")
                    }
                    .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.mint, cornerRadius: 12))
                    .disabled(engine.currentPlayer.isAI && !engine.isSpectatorMode)

                    if engine.players.contains(where: \.isAI) {
                        Button {
                            engine.isAIPaused.toggle()
                            if !engine.isAIPaused { orchestrator.scheduleIfNeeded(engine: engine) }
                        } label: {
                            Image(systemName: engine.isAIPaused ? "play.fill" : "pause.fill")
                        }
                        .buttonStyle(CartoonButtonStyle(fill: engine.isAIPaused ? CartoonPalette.coral : .white, textColor: engine.isAIPaused ? .white : CartoonPalette.ink, cornerRadius: 12))

                        Button {
                            let speeds: [Double] = [1.0, 1.8, 3.0]
                            if let idx = speeds.firstIndex(where: { abs($0 - engine.aiSpeedMultiplier) < 0.1 }) {
                                engine.aiSpeedMultiplier = speeds[(idx + 1) % speeds.count]
                            } else { engine.aiSpeedMultiplier = 1.0 }
                        } label: {
                            Text(String(format: "%.0fx", engine.aiSpeedMultiplier))
                                .font(.system(size: 11, weight: .black, design: .rounded))
                        }
                        .buttonStyle(CartoonButtonStyle(fill: .white, textColor: CartoonPalette.ink, cornerRadius: 12))
                    }

                    Button {
                        engine.voiceEnabled.toggle()
                        if !engine.voiceEnabled { VoiceManager.shared.stop() }
                    } label: {
                        Image(systemName: engine.voiceEnabled ? "mouth.fill" : "speaker.slash.fill")
                    }
                    .buttonStyle(CartoonButtonStyle(fill: engine.voiceEnabled ? Color(hex: "#FEF3C7") : .white, textColor: CartoonPalette.ink, cornerRadius: 12))

                    Button {
                        engine.playEffect(.popTap)
                        onOpenRules()
                    } label: {
                        Image(systemName: "book.fill")
                    }
                    .buttonStyle(CartoonButtonStyle(fill: .white, textColor: CartoonPalette.ink, cornerRadius: 12))

                    Button {
                        engine.playEffect(.popTap)
                        orchestrator.stop()
                        engine.returnToLobby()
                    } label: {
                        Image(systemName: "house.fill")
                    }
                    .buttonStyle(CartoonButtonStyle(fill: .white, textColor: CartoonPalette.ink, cornerRadius: 12))
                }
            }
        }
    }

    private func hudMoneyTag(_ icon: String, _ text: String, _ tint: Color) -> some View {
        HStack(spacing: 3) {
            Text(icon).font(.system(size: 11))
            Text(text)
                .font(.system(size: 12, weight: .black, design: .rounded))
                .foregroundStyle(CartoonPalette.ink)
        }
        .padding(.horizontal, 7).padding(.vertical, 2.5)
        .background(Capsule().fill(tint))
        .overlay(Capsule().stroke(CartoonPalette.ink.opacity(0.55), lineWidth: 1.2))
    }

    // MARK: - Bottom HUD Row (Left Pop-Up Card Pouch + Right Big Iconic GO Dice Button)

    private func bottomHUDRow(viewportSize: CGSize) -> some View {
        let lang = engine.language
        let cur = engine.currentPlayer
        let canPlayCard = !cur.isAI && (engine.phase == .preRoll || engine.phase == .postRoll)

        return HStack(alignment: .bottom, spacing: 12) {
            // BOTTOM-LEFT: Glossy Richman Card Pouch + Expandable Card Fan
            HStack(alignment: .bottom, spacing: 8) {
                Button {
                    engine.playEffect(.popTap)
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                        isCardDrawerOpen.toggle()
                    }
                } label: {
                    VStack(spacing: 2) {
                        Text("🎴").font(.system(size: 26))
                        Text(lang == .zh ? "卡片 \(cur.strategyCards.count)/\(engine.maxHandSize)" : "Cards \(cur.strategyCards.count)")
                            .font(.system(size: 10.5, weight: .black, design: .rounded))
                    }
                    .frame(width: 72, height: 70)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(LinearGradient(colors: [Color(hex: "#F59E0B"), Color(hex: "#D97706")], startPoint: .top, endPoint: .bottom))
                    )
                    .foregroundStyle(.white)
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color(hex: "#FFF3B0"), lineWidth: 2.5))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(CartoonPalette.ink, lineWidth: 1.6))
                    .shadow(color: CartoonPalette.ink.opacity(0.32), radius: 4, y: 4)
                }
                .buttonStyle(.plain)

                if isCardDrawerOpen {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            if cur.strategyCards.isEmpty {
                                Text(lang == .zh ? "踩中卡片屋兑换卡片！" : "Visit Card Shop!")
                                    .font(.system(size: 11.5, weight: .black, design: .rounded))
                                    .foregroundStyle(CartoonPalette.inkSoft)
                                    .padding(.horizontal, 14).padding(.vertical, 16)
                                    .cartoonCard(fill: .white.opacity(0.92), cornerRadius: 14, strokeWidth: 1.8, shadowOffset: 2)
                            } else {
                                ForEach(cur.strategyCards) { card in
                                    let reactiveShield: Bool = {
                                        if card.kind == .rentShield, case .debtResolution(let d) = engine.phase, d.isRent, d.debtorId == cur.id { return true }
                                        return false
                                    }()
                                    let enabled = canPlayCard || reactiveShield
                                    let isAimingThis = aimingCard?.id == card.id

                                    Button {
                                        handleCardButtonTap(card, viewportSize: viewportSize)
                                    } label: {
                                        VStack(spacing: 2) {
                                            Text(card.kind.emoji).font(.system(size: 24))
                                            Text(card.kind.title.text(lang))
                                                .font(.system(size: 10, weight: .black, design: .rounded))
                                                .foregroundStyle(CartoonPalette.ink)
                                                .lineLimit(1)
                                        }
                                        .frame(width: 76, height: 68)
                                        .cartoonCard(
                                            fill: isAimingThis
                                                ? CartoonPalette.sunny.opacity(0.95)
                                                : Color(hex: card.kind.accentHex).opacity(enabled ? 0.25 : 0.1),
                                            cornerRadius: 15,
                                            strokeWidth: isAimingThis ? 3.2 : (enabled ? 2.4 : 1.5),
                                            shadowOffset: enabled ? 3 : 1
                                        )
                                        .background(RoundedRectangle(cornerRadius: 15).fill(.white.opacity(0.95)))
                                        .scaleEffect(isAimingThis ? 1.07 : 1.0)
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(!enabled)
                                    .opacity(enabled ? 1.0 : 0.58)
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .frame(maxWidth: min(490, viewportSize.width * 0.5))
                    .transition(.move(edge: .leading).combined(with: .opacity))
                }
            }

            Spacer(minLength: 6)

            // BOTTOM-RIGHT: Vehicle Dice Count Selector (1 / 2 / 3 Dice!) + 3D Dice + Big Glossy GO / End Turn Button!
            HStack(alignment: .bottom, spacing: 12) {
                // Quick Upgrade button right on the street when standing on your own upgradable tile!
                if !cur.isAI && engine.phase == .postRoll && engine.canBuildHouse(on: cur.position, by: cur.id) {
                    let bCost = engine.effectiveBuildCost(for: cur.position, builderId: cur.id)
                    Button {
                        engine.selectedTileId = cur.position
                    } label: {
                        VStack(spacing: 2) {
                            Text(bCost == 0 ? "🧧" : "🏠").font(.title2)
                            Text(bCost == 0
                                 ? (lang == .zh ? "财神免费升" : "FREE +1")
                                 : (lang == .zh ? "升级 $\(bCost)" : "Upgrade $\(bCost)"))
                                .font(.system(size: 11, weight: .black, design: .rounded))
                        }
                        .padding(.horizontal, 12).padding(.vertical, 10)
                    }
                    .buttonStyle(CartoonButtonStyle(fill: bCost == 0 ? Color(hex: "#EF4444") : CartoonPalette.mint, cornerRadius: 18))
                }

                // Jail quick bail buttons when in Jail
                if !cur.isAI && engine.phase == .preRoll && cur.isInJail {
                    if cur.jailFreeCards > 0 {
                        Button(lang == .zh ? "🎟️ 通行证" : "🎟️ Free") { engine.useJailFreeCard() }
                            .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.mint, cornerRadius: 14))
                    } else if cur.cash >= 50 {
                        Button(lang == .zh ? "💵 $50出屋" : "💵 $50 Bail") { engine.payJailFine() }
                            .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.sky, cornerRadius: 14))
                    }
                }

                // Dynamic 1 / 2 / 3 Dice Tray + Motorcycle/Car Dice Count Switcher!
                VStack(alignment: .trailing, spacing: 5) {
                    vehicleDiceControlBar(cur: cur, lang: lang)

                    HStack(spacing: engine.diceValues.count >= 3 ? 5 : 8) {
                        let pipColors: [Color] = [CartoonPalette.coral, CartoonPalette.sky, CartoonPalette.mint]
                        let dieSize: CGFloat = engine.diceValues.count >= 3 ? 40 : 46
                        ForEach(Array(engine.diceValues.enumerated()), id: \.offset) { idx, val in
                            CartoonDieView(
                                value: val,
                                pipColor: pipColors[idx % pipColors.count],
                                size: dieSize,
                                isRolling: engine.isDiceRolling
                            )
                        }
                    }
                }
                .padding(.bottom, 6)

                // Iconic Big Round Glossy Red-and-Gold Richman GO Button!
                bigRichmanActionButton(cur: cur, lang: lang)
            }
        }
    }

    @ViewBuilder
    private func vehicleDiceControlBar(cur: PlayerState, lang: AppLanguage) -> some View {
        let canSwitchDice = !cur.isAI && engine.phase == .preRoll && cur.vehicle.maxDice > 1 && cur.turtleTurns == 0 && cur.pendingRemoteRoll == nil && cur.clinicTurns == 0 && cur.hotelStayTurns == 0

        if canSwitchDice {
            HStack(spacing: 4) {
                Text(cur.vehicle.emoji).font(.system(size: 13))
                ForEach(1...cur.vehicle.maxDice, id: \.self) { count in
                    let selected = cur.selectedDiceCount == count
                    Button {
                        engine.setSelectedDiceCount(count, for: cur.id)
                    } label: {
                        Text(lang == .zh ? "\(count)骰" : "\(count)🎲")
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .foregroundStyle(selected ? CartoonPalette.ink : .white)
                            .padding(.horizontal, 8).padding(.vertical, 3.5)
                            .background(Capsule().fill(selected ? CartoonPalette.sunny : Color.white.opacity(0.24)))
                            .overlay(Capsule().stroke(selected ? CartoonPalette.ink : .white.opacity(0.55), lineWidth: 1.4))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(Capsule().fill(Color(hex: cur.vehicle.accentHex)))
            .overlay(Capsule().stroke(Color(hex: "#FFF3B0"), lineWidth: 1.8))
            .overlay(Capsule().stroke(CartoonPalette.ink, lineWidth: 1.2))
            .shadow(color: .black.opacity(0.25), radius: 3, y: 2)
        } else if !cur.isAI && engine.phase == .preRoll {
            let label: String = {
                if cur.turtleTurns > 0 { return lang == .zh ? "🐢 乌龟卡 · 1步" : "🐢 Turtle · 1 step" }
                if let r = cur.pendingRemoteRoll { return lang == .zh ? "🎯 遥控锁定 \(r)步" : "🎯 Remote \(r)" }
                return lang == .zh ? "👟 步行 · 1颗骰子" : "👟 Foot · 1 Die"
            }()
            Text(label)
                .font(.system(size: 10.5, weight: .black, design: .rounded))
                .foregroundStyle(CartoonPalette.ink)
                .padding(.horizontal, 9).padding(.vertical, 3)
                .background(Capsule().fill(Color(hex: "#FFFDF2").opacity(0.94)))
                .overlay(Capsule().stroke(CartoonPalette.ink.opacity(0.7), lineWidth: 1.4))
        } else if engine.diceValues.count > 1 && !engine.isDiceRolling && (engine.phase == .movingPawn || engine.phase == .postRoll) {
            let total = engine.diceValues.reduce(0, +)
            Text(lang == .zh ? "\(cur.vehicle.emoji) 合计 \(total) 步" : "\(cur.vehicle.emoji) Total \(total)")
                .font(.system(size: 10.5, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 9).padding(.vertical, 3)
                .background(Capsule().fill(Color(hex: cur.vehicle.accentHex)))
                .overlay(Capsule().stroke(CartoonPalette.ink, lineWidth: 1.4))
        }
    }

    // MARK: - Dramatic Spirit Possession Overlay Banner & Direct Map Targeting HUD Bar

    private func spiritPossessionBanner(_ notice: SpiritPossessionNotice) -> some View {
        let accent = Color(hex: notice.spirit.accentHex)
        return HStack(spacing: 12) {
            RichmanSpiritSpriteView(
                kind: notice.spirit,
                size: 56,
                showLabel: true,
                turnsLeft: notice.turnsLeft,
                language: engine.language
            )

            VStack(alignment: .leading, spacing: 3) {
                Text(notice.headline)
                    .font(.system(size: 15.5, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.35), radius: 1, y: 1)
                Text(notice.subline)
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(hex: "#FFF9DB"))
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .frame(maxWidth: 480)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: notice.spirit.isGood
                            ? [accent, Color(hex: "#B91C1C")]
                            : [Color(hex: "#7C3AED"), Color(hex: "#3B0764")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(notice.spirit.isGood ? CartoonPalette.sunny : Color(hex: "#E9D5FF"), lineWidth: 3.2))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(CartoonPalette.ink, lineWidth: 1.8))
        .shadow(color: accent.opacity(0.55), radius: 12, y: 6)
    }

    private func mapTargetingBanner(card: StrategyCardInstance, viewportSize: CGSize) -> some View {
        let lang = engine.language
        let pid = engine.currentPlayerIndex
        let accent = Color(hex: card.kind.accentHex)

        let promptText: String = {
            switch card.kind {
            case .roadblock:
                return lang == .zh ? "直接点击地图上发光的马路放置路障（前后 10 格，可拖动缩放）" : "Tap any glowing road tile on the map to drop a Roadblock (±10 tiles)"
            case .timeBomb:
                return lang == .zh ? "直接点击地图上发光的马路埋放定时炸弹（前后 10 格）" : "Tap any glowing road tile on the map to plant a Time Bomb (±10 tiles)"
            case .remoteDice:
                let maxS = engine.maxRemoteDiceSteps(for: pid)
                return lang == .zh ? "直接点击前方发光的马路格子，精准控制走 1–\(maxS) 步！" : "Tap a glowing road tile ahead (1–\(maxS) steps) to lock Remote Dice!"
            case .monsterCard:
                return lang == .zh ? "直接点击地图上发光的对手建筑，召唤小恐龙拆毁 2 级！" : "Tap a highlighted rival building on the map to stomp -2 levels!"
            case .upgradeCard:
                return lang == .zh ? "直接点击地图上发光的自有地产，免费加盖 1 级！" : "Tap one of your highlighted plots on the map for a FREE +1 upgrade!"
            case .turtleCard, .stayCard, .banishSpirit:
                return lang == .zh ? "直接点击地图上的角色，或点下方头像发动！" : "Tap a character on the map — or pick from the avatars below!"
            default:
                return card.kind.detail.text(lang)
            }
        }()

        return VStack(spacing: 8) {
            HStack(spacing: 10) {
                Text(card.kind.emoji).font(.title2)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(card.kind.title.text(lang))")
                        .font(.system(size: 14, weight: .black, design: .rounded))
                        .foregroundStyle(CartoonPalette.ink)
                    Text(promptText)
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .foregroundStyle(CartoonPalette.inkSoft)
                        .lineLimit(2)
                }
                Spacer(minLength: 4)

                if isRoadTapCard(card.kind) || isPlotTapCard(card.kind) || isPlayerTapCard(card.kind) {
                    Button {
                        toggleOverview(viewportSize: viewportSize)
                    } label: {
                        Label(isOverviewMode ? (lang == .zh ? "拉近" : "Zoom") : (lang == .zh ? "全图" : "Map"),
                              systemImage: isOverviewMode ? "plus.magnifyingglass" : "map.fill")
                            .font(.system(size: 11, weight: .black, design: .rounded))
                    }
                    .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.sunny, textColor: CartoonPalette.ink, cornerRadius: 12))
                } else {
                    Button(lang == .zh ? "✨ 立刻使用" : "✨ Use Now") {
                        if engine.playStrategyCard(cardId: card.id, by: pid) {
                            withAnimation(.easeOut(duration: 0.2)) { aimingCard = nil }
                        }
                    }
                    .buttonStyle(CartoonButtonStyle(fill: accent, cornerRadius: 12))
                }

                Button(lang == .zh ? "取消" : "Cancel") {
                    engine.playEffect(.popTap)
                    withAnimation(.easeOut(duration: 0.2)) { aimingCard = nil }
                }
                .buttonStyle(CartoonButtonStyle(fill: Color(hex: "#E2E8F0"), textColor: CartoonPalette.ink, cornerRadius: 12))
            }

            // Quick-tap target avatars right inside the bar for player-targeted cards (especially handy if target is off-screen!)
            if isPlayerTapCard(card.kind) {
                let targets = validTargetPlayers(for: card.kind)
                HStack(spacing: 8) {
                    if card.kind == .banishSpirit, let mySp = engine.players[pid].attachedSpirit, !mySp.kind.isGood {
                        Button {
                            executePlayerTargetedCard(card, targetPlayerId: pid)
                        } label: {
                            Text(lang == .zh ? "🔔 送走自己的\(mySp.kind.shortLabel.zh)" : "🔔 Banish My \(mySp.kind.shortLabel.en)")
                                .font(.system(size: 11.5, weight: .black, design: .rounded))
                        }
                        .buttonStyle(CartoonButtonStyle(fill: Color(hex: "#8B5CF6"), cornerRadius: 12))
                    }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(targets) { target in
                                Button {
                                    executePlayerTargetedCard(card, targetPlayerId: target.id)
                                } label: {
                                    HStack(spacing: 5) {
                                        CartoonAvatarView(persona: target.persona, size: 24, showShadow: false)
                                        Text(target.id == pid ? (lang == .zh ? "自己" : "Me") : target.name)
                                            .font(.system(size: 11, weight: .black, design: .rounded))
                                            .foregroundStyle(CartoonPalette.ink)
                                        if let sp = target.attachedSpirit {
                                            Text(sp.kind.emoji).font(.caption)
                                        }
                                    }
                                    .padding(.horizontal, 9).padding(.vertical, 5)
                                    .cartoonCard(fill: .white, cornerRadius: 12, strokeWidth: 1.8, shadowOffset: 2)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .frame(maxWidth: 640)
        .cartoonCard(fill: Color(hex: "#FFFDF4"), cornerRadius: 20, strokeWidth: 2.8, shadowOffset: 4)
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(accent, lineWidth: 2.5))
    }

    @ViewBuilder
    private func bigRichmanActionButton(cur: PlayerState, lang: AppLanguage) -> some View {
        let isHumanTurn = !cur.isAI
        let canRoll = isHumanTurn && engine.phase == .preRoll
        let canEnd = isHumanTurn && engine.phase == .postRoll

        Button {
            if canRoll {
                engine.startAnimatedRoll()
            } else if canEnd {
                engine.endTurn()
            }
        } label: {
            ZStack {
                Circle()
                    .fill(CartoonPalette.ink)
                    .frame(width: 92, height: 92)
                    .offset(y: 5)

                Circle()
                    .fill(
                        LinearGradient(
                            colors: canEnd
                                ? [Color(hex: "#34D399"), Color(hex: "#059669")]
                                : (canRoll ? [Color(hex: "#FF7E67"), Color(hex: "#E11D48")] : [Color(hex: "#94A3B8"), Color(hex: "#64748B")]),
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 92, height: 92)
                    .overlay(Circle().stroke(Color(hex: "#FFF3B0"), lineWidth: 4.5))
                    .overlay(Circle().stroke(CartoonPalette.ink, lineWidth: 2.4))

                // Glossy top shine crescent
                Ellipse()
                    .fill(.white.opacity(0.32))
                    .frame(width: 56, height: 22)
                    .offset(y: -25)

                VStack(spacing: 1) {
                    if canRoll {
                        Text(cur.hotelStayTurns > 0 ? "🏨" : (cur.clinicTurns > 0 ? "🏥" : (cur.pendingRemoteRoll != nil ? "🎯" : (cur.turtleTurns > 0 ? "🐢" : "GO!"))))
                            .font(.system(size: cur.hotelStayTurns > 0 || cur.clinicTurns > 0 || cur.pendingRemoteRoll != nil || cur.turtleTurns > 0 ? 26 : 24, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                            .shadow(color: CartoonPalette.ink.opacity(0.6), radius: 1, y: 2)
                        Text(cur.hotelStayTurns > 0
                             ? (lang == .zh ? "住店\(cur.hotelStayTurns)天" : "Stay \(cur.hotelStayTurns)d")
                             : (cur.clinicTurns > 0
                                ? (lang == .zh ? "休养" : "Rest")
                                : (cur.pendingRemoteRoll != nil
                                   ? "\(cur.pendingRemoteRoll!)"
                                   : (lang == .zh ? "掷骰子" : "ROLL"))))
                            .font(.system(size: 12, weight: .black, design: .rounded))
                            .foregroundStyle(Color(hex: "#FFF9DB"))
                    } else if canEnd {
                        Text("✅").font(.system(size: 24))
                        Text(lang == .zh ? "结束回合" : "END")
                            .font(.system(size: 12, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                    } else {
                        ProgressView().tint(.white)
                        Text(cur.isAI ? (lang == .zh ? "AI行动" : "AI") : "...")
                            .font(.system(size: 10.5, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(!canRoll && !canEnd)
    }

    // MARK: - Classic Richman 4 Fun Speech-Bubble Dialogs (Buy / Upgrade / 1–6 Wheel / Auction / Debt / Event)

    private var hasCenterDialog: Bool {
        switch engine.phase {
        case .landingBuyOrAuction, .landingOwnUpgrade, .landmarkChoice, .commercialWheel, .auction, .eventCardReveal, .debtResolution, .incomingHumanTrade:
            return true
        default:
            return false
        }
    }

    @ViewBuilder
    private var richmanDialogOverlay: some View {
        let lang = engine.language
        let cur = engine.currentPlayer

        switch engine.phase {
        case .landingBuyOrAuction(let tileId):
            let tile = BoardDefinition.tile(tileId)
            let bigLot = BoardDefinition.bigLot(for: tileId)
            let cost = engine.effectivePurchasePrice(for: tileId, buyerId: cur.id)
            let titleText = engine.tileDisplayTitle(for: tileId)
            richmanBubbleShell(persona: cur.persona, title: "\(bigLot != nil ? "🏗️" : tile.emoji) \(titleText)") {
                if bigLot != nil {
                    Text(lang == .zh ? "⭐ 占 2 个格子的黄金大型商业用地！可建购物中心/大酒店/研究所/能源站" : "⭐ 2-Tile Big Commercial Lot! Build Mega Mall, Resort Hotel, Lab, or Energy Plaza!")
                        .font(.system(size: 11.5, weight: .black, design: .rounded))
                        .foregroundStyle(Color(hex: "#D97706"))
                }
                let spiritPriceNote: String = {
                    if cur.attachedSpirit?.kind == .wealth && cost == 0 {
                        return lang == .zh ? "（🧧 大财神附身买单免费！）" : " (🧧 FREE via Wealth God!)"
                    }
                    if cur.attachedSpirit?.kind == .misfortune && !cur.hasBuyoutBuff {
                        return lang == .zh ? "（😈 大衰神作祟加价 50%！）" : " (😈 +50% Misfortune markup!)"
                    }
                    if cur.hasBuyoutBuff {
                        return lang == .zh ? "（5折特权！）" : " (50% OFF!)"
                    }
                    return ""
                }()
                Text(lang == .zh
                     ? "这块灰色空地售价 $\(cost)\(spiritPriceNote)（你现有现金 $\(cur.cash)），要立刻买下吗？"
                     : "This gray lot costs $\(cost)\(spiritPriceNote) (your cash: $\(cur.cash)) — buy it now?")
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(CartoonPalette.inkSoft)
                if !cur.isAI {
                    HStack(spacing: 8) {
                        Button(cost == 0
                               ? (lang == .zh ? "🧧 财神免费买下！" : "🧧 FREE (Wealth God)!")
                               : (lang == .zh ? "✅ 买下 ($\(cost))" : "✅ Buy ($\(cost))")) { engine.buyCurrentProperty() }
                            .buttonStyle(CartoonButtonStyle(fill: cost == 0 ? Color(hex: "#EF4444") : (cur.cash >= cost ? CartoonPalette.mint : .gray)))
                            .disabled(cur.cash < cost)
                        Button(lang == .zh ? "先不买" : "Skip") { engine.skipBuyingCurrentProperty() }
                            .buttonStyle(CartoonButtonStyle(fill: Color(hex: "#E2E8F0"), textColor: CartoonPalette.ink))
                        Button(lang == .zh ? "🔨 拍卖" : "🔨 Bid") { engine.startAuctionForCurrentProperty() }
                            .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.sunny, textColor: CartoonPalette.ink))
                    }
                } else {
                    Text(lang == .zh ? "\(cur.name) 正在考虑买地…" : "\(cur.name) is thinking…").font(.caption.weight(.black)).foregroundStyle(CartoonPalette.coral)
                }
            }

        case .landingOwnUpgrade(let tileId), .landmarkChoice(let tileId):
            let tile = BoardDefinition.tile(tileId)
            let prop = engine.ownership[tileId]
            let currentLv = prop?.houses ?? 0
            let nextLv = min(5, currentLv + 1)
            let cost = engine.effectiveBuildCost(for: tileId, builderId: cur.id)
            let freeByWealth = (cur.attachedSpirit?.kind == .wealth && cost == 0)
            let curRent = tile.rents.indices.contains(currentLv) ? tile.rents[currentLv] : 0
            let nextRent = tile.rents.indices.contains(nextLv) ? tile.rents[nextLv] : curRent
            let bigLot = BoardDefinition.bigLot(for: tileId)
            let needsLandmarkPick = (bigLot != nil && prop?.landmark == nil) || (bigLot == nil && nextLv >= 5)
            let titleText = engine.tileDisplayTitle(for: tileId)

            richmanBubbleShell(persona: cur.persona, title: "🏗️ \(lang == .zh ? "经过自家地产 · 升级 1 级" : "Visit Upgrade"): \(titleText)") {
                if needsLandmarkPick {
                    Text(freeByWealth
                         ? (lang == .zh ? "🧧 大财神附身买单免费！任选一座商业地标 Lv.\(nextLv) 兴建：" : "🧧 Wealth God pays $0! Pick a Commercial Complex Lv.\(nextLv):")
                         : (lang == .zh
                            ? "花 $\(cost)（逐级递增）兴建商业地标 Lv.\(nextLv)（旅馆/购物中心触发 1–6 转盘！）："
                            : "Spend $\(cost) to build Commercial Complex Lv.\(nextLv) (Hotel & Mall spin 1–6 wheel!):"))
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(freeByWealth ? Color(hex: "#DC2626") : CartoonPalette.inkSoft)
                    if !cur.isAI {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                            ForEach(CommercialLandmark.allCases, id: \.self) { lm in
                                Button {
                                    engine.upgradeCurrentProperty(preferredLandmark: lm)
                                } label: {
                                    HStack(spacing: 4) {
                                        Text(lm.emoji)
                                        Text(lm.title.text(lang))
                                            .font(.system(size: 11.5, weight: .black, design: .rounded))
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.sky, cornerRadius: 12))
                                .disabled(cur.cash < cost)
                            }
                        }
                        Button(lang == .zh ? "暂不建造" : "Not Now") { engine.skipOwnUpgrade() }
                            .buttonStyle(CartoonButtonStyle(fill: Color(hex: "#E2E8F0"), textColor: CartoonPalette.ink, cornerRadius: 12))
                    }
                } else {
                    Text(freeByWealth
                         ? (lang == .zh ? "🧧 大财神买单免费升级到 Lv.\(nextLv)（租金 $\(curRent) → $\(nextRent)）！" : "🧧 FREE upgrade to Lv.\(nextLv) via Wealth God (Rent $\(curRent) → $\(nextRent))!")
                         : (lang == .zh
                            ? "花 $\(cost) 升级到 Lv.\(nextLv)（租金 $\(curRent) → $\(nextRent)，每次踩到限升 1 级）？"
                            : "Upgrade to Lv.\(nextLv) for $\(cost) (Rent $\(curRent) → $\(nextRent), max 1 per visit)?"))
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(freeByWealth ? Color(hex: "#DC2626") : CartoonPalette.inkSoft)
                    if !cur.isAI {
                        HStack(spacing: 10) {
                            Button(freeByWealth
                                   ? (lang == .zh ? "🧧 财神免费升级！" : "🧧 FREE Upgrade!")
                                   : (lang == .zh ? "🏠 立即升级 ($\(cost))" : "🏠 Upgrade ($\(cost))")) {
                                engine.upgradeCurrentProperty(preferredLandmark: prop?.landmark)
                            }
                            .buttonStyle(CartoonButtonStyle(fill: freeByWealth ? Color(hex: "#EF4444") : (cur.cash >= cost ? CartoonPalette.mint : .gray)))
                            .disabled(cur.cash < cost)
                            Button(lang == .zh ? "暂不升级" : "Later") { engine.skipOwnUpgrade() }
                                .buttonStyle(CartoonButtonStyle(fill: Color(hex: "#E2E8F0"), textColor: CartoonPalette.ink))
                        }
                    }
                }
            }

        case .commercialWheel(let wheel):
            let visitor = engine.players[wheel.visitorId]
            let isHotel = wheel.landmark == .resortHotel
            let titleText = engine.tileDisplayTitle(for: wheel.tileId)
            let slotColors: [Color] = [
                Color(hex: "#EF4444"), Color(hex: "#F59E0B"), Color(hex: "#10B981"),
                Color(hex: "#3B82F6"), Color(hex: "#8B5CF6"), Color(hex: "#EC4899")
            ]

            richmanBubbleShell(
                persona: visitor.persona,
                title: isHotel
                    ? "🏨 \(lang == .zh ? "2格大旅馆 · 1–6 住店转盘!" : "2-Tile Hotel · 1–6 Stay Wheel!")"
                    : "🏬 \(lang == .zh ? "2格购物中心 · 1–6 消费转盘!" : "2-Tile Mall · 1–6 Spree Wheel!")"
            ) {
                Text(isHotel
                     ? (lang == .zh ? "\(visitor.name) 入住【\(titleText)】Lv.\(wheel.level)！每晚 $\(wheel.unitAmount) × 转盘 1–6 天" : "\(visitor.name) checks into \(titleText) Lv.\(wheel.level)! $\(wheel.unitAmount)/night × 1–6 days")
                     : (lang == .zh ? "\(visitor.name) 逛【\(titleText)】Lv.\(wheel.level)！基准 $\(wheel.unitAmount) × 转盘 1–6 倍" : "\(visitor.name) shops at \(titleText) Lv.\(wheel.level)! $\(wheel.unitAmount) × 1–6x spree"))
                    .font(.system(.caption, design: .rounded).weight(.black))
                    .foregroundStyle(CartoonPalette.inkSoft)

                // Authentic 6-Slot Colorful 1–6 Roulette Bar
                HStack(spacing: 6) {
                    ForEach(1...6, id: \.self) { num in
                        let active = wheel.spunValue == num
                        VStack(spacing: 1) {
                            Text("\(num)")
                                .font(.system(size: 18, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                            Text(isHotel ? (lang == .zh ? "天" : "d") : "×")
                                .font(.system(size: 9, weight: .black, design: .rounded))
                                .foregroundStyle(.white.opacity(0.9))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(slotColors[num - 1].opacity(active ? 1.0 : 0.45)))
                        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(active ? CartoonPalette.sunny : CartoonPalette.ink.opacity(0.45), lineWidth: active ? 3.5 : 1.4))
                        .scaleEffect(active ? 1.12 : 0.96)
                        .animation(.easeOut(duration: 0.08), value: wheel.spunValue)
                    }
                }
                .padding(.vertical, 4)

                if let rolled = wheel.spunValue, !wheel.isSpinning {
                    let total = wheel.unitAmount * rolled
                    Text(isHotel
                         ? (lang == .zh ? "🎯 转出 \(rolled) 天！住店 \(rolled) 回合 · 房费 $\(total)!" : "🎯 Rolled \(rolled) days! Stay \(rolled) turns · $\(total)!")
                         : (lang == .zh ? "🎯 转出 \(rolled) 倍！消费合计 $\(total)!" : "🎯 Rolled \(rolled)×! Total spree $\(total)!"))
                        .font(.system(.subheadline, design: .rounded).weight(.black))
                        .foregroundStyle(CartoonPalette.coral)
                } else if wheel.isSpinning {
                    Text(lang == .zh ? "🎰 1–6 命运转盘高速旋转中…" : "🎰 Spinning 1–6 Wheel…")
                        .font(.caption.weight(.black))
                        .foregroundStyle(Color(hex: "#D97706"))
                } else if !visitor.isAI {
                    Button(lang == .zh ? "🎰 转动 1–6 转盘！" : "🎰 Spin 1–6 Wheel!") {
                        engine.startAnimatedCommercialWheelSpin()
                    }
                    .buttonStyle(CartoonButtonStyle(fill: isHotel ? Color(hex: "#E11D48") : Color(hex: "#F59E0B")))
                } else {
                    Text(lang == .zh ? "\(visitor.name) 正在转动 1–6 转盘…" : "\(visitor.name) is spinning…")
                        .font(.caption.weight(.black))
                        .foregroundStyle(CartoonPalette.coral)
                }
            }

        case .auction:
            if let auc = engine.auction {
                let tile = BoardDefinition.tile(auc.tileId)
                let bidder = auc.currentBidderId.map { engine.players[$0] } ?? cur
                let minNext = max(10, auc.currentBid + 10)
                richmanBubbleShell(persona: bidder.persona, title: "🔨 \(lang == .zh ? "全镇拍卖" : "AUCTION"): \(tile.emoji) \(tile.name.text(lang))") {
                    Text(lang == .zh ? "当前最高价：$\(auc.currentBid) · 轮到 \(bidder.name) 举牌！" : "High Bid: $\(auc.currentBid) · \(bidder.name)'s turn!")
                        .font(.system(.subheadline, design: .rounded).weight(.black))
                        .foregroundStyle(CartoonPalette.coral)
                    if !bidder.isAI {
                        HStack(spacing: 8) {
                            Button("+10 ($\(minNext))") { _ = engine.placeAuctionBid(amount: minNext, by: bidder.id) }
                                .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.mint)).disabled(bidder.cash < minNext)
                            let p50 = max(minNext, auc.currentBid + 50)
                            Button("+50 ($\(p50))") { _ = engine.placeAuctionBid(amount: p50, by: bidder.id) }
                                .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.sky)).disabled(bidder.cash < p50)
                            Button(lang == .zh ? "放弃" : "Pass") { engine.passAuction(by: bidder.id) }
                                .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.coral))
                        }
                    }
                }
            }

        case .eventCardReveal(let card):
            richmanBubbleShell(persona: cur.persona, title: "\(card.emoji) \(card.title.text(lang))") {
                Text(card.subtitle.text(lang))
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(CartoonPalette.inkSoft)
                if !cur.isAI {
                    Button(lang == .zh ? "太棒了，继续！" : "Got it!") { engine.confirmEventCard() }
                        .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.coral))
                }
            }

        case .debtResolution(let debt):
            let debtor = engine.players[debt.debtorId]
            let shield = debt.isRent ? debtor.strategyCards.first(where: { $0.kind == .rentShield }) : nil
            let ownedAnchors = engine.uniqueOwnedPropertyIds(for: debtor.id)
            let shortfall = max(0, debt.amount - debtor.cash)

            richmanBubbleShell(persona: debtor.persona, title: "⚠️ \(lang == .zh ? "现金不足 · 拍卖地产抵债" : "Shortfall · Auction Land"): \(debt.reason.text(lang))") {
                Text(lang == .zh
                     ? "应付 $\(debt.amount)（现有现金 $\(debtor.cash)，还差 $\(shortfall)），请先拍卖名下土地或动用免租护盾！"
                     : "Owes $\(debt.amount) (cash $\(debtor.cash), short $\(shortfall)) — auction your land or use a Shield!")
                    .font(.system(.caption, design: .rounded).weight(.black))
                    .foregroundStyle(CartoonPalette.coral)

                if !debtor.isAI {
                    if !ownedAnchors.isEmpty && debtor.cash < debt.amount {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(ownedAnchors, id: \.self) { anchor in
                                    let val = engine.propertyLiquidationValue(for: anchor)
                                    Button {
                                        _ = engine.liquidateOrAuctionPropertyForDebt(tileId: anchor, by: debtor.id)
                                    } label: {
                                        Text("🔨 \(engine.tileDisplayTitle(for: anchor)) (+$\(val))")
                                            .font(.system(size: 11, weight: .black, design: .rounded))
                                    }
                                    .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.sunny, textColor: CartoonPalette.ink, cornerRadius: 11))
                                }
                            }
                        }
                    }

                    HStack(spacing: 8) {
                        if let shield {
                            Button(lang == .zh ? "🛡️ 免租护盾" : "🛡️ Shield") { _ = engine.playStrategyCard(cardId: shield.id, by: debtor.id) }
                                .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.mint))
                        }
                        if debtor.cash >= debt.amount {
                            Button(lang == .zh ? "✅ 支付 $\(debt.amount)" : "✅ Pay $\(debt.amount)") { engine.settlePendingDebtIfPossible() }
                                .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.sky))
                        } else {
                            Button(lang == .zh ? "💔 宣布破产" : "💔 Bankrupt") { engine.declareBankruptcy() }
                                .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.coral))
                        }
                    }
                } else {
                    Text(lang == .zh ? "🔨 \(debtor.name) 正在强制变卖/拍卖土地抵债…" : "🔨 \(debtor.name) is auctioning land to cover debt…")
                        .font(.caption.weight(.black))
                        .foregroundStyle(CartoonPalette.coral)
                }
            }

        case .incomingHumanTrade(let proposal):
            let fromP = engine.players[proposal.fromPlayerId]
            richmanBubbleShell(persona: fromP.persona, title: "🤝 \(fromP.name) \(lang == .zh ? "向你发来交易！" : "Sent a Trade Offer!")") {
                Text(engine.describeTradeSummary(proposal))
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(CartoonPalette.ink)
                HStack(spacing: 10) {
                    Button(lang == .zh ? "同意成交" : "Accept") {
                        _ = engine.executeTrade(proposal)
                        engine.phase = .postRoll
                    }.buttonStyle(CartoonButtonStyle(fill: CartoonPalette.mint))
                    Button(lang == .zh ? "拒绝" : "Decline") {
                        engine.phase = .postRoll
                    }.buttonStyle(CartoonButtonStyle(fill: CartoonPalette.coral))
                }
            }

        default:
            EmptyView()
        }
    }

    private func richmanBubbleShell<Content: View>(persona: AIPersona, title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 14) {
            CartoonAvatarView(persona: persona, size: 62, ringColor: CartoonPalette.sunny)
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.system(size: 17, weight: .black, design: .rounded))
                    .foregroundStyle(CartoonPalette.ink)
                content()
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: 560)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color(hex: "#FFFDF6")))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(CartoonPalette.sunny, lineWidth: 3.5))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(CartoonPalette.ink, lineWidth: 2))
        .shadow(color: CartoonPalette.ink.opacity(0.3), radius: 8, y: 6)
    }

    // MARK: - Full Town Feed Modal Sheet (Opened from Top News Ticker)

    private var townFeedSheet: some View {
        let lang = engine.language
        return NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(engine.feed) { item in
                        HStack(alignment: .top, spacing: 8) {
                            if let asset = item.avatarAsset {
                                Image(asset).resizable().scaledToFill().frame(width: 28, height: 28).clipShape(Circle())
                                    .overlay(Circle().stroke(CartoonPalette.ink, lineWidth: 1.5))
                            } else {
                                Text("📰").font(.subheadline).frame(width: 28, height: 28)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.speakerName).font(.caption.weight(.black)).foregroundStyle(Color(hex: item.accentHex))
                                Text(item.text).font(.subheadline.weight(.semibold)).foregroundStyle(CartoonPalette.ink)
                                if let reason = item.reasoning, !reason.isEmpty {
                                    Text("💭 \(reason)").font(.caption).foregroundStyle(CartoonPalette.inkSoft)
                                }
                            }
                            Spacer()
                        }
                        .padding(10)
                        .cartoonCard(fill: .white, cornerRadius: 14, strokeWidth: 1.6, shadowOffset: 2)
                    }
                }
                .padding(16)
            }
            .background(CartoonPalette.creamBg.ignoresSafeArea())
            .navigationTitle("📰 \(lang == .zh ? "小镇新闻与 AI 对话记录" : "Town News & AI Feed")")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(lang == .zh ? "关闭" : "Done") { showingFullFeed = false }.fontWeight(.bold)
                }
            }
        }
    }
}
