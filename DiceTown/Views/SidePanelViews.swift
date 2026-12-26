import SwiftUI

// MARK: - Right Side Tabletop Panel (iPad) & Stacked Modules

public struct SidePanelView: View {
    @EnvironmentObject var engine: GameEngine
    @EnvironmentObject var orchestrator: AgentOrchestrator

    let onOpenTrade: () -> Void
    let onOpenRules: () -> Void
    let onOpenCardPicker: (StrategyCardInstance) -> Void

    @State private var expandedFeedIds: Set<UUID> = []

    public init(
        onOpenTrade: @escaping () -> Void,
        onOpenRules: @escaping () -> Void,
        onOpenCardPicker: @escaping (StrategyCardInstance) -> Void
    ) {
        self.onOpenTrade = onOpenTrade
        self.onOpenRules = onOpenRules
        self.onOpenCardPicker = onOpenCardPicker
    }

    public var body: some View {
        VStack(spacing: 10) {
            topToolbar
            playersScoreboard
            if engine.config.strategyCardsEnabled {
                strategyCardHandTray
            }
            townFeedSection
        }
    }

    // MARK: - Top Compact Utility Bar

    private var topToolbar: some View {
        let lang = engine.language
        return HStack(spacing: 6) {
            Button {
                engine.playEffect(.popTap)
                orchestrator.stop()
                engine.returnToLobby()
            } label: {
                Image(systemName: "house.fill")
            }
            .buttonStyle(CartoonButtonStyle(fill: .white, textColor: CartoonPalette.ink, cornerRadius: 12))

            Button {
                engine.playEffect(.popTap)
                onOpenTrade()
            } label: {
                Label(lang == .zh ? "交易" : "Trade", systemImage: "arrow.left.arrow.right")
            }
            .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.mint, cornerRadius: 12))
            .disabled(engine.currentPlayer.isAI && !engine.isSpectatorMode)

