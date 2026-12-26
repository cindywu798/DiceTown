import SwiftUI

/// Cheerful cartoon hand-drawn match setup lobby supporting Classic Monopoly vs Richman 4 Fun HD Mode,
/// Playground Mini-Games shortcut, customizable 2–4 seats, and optional per-seat BYO LLM setup.
public struct LobbyView: View {
    @EnvironmentObject var engine: GameEngine

    @State private var selectedPreset: MatchPreset = .soloVs3AI
    @State private var seats: [SeatSetup] = GameEngine.defaultSeats(for: .soloVs3AI, language: .zh)
    @State private var draftConfig: GameConfig = GameConfig()
    @State private var editingLLMSeatIndex: Int? = nil
    @State private var showingRules: Bool = false
    @State private var showingPlayground: Bool = false

    public init() {}

    public var body: some View {
        ZStack {
            LinearGradient(
                colors: [CartoonPalette.creamBg, CartoonPalette.mintBg],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 18) {
                    headerBanner
                    gameModePicker
                    presetSelector
                    rulesToggleStrip
                    seatsSection
                    startButtonBar
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
                .frame(maxWidth: 1040)
                .frame(maxWidth: .infinity)
            }
        }
        .sheet(isPresented: $showingRules) {
            RulesGuideSheet()
                .environmentObject(engine)
        }
        .sheet(isPresented: $showingPlayground) {
            PlaygroundHubSheet()
                .environmentObject(engine)
        }
        .sheet(item: llmSeatBinding) { wrapper in
            AgentSetupSheet(seat: $seats[wrapper.index])
                .environmentObject(engine)
        }
    }

    private struct SeatIndexWrapper: Identifiable {
        let index: Int
        var id: Int { index }
    }

    private var llmSeatBinding: Binding<SeatIndexWrapper?> {
        Binding(
            get: { editingLLMSeatIndex.map { SeatIndexWrapper(index: $0) } },
            set: { editingLLMSeatIndex = $0?.index }
        )
    }