            Button {
                engine.playEffect(.popTap)
                onOpenRules()
            } label: {
                Image(systemName: "book.fill")
            }
            .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.sky, cornerRadius: 12))

            Spacer()

            // Spectator / AI Speed & Pause Controls
            if engine.players.contains(where: \.isAI) {
                Button {
                    engine.isAIPaused.toggle()
                    if !engine.isAIPaused { orchestrator.scheduleIfNeeded(engine: engine) }
                } label: {
                    Image(systemName: engine.isAIPaused ? "play.fill" : "pause.fill")
                }
                .buttonStyle(CartoonButtonStyle(fill: engine.isAIPaused ? CartoonPalette.coral : CartoonPalette.sunny, textColor: engine.isAIPaused ? .white : CartoonPalette.ink, cornerRadius: 12))

                Button {
                    let speeds: [Double] = [1.0, 1.8, 3.0]
                    if let idx = speeds.firstIndex(where: { abs($0 - engine.aiSpeedMultiplier) < 0.1 }) {
                        engine.aiSpeedMultiplier = speeds[(idx + 1) % speeds.count]
                    } else {
                        engine.aiSpeedMultiplier = 1.0
                    }
                } label: {
                    Text(String(format: "%.0fx", engine.aiSpeedMultiplier))
                        .font(.system(size: 12, weight: .black, design: .rounded))
                }
                .buttonStyle(CartoonButtonStyle(fill: .white, textColor: CartoonPalette.ink, cornerRadius: 12))
            }

            Button {
                engine.soundEnabled.toggle()
            } label: {
                Image(systemName: engine.soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
            }
            .buttonStyle(CartoonButtonStyle(fill: .white, textColor: CartoonPalette.ink, cornerRadius: 12))

            Button {
                engine.language = engine.language == .zh ? .en : .zh
            } label: {
                Text(engine.language == .zh ? "EN" : "中")
                    .font(.system(size: 12, weight: .black, design: .rounded))
            }
            .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.sunny, textColor: CartoonPalette.ink, cornerRadius: 12))
        }
    }

    // MARK: - Tycoon Scoreboard Cards

    private var playersScoreboard: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
            ForEach(engine.players) { player in
                playerMiniCard(player)
            }
        }
    }

    private func playerMiniCard(_ player: PlayerState) -> some View {
        let isTurn = player.id == engine.currentPlayerIndex
        let ownedIds = engine.ownedTileIds(for: player.id)
        let worth = engine.netWorth(of: player.id)

        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 7) {
                CartoonAvatarView(persona: player.persona, size: 36, ringColor: Color(hex: player.persona.accentHex))
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 4) {
                        Text(player.name)
                            .font(.system(size: 12, weight: .black, design: .rounded))
                            .foregroundStyle(player.isBankrupt ? .gray : CartoonPalette.ink)
                            .lineLimit(1)
                        if player.control == .llmAgent {
                            Text("AI✨")
                                .font(.system(size: 8.5, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .background(Capsule().fill(CartoonPalette.grape))
                        }
                    }
                    HStack(spacing: 6) {
                        Text("$\(player.cash)")
                            .font(.system(size: 13.5, weight: .black, design: .rounded))
                            .foregroundStyle(player.isBankrupt ? .gray : Color(hex: "#0D9488"))
                        Text("∑$\(worth)")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundStyle(CartoonPalette.inkSoft)
                    }
                }
                Spacer(minLength: 0)
            }

            // Status pills + Owned color dots
            HStack(spacing: 4) {
                if player.isBankrupt {
                    Text(engine.language == .zh ? "已破产" : "Bankrupt")
                        .font(.system(size: 9.5, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(.gray))
                } else {
                    // Color group mini dots
                    HStack(spacing: 2.5) {
                        ForEach(ownedIds.prefix(9), id: \.self) { tid in
                            let t = BoardDefinition.tile(tid)
                            Circle()
                                .fill(t.colorGroup.map { Color(hex: $0.hexColor) } ?? CartoonPalette.inkSoft)
                                .frame(width: 7, height: 7)
                                .overlay(Circle().stroke(CartoonPalette.ink, lineWidth: 0.7))
                        }
                        if ownedIds.count > 9 {
                            Text("+\(ownedIds.count - 9)")
                                .font(.system(size: 8.5, weight: .bold, design: .rounded))
                                .foregroundStyle(CartoonPalette.inkSoft)
                        }
                    }
                    Spacer(minLength: 0)
                    if player.isInJail { Text("🫧").font(.caption2) }
                    if player.jailFreeCards > 0 { Text("🎟️\(player.jailFreeCards)").font(.system(size: 9, weight: .bold)) }
                    if player.hasRentShield { Text("🛡️").font(.caption2) }
                    if player.hasBuyoutBuff { Text("🏷️").font(.caption2) }
                    if player.fortuneSpriteTurns > 0 { Text("🧧\(player.fortuneSpriteTurns)").font(.system(size: 9, weight: .bold)) }
                    if player.frozenStayTurns > 0 { Text("🐌").font(.caption2) }
                }
            }
        }
        .padding(8)
        .cartoonCard(
            fill: player.isBankrupt ? Color(hex: "#F1ECE4") : (isTurn ? Color(hex: "#FFF9DC") : .white),
            cornerRadius: 15,
            strokeWidth: isTurn ? 2.8 : 1.8,
            shadowOffset: isTurn ? 4 : 2
        )
        .opacity(player.isBankrupt ? 0.65 : 1.0)
    }

    // MARK: - Richman Strategy Cards Hand Tray

    private var strategyCardHandTray: some View {
        let lang = engine.language
        let cur = engine.currentPlayer
        let canPlayNow = !cur.isAI && (engine.phase == .preRoll && !engine.usedStrategyCardThisTurn)

        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("🎴 \(lang == .zh ? "\(cur.name) 的道具卡 (\(cur.strategyCards.count)/5)" : "\(cur.name)'s Cards (\(cur.strategyCards.count)/5)")")
                    .font(.system(size: 12.5, weight: .black, design: .rounded))
                    .foregroundStyle(CartoonPalette.ink)
                Spacer()
                if engine.usedStrategyCardThisTurn {
                    Text(lang == .zh ? "本回合已出卡" : "Used this turn")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(CartoonPalette.inkSoft)
                } else if !cur.isAI && engine.phase == .preRoll {
                    Text(lang == .zh ? "掷骰前点击使用" : "Tap before rolling")
                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                        .foregroundStyle(CartoonPalette.coral)
                }
            }

            if cur.strategyCards.isEmpty {
                Text(lang == .zh ? "经过起点或阳光喷泉可抽取新道具卡！" : "Pass START or land on Sunny Fountain to draw cards!")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(CartoonPalette.inkSoft)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 8)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(cur.strategyCards) { card in
                            let reactiveShield: Bool = {
                                if card.kind == .rentShield, case .debtResolution(let d) = engine.phase, d.isRent, d.debtorId == cur.id {
                                    return true
                                }
                                return false
                            }()
                            let enabled = canPlayNow || reactiveShield

                            Button {
                                onOpenCardPicker(card)
                            } label: {
                                VStack(spacing: 3) {
                                    Text(card.kind.emoji)
                                        .font(.title3)
                                    Text(card.kind.title.text(lang))
                                        .font(.system(size: 10.5, weight: .black, design: .rounded))
                                        .foregroundStyle(CartoonPalette.ink)
                                        .lineLimit(1)
                                }
                                .frame(width: 82, height: 64)
                                .cartoonCard(
                                    fill: Color(hex: card.kind.accentHex).opacity(enabled ? 0.22 : 0.08),
                                    cornerRadius: 14,
                                    strokeWidth: enabled ? 2.2 : 1.4,
                                    shadowOffset: enabled ? 3 : 1
                                )
                            }
                            .buttonStyle(.plain)
                            .disabled(!enabled)
                            .opacity(enabled ? 1.0 : 0.55)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .padding(10)
        .cartoonCard(fill: Color(hex: "#FFFDF8"), cornerRadius: 16, strokeWidth: 2, shadowOffset: 3)
    }

    // MARK: - Town Feed & AI Diplomacy Log

    private var townFeedSection: some View {
        let lang = engine.language
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("💬 \(lang == .zh ? "小镇动态与 AI 谈判" : "Town Feed & AI Table Talk")")
                    .font(.system(size: 12.5, weight: .black, design: .rounded))
                    .foregroundStyle(CartoonPalette.ink)
                Spacer()
                if let tid = orchestrator.thinkingPlayerId, engine.players.indices.contains(tid) {
                    Text("\(engine.players[tid].persona.tokenEmoji) \(lang == .zh ? "思考中…" : "Thinking…")")
                        .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(CartoonPalette.coral)
                }
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 7) {
                    ForEach(engine.feed.prefix(30)) { item in
                        feedRow(item)
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .padding(10)
        .frame(maxHeight: .infinity)
        .cartoonCard(fill: .white, cornerRadius: 16, strokeWidth: 2, shadowOffset: 3)
    }

    private func feedRow(_ item: DiplomacyMessage) -> some View {
        let expanded = expandedFeedIds.contains(item.id)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top, spacing: 7) {
                if let asset = item.avatarAsset {
                    Image(asset)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 24, height: 24)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(CartoonPalette.ink, lineWidth: 1.4))
                } else {
                    Text("📣")
                        .font(.caption)
                        .frame(width: 24, height: 24)
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(item.speakerName)
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .foregroundStyle(Color(hex: item.accentHex))
                        if item.usedLLM {
                            Text("LLM")
                                .font(.system(size: 8.5, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .background(Capsule().fill(CartoonPalette.grape))
                        }
                        Spacer()
                        if item.reasoning != nil {
                            Button {
                                if expanded { expandedFeedIds.remove(item.id) }
                                else { expandedFeedIds.insert(item.id) }
                            } label: {
                                Text(expanded ? "▲" : "💭")
                                    .font(.system(size: 10))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Text(item.text)
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(CartoonPalette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if expanded, let reason = item.reasoning, !reason.isEmpty {
                Text("💭 \(reason)")
                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                    .foregroundStyle(CartoonPalette.inkSoft)
                    .padding(6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color(hex: "#F5F3FF")))
            }
        }
        .padding(7)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(item.playerId == nil ? Color(hex: "#FFFBF0") : Color(hex: "#F7FAFF"))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(CartoonPalette.ink.opacity(0.18), lineWidth: 1)
        )
    }
}

// MARK: - Property Deed Inspector & Management Sheet

public struct TileDeedSheet: View {
    @EnvironmentObject var engine: GameEngine
    let tileId: Int
    @Environment(\.dismiss) private var dismiss

    public init(tileId: Int) {
        self.tileId = tileId
    }

    public var body: some View {
        let tile = BoardDefinition.tile(tileId)
        let prop = engine.ownership[tileId]
        let lang = engine.language
        let curId = engine.currentPlayerIndex
        let isOwnerActive = prop?.ownerId == curId && !engine.players[curId].isAI

        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    // Deed Header Banner
                    VStack(spacing: 6) {
                        Text(tile.emoji).font(.system(size: 46))
                        Text(tile.name.text(lang))
                            .font(.system(size: 24, weight: .black, design: .rounded))
                            .foregroundStyle(tile.colorGroup != nil ? .white : CartoonPalette.ink)
                        if let g = tile.colorGroup {
                            Text(g.localizedName.text(lang))
                                .font(.system(.caption, design: .rounded).weight(.heavy))
                                .foregroundStyle(.white.opacity(0.92))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(tile.colorGroup.map { Color(hex: $0.hexColor) } ?? CartoonPalette.sunny.opacity(0.5))
                    )
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(CartoonPalette.ink, lineWidth: 2.5))

                    // Owner & Status Card
                    HStack {
                        if let prop {
                            let owner = engine.players[prop.ownerId]
                            CartoonAvatarView(persona: owner.persona, size: 40)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(lang == .zh ? "地主：\(owner.name)" : "Owner: \(owner.name)")
                                    .font(.system(.subheadline, design: .rounded).weight(.black))
                                    .foregroundStyle(CartoonPalette.ink)
                                if prop.isMortgaged {
                                    Text(lang == .zh ? "状态：已抵押（免收租金）" : "Status: Mortgaged ($0 rent)")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(CartoonPalette.coral)
                                } else if prop.houses > 0 {
                                    BuildingStripView(houses: prop.houses, compact: false)
                                } else {
                                    Text(lang == .zh ? "状态：未建房" : "Status: Unimproved")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(CartoonPalette.inkSoft)
                                }
                            }
                        } else if tile.isOwnable {
                            Text("🏷️ \(lang == .zh ? "待售空地 · 售价 $\(tile.price)" : "Available Land · Price $\(tile.price)")")
                                .font(.system(.subheadline, design: .rounded).weight(.black))
                                .foregroundStyle(CartoonPalette.mint)
                        } else {
                            Text(specialTileDescription(tile, lang: lang))
                                .font(.system(.subheadline, design: .rounded).weight(.bold))
                                .foregroundStyle(CartoonPalette.ink)
                        }
                        Spacer()
                    }
                    .padding(12)
                    .cartoonCard(fill: .white, cornerRadius: 16, strokeWidth: 2, shadowOffset: 3)

                    // Rent Schedule Table
                    if tile.kind == .property && tile.rents.count >= 6 {
                        VStack(spacing: 7) {
                            deedRow(lang == .zh ? "基础租金（集齐色组翻倍）" : "Base Rent (2× Full Set)", "$\(tile.rents[0]) / $\(tile.rents[0] * 2)")
                            deedRow("🏠 × 1", "$\(tile.rents[1])")
                            deedRow("🏠 × 2", "$\(tile.rents[2])")
                            deedRow("🏠 × 3", "$\(tile.rents[3])")
                            deedRow("🏠 × 4", "$\(tile.rents[4])")
                            deedRow("🏨 \(lang == .zh ? "豪华大酒店" : "Grand Hotel")", "$\(tile.rents[5])", highlight: true)
                            Divider()
                            deedRow(lang == .zh ? "每栋建房费用" : "House / Hotel Cost", "$\(tile.houseCost)")
                            deedRow(lang == .zh ? "抵押借款 / 赎回费" : "Mortgage / Unmortgage", "$\(tile.mortgageValue) / $\(tile.unmortgageCost)")
                        }
                        .padding(14)
                        .cartoonCard(fill: Color(hex: "#FFFDF6"), cornerRadius: 16, strokeWidth: 2, shadowOffset: 3)
                    } else if tile.kind == .transit {
                        VStack(spacing: 7) {
                            deedRow(lang == .zh ? "拥有 1 座交通站" : "1 Station Owned", "$25")
                            deedRow(lang == .zh ? "拥有 2 座交通站" : "2 Stations Owned", "$50")
                            deedRow(lang == .zh ? "拥有 3 座交通站" : "3 Stations Owned", "$100")
                            deedRow(lang == .zh ? "拥有全部 4 座交通站" : "All 4 Stations", "$200", highlight: true)
                            Divider()
                            deedRow(lang == .zh ? "抵押借款 / 赎回费" : "Mortgage / Unmortgage", "$\(tile.mortgageValue) / $\(tile.unmortgageCost)")
                        }
                        .padding(14)
                        .cartoonCard(fill: Color(hex: "#FFFDF6"), cornerRadius: 16, strokeWidth: 2, shadowOffset: 3)
                    } else if tile.kind == .utility {
                        VStack(spacing: 7) {
                            deedRow(lang == .zh ? "拥有 1 处公共设施" : "1 Utility Owned", lang == .zh ? "骰子点数 × 4" : "4 × Dice Roll")
                            deedRow(lang == .zh ? "拥有 2 处公共设施" : "Both Utilities Owned", lang == .zh ? "骰子点数 × 10" : "10 × Dice Roll", highlight: true)
                            Divider()
                            deedRow(lang == .zh ? "抵押借款 / 赎回费" : "Mortgage / Unmortgage", "$\(tile.mortgageValue) / $\(tile.unmortgageCost)")
                        }
                        .padding(14)
                        .cartoonCard(fill: Color(hex: "#FFFDF6"), cornerRadius: 16, strokeWidth: 2, shadowOffset: 3)
                    }

                    // Owner Management Buttons
                    if isOwnerActive {
                        VStack(spacing: 10) {
                            HStack(spacing: 10) {
                                Button {
                                    engine.buildHouse(on: tileId, by: curId)
                                } label: {
                                    Label(
                                        (prop?.houses ?? 0) == 4
                                            ? (lang == .zh ? "升级酒店 ($\(tile.houseCost))" : "Build Hotel ($\(tile.houseCost))")
                                            : (lang == .zh ? "建造小屋 ($\(tile.houseCost))" : "Build House ($\(tile.houseCost))"),
                                        systemImage: "house.fill"
                                    )
                                    .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(CartoonButtonStyle(fill: engine.canBuildHouse(on: tileId, by: curId) ? CartoonPalette.mint : .gray))
                                .disabled(!engine.canBuildHouse(on: tileId, by: curId))

                                Button {
                                    engine.sellHouse(on: tileId, by: curId)
                                } label: {
                                    Label(lang == .zh ? "拆售 (+$\(tile.houseCost / 2))" : "Sell (+$\(tile.houseCost / 2))", systemImage: "hammer.fill")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(CartoonButtonStyle(fill: engine.canSellHouse(on: tileId, by: curId) ? CartoonPalette.sunny : .gray, textColor: CartoonPalette.ink))
                                .disabled(!engine.canSellHouse(on: tileId, by: curId))
                            }

                            if prop?.isMortgaged == true {
                                Button {
                                    engine.unmortgageProperty(tileId: tileId, by: curId)
                                } label: {
                                    Label(lang == .zh ? "赎回地契 ($\(tile.unmortgageCost))" : "Unmortgage ($\(tile.unmortgageCost))", systemImage: "lock.open.fill")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(CartoonButtonStyle(fill: engine.canUnmortgage(tileId: tileId, by: curId) ? CartoonPalette.sky : .gray))
                                .disabled(!engine.canUnmortgage(tileId: tileId, by: curId))
                            } else {
                                Button {
                                    engine.mortgageProperty(tileId: tileId, by: curId)
                                } label: {
                                    Label(lang == .zh ? "抵押借款 (+$\(tile.mortgageValue))" : "Mortgage (+$\(tile.mortgageValue))", systemImage: "banknote.fill")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(CartoonButtonStyle(fill: engine.canMortgage(tileId: tileId, by: curId) ? CartoonPalette.coral : .gray))
                                .disabled(!engine.canMortgage(tileId: tileId, by: curId))
                            }
                        }
                    }
                }
                .padding(18)
            }
            .background(CartoonPalette.creamBg.ignoresSafeArea())
            .navigationTitle(lang == .zh ? "地契详情" : "Property Deed")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(lang == .zh ? "完成" : "Done") { dismiss() }
                        .fontWeight(.bold)
                }
            }
        }
    }

    private func deedRow(_ left: String, _ right: String, highlight: Bool = false) -> some View {
        HStack {
            Text(left)
                .font(.system(.subheadline, design: .rounded).weight(highlight ? .black : .bold))
                .foregroundStyle(highlight ? CartoonPalette.coral : CartoonPalette.ink)
            Spacer()
            Text(right)
                .font(.system(.subheadline, design: .rounded).weight(.black))
                .foregroundStyle(highlight ? CartoonPalette.coral : CartoonPalette.ink)
        }
    }

    private func specialTileDescription(_ tile: BoardTile, lang: AppLanguage) -> String {
        switch tile.kind {
        case .go:          return lang == .zh ? "经过可领 $200 工资，精准落脚再奖 $100 并抽道具卡！" : "Collect $200 passing START (+$100 exact landing bonus & card)!"
        case .jail:        return lang == .zh ? "路过只是参观；入屋后可掷豹子、缴 $50 或用通行证离开。" : "Just visiting! If in Jail: roll doubles, pay $50, or use Free Pass."
        case .freeParking: return lang == .zh ? "免费休息区！开启奖池时可领走累计税费并抽 1 张道具卡。" : "Free rest spot! Collects accumulated Tax Jackpot + 1 Strategy Card."
        case .goToJail:    return lang == .zh ? "巡逻警官请你直接前往泡泡小憩所休息一会！" : "Town Patrol sends you straight to Bubble Jail!"
        case .tax:         return lang == .zh ? "缴纳 $\(tile.taxAmount) 小镇税费（财神附身期间免缴）。" : "Pay $\(tile.taxAmount) town tax (waived under Fortune Sprite)."
        case .chance:      return lang == .zh ? "抽取一张幸运奇遇卡，惊喜或冒险等你来！" : "Draw a Lucky Chance card for surprises and twists!"
        case .treasure:    return lang == .zh ? "开启小镇宝藏箱，收获分红、红包或通行证！" : "Open a Town Treasure card for bonuses or passes!"
        default:           return ""
        }
    }
}

// MARK: - Interactive Strategy Card Target Picker Sheet

public struct StrategyCardUseSheet: View {
    @EnvironmentObject var engine: GameEngine
    let card: StrategyCardInstance
    @Environment(\.dismiss) private var dismiss

    @State private var selectedRemoteSteps: Int = 6
    @State private var selectedRoadblockOffset: Int = 4
    @State private var selectedTargetPlayerId: Int = 0

    public init(card: StrategyCardInstance) {
        self.card = card
    }

    public var body: some View {
        let lang = engine.language
        let pid = engine.currentPlayerIndex
        let rivals = engine.activePlayers.filter { $0.id != pid }

        NavigationStack {
            VStack(spacing: 16) {
                VStack(spacing: 8) {
                    Text(card.kind.emoji).font(.system(size: 56))
                    Text(card.kind.title.text(lang))
                        .font(.system(size: 24, weight: .black, design: .rounded))
                        .foregroundStyle(CartoonPalette.ink)
                    Text(card.kind.detail.text(lang))
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(CartoonPalette.inkSoft)
                        .multilineTextAlignment(.center)
                }
                .padding(16)
                .frame(maxWidth: .infinity)
                .cartoonCard(fill: Color(hex: card.kind.accentHex).opacity(0.18), cornerRadius: 20, strokeWidth: 2.4, shadowOffset: 4)

                // Card-specific target controls
                if card.kind == .remoteDice {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(lang == .zh ? "选择精准前进格数（1–12）：" : "Pick exact roll total (1–12):")
                            .font(.system(.subheadline, design: .rounded).weight(.black))
                            .foregroundStyle(CartoonPalette.ink)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                            ForEach(1...12, id: \.self) { step in
                                let targetTile = BoardDefinition.tile((engine.players[pid].position + step) % BoardDefinition.tileCount)
                                Button {
                                    selectedRemoteSteps = step
                                } label: {
                                    VStack(spacing: 2) {
                                        Text("\(step)")
                                            .font(.system(.headline, design: .rounded).weight(.black))
                                        Text(targetTile.emoji)
                                            .font(.caption)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .cartoonCard(
                                        fill: selectedRemoteSteps == step ? CartoonPalette.sunny : .white,
                                        cornerRadius: 12,
                                        strokeWidth: selectedRemoteSteps == step ? 2.4 : 1.5,
                                        shadowOffset: 2
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        let preview = BoardDefinition.tile((engine.players[pid].position + selectedRemoteSteps) % BoardDefinition.tileCount)
                        Text(lang == .zh ? "将落脚：\(preview.emoji) \(preview.name.zh)" : "Landing on: \(preview.emoji) \(preview.name.en)")
                            .font(.system(.subheadline, design: .rounded).weight(.black))
                            .foregroundStyle(CartoonPalette.coral)
                    }
                } else if card.kind == .roadblock {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(lang == .zh ? "选择放置路障的地块（前方 1–10 格）：" : "Place roadblock (1–10 tiles ahead):")
                            .font(.system(.subheadline, design: .rounded).weight(.black))
                            .foregroundStyle(CartoonPalette.ink)
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                            ForEach(1...10, id: \.self) { offset in
                                let tid = (engine.players[pid].position + offset) % BoardDefinition.tileCount
                                let t = BoardDefinition.tile(tid)
                                Button {
                                    selectedRoadblockOffset = offset
                                } label: {
                                    HStack(spacing: 6) {
                                        Text("+\(offset)").font(.caption.weight(.black)).foregroundStyle(CartoonPalette.coral)
                                        Text(t.emoji)
                                        Text(t.shortName.text(lang)).font(.caption.weight(.bold)).foregroundStyle(CartoonPalette.ink)
                                        Spacer()
                                    }
                                    .padding(8)
                                    .cartoonCard(
                                        fill: selectedRoadblockOffset == offset ? Color(hex: "#FFF1D6") : .white,
                                        cornerRadius: 12,
                                        strokeWidth: selectedRoadblockOffset == offset ? 2.4 : 1.4,
                                        shadowOffset: 2
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                } else if card.kind == .stayCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(lang == .zh ? "选择要原地停留的对手：" : "Choose rival to freeze on their tile:")
                            .font(.system(.subheadline, design: .rounded).weight(.black))
                            .foregroundStyle(CartoonPalette.ink)
                        ForEach(rivals) { rival in
                            let standing = BoardDefinition.tile(rival.position)
                            Button {
                                selectedTargetPlayerId = rival.id
                            } label: {
                                HStack(spacing: 10) {
                                    CartoonAvatarView(persona: rival.persona, size: 36)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(rival.name).font(.subheadline.weight(.black)).foregroundStyle(CartoonPalette.ink)
                                        Text("\(standing.emoji) \(standing.name.text(lang))")
                                            .font(.caption.weight(.bold)).foregroundStyle(CartoonPalette.inkSoft)
                                    }
                                    Spacer()
                                    if selectedTargetPlayerId == rival.id {
                                        Image(systemName: "checkmark.circle.fill").foregroundStyle(CartoonPalette.mint)
                                    }
                                }
                                .padding(10)
                                .cartoonCard(
                                    fill: selectedTargetPlayerId == rival.id ? Color(hex: "#FFF0F6") : .white,
                                    cornerRadius: 14, strokeWidth: 2, shadowOffset: 2
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Spacer()

                Button {
                    let rbTile = (engine.players[pid].position + selectedRoadblockOffset) % BoardDefinition.tileCount
                    let ok = engine.playStrategyCard(
                        cardId: card.id,
                        by: pid,
                        remoteTotal: card.kind == .remoteDice ? selectedRemoteSteps : nil,
                        roadblockTileId: card.kind == .roadblock ? rbTile : nil,
                        targetPlayerId: card.kind == .stayCard ? (rivals.contains(where: { $0.id == selectedTargetPlayerId }) ? selectedTargetPlayerId : rivals.first?.id) : nil
                    )
                    if ok { dismiss() }
                } label: {
                    Text(lang == .zh ? "立刻发动道具卡！" : "Play Strategy Card!")
                        .font(.system(.headline, design: .rounded).weight(.black))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
                .buttonStyle(CartoonButtonStyle(fill: Color(hex: card.kind.accentHex), cornerRadius: 16))
            }
            .padding(20)
            .background(CartoonPalette.creamBg.ignoresSafeArea())
            .navigationTitle(lang == .zh ? "使用道具卡" : "Play Card")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(lang == .zh ? "取消" : "Cancel") { dismiss() }
                }
            }
            .onAppear {
                if let firstRival = rivals.first {
                    selectedTargetPlayerId = firstRival.id
                }
            }
        }
    }
}