    private var headerBanner: some View {
        let lang = engine.language
        return HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(CartoonPalette.sunny)
                    .frame(width: 68, height: 68)
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(CartoonPalette.ink, lineWidth: 2.8))
                CartoonDieView(value: 5, pipColor: CartoonPalette.coral, size: 46)
                    .rotationEffect(.degrees(-8))
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(lang == .zh ? "骰子小镇 · DiceTown" : "DiceTown · Cartoon Richman")
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .foregroundStyle(CartoonPalette.ink)
                Text(lang == .zh
                     ? "手绘卡通大富翁 · 欢乐 4 Fun 模式（神明/股市/卡片屋/小游戏）+ 经典地产模式"
                     : "Cartoon Tabletop · Richman 4 Fun HD (Spirits/Stocks/Card Shop/Mini-Games) + Classic Monopoly")
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(CartoonPalette.inkSoft)
            }

            Spacer()

            HStack(spacing: 8) {
                Button {
                    engine.playEffect(.popTap)
                    showingPlayground = true
                } label: {
                    Label(lang == .zh ? "游乐场" : "Playground", systemImage: "gamecontroller.fill")
                }
                .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.berry))

                Button {
                    engine.playEffect(.popTap)
                    showingRules = true
                } label: {
                    Label(lang == .zh ? "百科" : "Rules", systemImage: "book.fill")
                }
                .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.sky))

                Button {
                    engine.playEffect(.popTap)
                    engine.language = engine.language == .zh ? .en : .zh
                    seats = GameEngine.defaultSeats(for: selectedPreset, language: engine.language)
                } label: {
                    Text(engine.language == .zh ? "EN" : "中文")
                }
                .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.sunny, textColor: CartoonPalette.ink))
            }
        }
        .padding(16)
        .cartoonCard(fill: .white, cornerRadius: 24, strokeWidth: 2.6, shadowOffset: 5)
    }

    private var gameModePicker: some View {
        let lang = engine.language
        return VStack(alignment: .leading, spacing: 10) {
            Text(lang == .zh ? "1. 选择大富翁版本模式" : "1. Choose Game Edition")
                .font(.system(.headline, design: .rounded).weight(.black))
                .foregroundStyle(CartoonPalette.ink)

            HStack(spacing: 12) {
                ForEach(GameMode.allCases) { mode in
                    let active = draftConfig.gameMode == mode
                    Button {
                        engine.playEffect(.popTap)
                        draftConfig.gameMode = mode
                        if mode == .richmanFunHD {
                            draftConfig.strategyCardsEnabled = true
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(mode.badge)
                                    .font(.system(size: 10.5, weight: .black, design: .rounded))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 8).padding(.vertical, 3)
                                    .background(Capsule().fill(mode == .richmanFunHD ? CartoonPalette.coral : CartoonPalette.sky))
                                Spacer()
                                if active {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.title3)
                                        .foregroundStyle(CartoonPalette.mint)
                                }
                            }
                            Text(mode.title.text(lang))
                                .font(.system(.title3, design: .rounded).weight(.black))
                                .foregroundStyle(CartoonPalette.ink)
                            Text(mode.subtitle.text(lang))
                                .font(.system(.caption, design: .rounded).weight(.bold))
                                .foregroundStyle(CartoonPalette.inkSoft)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .cartoonCard(
                            fill: active ? (mode == .richmanFunHD ? Color(hex: "#FFF1F5") : Color(hex: "#EFF6FF")) : .white,
                            cornerRadius: 18,
                            strokeWidth: active ? 2.8 : 1.8,
                            shadowOffset: active ? 4 : 2
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var presetSelector: some View {
        let lang = engine.language
        return VStack(alignment: .leading, spacing: 10) {
            Text(lang == .zh ? "2. 选择对战人数与方式" : "2. Choose Match Preset")
                .font(.system(.headline, design: .rounded).weight(.black))
                .foregroundStyle(CartoonPalette.ink)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 12)], spacing: 12) {
                ForEach(MatchPreset.allCases, id: \.self) { preset in
                    let active = selectedPreset == preset
                    Button {
                        engine.playEffect(.popTap)
                        selectedPreset = preset
                        seats = GameEngine.defaultSeats(for: preset, language: lang)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(presetIcon(preset))
                                Text(preset.title.text(lang))
                                    .font(.system(.subheadline, design: .rounded).weight(.black))
                                    .foregroundStyle(CartoonPalette.ink)
                                Spacer()
                                if active {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(CartoonPalette.mint)
                                }
                            }
                            Text(preset.subtitle.text(lang))
                                .font(.system(.caption, design: .rounded).weight(.semibold))
                                .foregroundStyle(CartoonPalette.inkSoft)
                                .multilineTextAlignment(.leading)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .cartoonCard(
                            fill: active ? Color(hex: "#FFF7D6") : .white,
                            cornerRadius: 16,
                            strokeWidth: active ? 2.6 : 1.8,
                            shadowOffset: active ? 4 : 2
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func presetIcon(_ p: MatchPreset) -> String {
        switch p {
        case .soloVs3AI: return "🌟"
        case .quickDuel: return "⚡️"
        case .passAndPlay: return "🎉"
        case .allAIArena: return "🤖"
        }
    }

    private var rulesToggleStrip: some View {
        let lang = engine.language
        return VStack(alignment: .leading, spacing: 10) {
            Text(lang == .zh ? "3. 玩法参数" : "3. Tabletop Rules")
                .font(.system(.headline, design: .rounded).weight(.black))
                .foregroundStyle(CartoonPalette.ink)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 12)], spacing: 12) {
                if !draftConfig.isRichmanFunHD {
                    toggleTile(
                        emoji: "🎴",
                        title: lang == .zh ? "策略道具卡模式" : "Strategy Cards Mode",
                        subtitle: lang == .zh ? "开启遥控骰子、路障、均富卡、免租护盾" : "Remote Dice, Roadblocks, Equalize Cash & Rent Shield",
                        isOn: $draftConfig.strategyCardsEnabled,
                        tint: Color(hex: "#FFF0F6")
                    )
                }

                toggleTile(
                    emoji: "⛲️",
                    title: lang == .zh ? "阳光喷泉奖池" : "Sunny Fountain Jackpot",
                    subtitle: lang == .zh ? "税费与罚款汇聚到免费停车格，踩中全额抱走" : "Taxes & fines pool into Sunny Fountain for lucky winners",
                    isOn: $draftConfig.freeParkingJackpot,
                    tint: Color(hex: "#ECFDF5")
                )

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("💰 \(lang == .zh ? "初始现金" : "Starting Cash")")
                            .font(.system(.subheadline, design: .rounded).weight(.black))
                            .foregroundStyle(CartoonPalette.ink)
                        Text(draftConfig.isRichmanFunHD
                             ? (lang == .zh ? "另附 $1000 银行存款 + 60 点券" : "+$1000 Bank Deposit & 60 Point Tickets")
                             : (lang == .zh ? "标准 $1500 或土豪局 $2500" : "Classic $1500 or Turbo $2500"))
                            .font(.system(.caption, design: .rounded).weight(.semibold))
                            .foregroundStyle(CartoonPalette.inkSoft)
                    }
                    Spacer()
                    Picker("", selection: $draftConfig.startingCash) {
                        Text("$1500").tag(1500)
                        Text("$2000").tag(2000)
                        Text("$2500").tag(2500)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 175)
                }
                .padding(12)
                .cartoonCard(fill: Color(hex: "#FEFCE8"), cornerRadius: 16, strokeWidth: 2, shadowOffset: 3)
            }
        }
    }

    private func toggleTile(emoji: String, title: String, subtitle: String, isOn: Binding<Bool>, tint: Color) -> some View {
        Toggle(isOn: isOn) {
            HStack(spacing: 10) {
                Text(emoji).font(.title2)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(.subheadline, design: .rounded).weight(.black)).foregroundStyle(CartoonPalette.ink)
                    Text(subtitle).font(.system(.caption, design: .rounded).weight(.semibold)).foregroundStyle(CartoonPalette.inkSoft)
                }
            }
        }
        .tint(CartoonPalette.mint)
        .padding(12)
        .cartoonCard(fill: isOn.wrappedValue ? tint : .white, cornerRadius: 16, strokeWidth: 2, shadowOffset: 3)
    }

    private var seatsSection: some View {
        let lang = engine.language
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(lang == .zh ? "4. 萌系大亨座位（\(seats.count) 人）" : "4. Cartoon Tycoon Seats (\(seats.count))")
                    .font(.system(.headline, design: .rounded).weight(.black))
                    .foregroundStyle(CartoonPalette.ink)
                Spacer()
                if seats.count < 4 {
                    Button {
                        engine.playEffect(.popTap)
                        let used = Set(seats.map(\.persona))
                        let nextPersona = AIPersona.allCases.first(where: { !used.contains($0) }) ?? .duck
                        seats.append(SeatSetup(id: seats.count, name: nextPersona.defaultName.text(lang), control: .localAI, persona: nextPersona, difficulty: .tactician))
                    } label: {
                        Label(lang == .zh ? "添加座位" : "Add Seat", systemImage: "plus")
                    }
                    .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.mint, cornerRadius: 12))
                }
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 225), spacing: 12)], spacing: 12) {
                ForEach(seats.indices, id: \.self) { idx in
                    seatCard(index: idx)
                }
            }
        }
    }

    private func seatCard(index: Int) -> some View {
        let lang = engine.language
        let seat = seats[index]
        return VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    engine.playEffect(.popTap)
                    let all = AIPersona.allCases
                    if let cur = all.firstIndex(of: seat.persona) {
                        let next = all[(cur + 1) % all.count]
                        seats[index].persona = next
                        if seats[index].control != .human {
                            seats[index].name = next.defaultName.text(lang)
                        }
                    }
                } label: {
                    CartoonAvatarView(persona: seat.persona, size: 54)
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 3) {
                    TextField(lang == .zh ? "角色昵称" : "Name", text: $seats[index].name)
                        .font(.system(.subheadline, design: .rounded).weight(.black))
                        .foregroundStyle(CartoonPalette.ink)
                    Text(seat.persona.tagline.text(lang))
                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        .foregroundStyle(CartoonPalette.inkSoft)
                        .lineLimit(1)
                }

                if seats.count > 2 {
                    Button {
                        engine.playEffect(.popTap)
                        seats.remove(at: index)
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(CartoonPalette.inkSoft)
                    }
                    .buttonStyle(.plain)
                }
            }

            Picker("", selection: $seats[index].control) {
                ForEach(SeatControl.allCases, id: \.self) { ctrl in
                    Text(ctrl.localizedLabel.text(lang)).tag(ctrl)
                }
            }
            .pickerStyle(.segmented)

            if seat.control == .localAI {
                Picker("", selection: $seats[index].difficulty) {
                    ForEach(AIDifficulty.allCases, id: \.self) { diff in
                        Text(diff.localizedLabel.text(lang)).tag(diff)
                    }
                }
                .pickerStyle(.segmented)
            } else if seat.control == .llmAgent {
                Button {
                    editingLLMSeatIndex = index
                } label: {
                    HStack {
                        Image(systemName: "sparkles")
                        Text("\(seat.llmConfig.provider.displayName) · \(seat.llmConfig.modelName)").lineLimit(1)
                        Spacer()
                        Image(systemName: "slider.horizontal.3")
                    }
                    .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                }
                .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.grape, cornerRadius: 10))
            } else {
                Text(lang == .zh ? "👆 点击头像可切换萌系角色" : "👆 Tap avatar to switch mascot")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(CartoonPalette.inkSoft)
                    .padding(.vertical, 4)
            }
        }
        .padding(12)
        .cartoonCard(fill: .white, cornerRadius: 18, strokeWidth: 2.2, shadowOffset: 4)
    }

    private var startButtonBar: some View {
        let lang = engine.language
        return Button {
            engine.startMatch(seats: seats, config: draftConfig)
        } label: {
            HStack(spacing: 10) {
                Text(draftConfig.isRichmanFunHD ? "✨" : "🎲").font(.title2)
                Text(draftConfig.isRichmanFunHD
                     ? (lang == .zh ? "开启欢乐大富翁 4 Fun 之旅！" : "Start Richman 4 Fun HD Match!")
                     : (lang == .zh ? "开启经典大富翁之旅！" : "Start Classic Monopoly Match!"))
                    .font(.system(size: 20, weight: .black, design: .rounded))
                Image(systemName: "arrow.right.circle.fill").font(.title3)
            }
            .frame(maxWidth: 460)
            .padding(.vertical, 6)
        }
        .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.coral, cornerRadius: 20))
        .padding(.top, 4)
    }
}
