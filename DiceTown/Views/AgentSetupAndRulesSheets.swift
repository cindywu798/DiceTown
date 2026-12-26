import SwiftUI

// MARK: - BYO LLM Agent Configuration Sheet

public struct AgentSetupSheet: View {
    @EnvironmentObject var engine: GameEngine
    @Binding var seat: SeatSetup
    @Environment(\.dismiss) private var dismiss

    @State private var apiKeyInput: String = ""
    @State private var testStatus: String = ""
    @State private var isTesting: Bool = false

    public init(seat: Binding<SeatSetup>) {
        self._seat = seat
    }

    public var body: some View {
        let lang = engine.language
        NavigationStack {
            Form {
                Section(lang == .zh ? "模型提供商（可选进阶功能）" : "LLM Provider (Optional BYO Key)") {
                    Picker(lang == .zh ? "服务商" : "Provider", selection: $seat.llmConfig.provider) {
                        ForEach(LLMProvider.allCases) { p in
                            Text(p.displayName).tag(p)
                        }
                    }
                    .onChange(of: seat.llmConfig.provider) { newProvider in
                        seat.llmConfig.modelName = newProvider.defaultModel
                        if newProvider == .customOpenAI {
                            seat.llmConfig.customEndpoint = newProvider.defaultEndpoint
                        }
                        apiKeyInput = KeychainStore.load(account: seat.llmConfig.keychainAccountID) ?? ""
                    }

                    TextField(lang == .zh ? "模型名称" : "Model Name", text: $seat.llmConfig.modelName)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)

                    if seat.llmConfig.provider == .customOpenAI {
                        TextField("Endpoint URL", text: $seat.llmConfig.customEndpoint)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                    }

                    SecureField(lang == .zh ? "API Key（仅保存在本机 Keychain）" : "API Key (Stored only in iOS Keychain)", text: $apiKeyInput)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                }

                Section(lang == .zh ? "自定义角色性格提示词（留空则使用默认萌系人设）" : "Custom Persona Prompt (Optional)") {
                    TextEditor(text: $seat.llmConfig.customPrompt)
                        .frame(minHeight: 80)
                }

                Section {
                    Button {
                        KeychainStore.save(key: apiKeyInput, account: seat.llmConfig.keychainAccountID)
                        Task {
                            isTesting = true
                            testStatus = ""
                            do {
                                let reply = try await LLMAgentClient.testConnection(config: seat.llmConfig, apiKey: apiKeyInput)
                                testStatus = "✅ " + reply
                            } catch {
                                testStatus = "⚠️ " + error.localizedDescription
                            }
                            isTesting = false
                        }
                    } label: {
                        HStack {
                            if isTesting { ProgressView() }
                            Text(lang == .zh ? "测试连接" : "Test Live Connection")
                        }
                    }
                    .disabled(isTesting)

                    if !testStatus.isEmpty {
                        Text(testStatus)
                            .font(.caption)
                            .foregroundStyle(testStatus.hasPrefix("✅") ? .green : .orange)
                    }
                }
            }
            .navigationTitle(lang == .zh ? "配置 LLM Agent" : "LLM Agent Setup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(lang == .zh ? "保存" : "Save") {
                        KeychainStore.save(key: apiKeyInput, account: seat.llmConfig.keychainAccountID)
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
            .onAppear {
                apiKeyInput = KeychainStore.load(account: seat.llmConfig.keychainAccountID) ?? ""
            }
        }
    }
}

// MARK: - Cute Illustrated Bilingual Rules & Strategy Cards Encyclopedia

public struct RulesGuideSheet: View {
    @EnvironmentObject var engine: GameEngine
    @Environment(\.dismiss) private var dismiss

    public init() {}

    public var body: some View {
        let lang = engine.language
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    guideSection(
                        title: lang == .zh ? "✨ 欢乐大富翁 4 Fun 模式特色" : "✨ Richman 4 Fun HD Mode Features",
                        bullets: lang == .zh ? [
                            "游走神明附身：地图上随机游走 5 位萌神，经过即附身 3–4 回合——🧧小财神（收租+50%且免租免税）、🍀小福神（踩自家地免费升级+起点多送点券）、⛰️土地公（空地/对手空地免费收编）、😈小衰神（租金税费翻倍）、💨小穷神（每回合掉钱）。",
                            "实时小镇股市：6 支原创萌系股票每轮涨跌，可随时买卖，配合📈股市红卡（连续涨停）与📉股市黑卡（砸盘跌停）轻松套利！",
                            "点券与卡片屋：经过起点或游玩 3 款内置小游戏（天降金币雨、欢乐射神明、猜猜萌兔兔）赚取点券，在🏪卡片屋自由兑换 14 种策略卡片。",
                            "自由升级与商业地标：4 Fun 模式无需集齐色组即可升级自有地块，升至 Lv.5 可任选🏬超级购物中心、🔬糖果研究所或🏨星级度假酒店！",
                            "银行存款与利息：现金与🏦银行存款分离，每 5 轮派发 10% 银行利息与 5% 持股股息，遇大额租金自动垫付。"
                        ] : [
                            "Roaming Town Spirits: 5 cute spirits wander the board — 🧧Wealth Spirit (+50% rent & $0 paid), 🍀Blessing Spirit (free upgrades & bonus tickets), ⛰️Land Spirit (free land claims), 😈Misfortune Imp (2× rent paid), and 💨Broke Imp (-$80/turn).",
                            "Live Stock Market: Trade 6 original DiceTown stocks anytime on your turn, and trigger +10% Limit-Up or -10% Limit-Down waves with Red/Black cards!",
                            "Point Tickets & Card Shop: Win Point Tickets in 3 playable Arcade mini-games (Coin Catching, Spirit Pop, Hiding Rabbit) and shop all 14 cards at 🏪 Card Shops.",
                            "Free Upgrades & Commercial Landmarks: Upgrade any owned plot directly to Lv.5 and pick 🏬 Mega Mall, 🔬 Candy Research Lab, or 🏨 Grand Resort Hotel!",
                            "Bank Deposits & Dividends: Separate safe Bank Deposits earn +10% interest every 5 rounds alongside +5% stock dividends!"
                        ]
                    )

                    guideSection(
                        title: lang == .zh ? "🎲 经典 40 格地产大富翁规则" : "🎲 Classic 40-Tile Monopoly Rules",
                        bullets: lang == .zh ? [
                            "绕行 40 格卡通小镇：经过起点领 $200，精准踩中再奖励 $100。",
                            "踩中空地可原价购入或开启「全镇公开拍卖」，价高者得！",
                            "集齐同一色组全部地块后，空地租金自动翻倍，并可按「均匀建房」规则逐级建造 1–4 栋小屋与豪华大酒店。",
                            "掷出豹子可连掷一次，但连续 3 次豹子会被送进泡泡小憩所。",
                            "现金不足时可点击棋盘地块拆房（退半价）或抵押（获半价），或与对手自由交易筹款。"
                        ] : [
                            "Circle the 40-tile storybook board: +$200 passing START (+$100 bonus for landing directly on START).",
                            "Land on unowned property to buy at face value or launch a live Public Auction!",
                            "Own every tile of a color group to double base rent and build 1–4 cozy cottages + a Grand Hotel (following even-building).",
                            "Rolling doubles grants a bonus roll, but 3 doubles in a row sends you to Bubble Jail.",
                            "Tap any owned tile to build, sell houses (50% refund), mortgage (50% loan), or open the Trade table anytime on your turn."
                        ]
                    )

                    VStack(alignment: .leading, spacing: 10) {
                        Text(lang == .zh ? "🎴 策略道具卡图鉴（可选开启）" : "🎴 Richman Strategy Cards Guide")
                            .font(.system(.headline, design: .rounded).weight(.black))
                            .foregroundStyle(CartoonPalette.ink)
                        Text(lang == .zh
                             ? "开局每人获赠 2 张道具卡，经过起点或踩中阳光喷泉再抽 1 张（手牌上限 5 张），每回合掷骰前可使用 1 张："
                             : "Each player starts with 2 cards and draws +1 when passing START or landing on Sunny Fountain (hand cap 5). Play 1 card before rolling:")
                            .font(.system(.caption, design: .rounded).weight(.bold))
                            .foregroundStyle(CartoonPalette.inkSoft)

                        ForEach(StrategyCardKind.allCases, id: \.self) { kind in
                            HStack(alignment: .top, spacing: 10) {
                                Text(kind.emoji).font(.title2)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(kind.title.text(lang))
                                        .font(.system(.subheadline, design: .rounded).weight(.black))
                                        .foregroundStyle(CartoonPalette.ink)
                                    Text(kind.detail.text(lang))
                                        .font(.system(.caption, design: .rounded).weight(.semibold))
                                        .foregroundStyle(CartoonPalette.inkSoft)
                                }
                                Spacer()
                            }
                            .padding(10)
                            .cartoonCard(fill: Color(hex: kind.accentHex).opacity(0.14), cornerRadius: 14, strokeWidth: 1.8, shadowOffset: 2)
                        }
                    }
                    .padding(14)
                    .cartoonCard(fill: .white, cornerRadius: 18, strokeWidth: 2.2, shadowOffset: 3)
                }
                .padding(18)
            }
            .background(CartoonPalette.creamBg.ignoresSafeArea())
            .navigationTitle(lang == .zh ? "骰子小镇玩法百科" : "DiceTown Rules Guide")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(lang == .zh ? "明白了！" : "Got it!") { dismiss() }
                        .fontWeight(.bold)
                }
            }
        }
    }

    private func guideSection(title: String, bullets: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(.headline, design: .rounded).weight(.black))
                .foregroundStyle(CartoonPalette.ink)
            ForEach(bullets, id: \.self) { b in
                HStack(alignment: .top, spacing: 6) {
                    Text("•").fontWeight(.black).foregroundStyle(CartoonPalette.coral)
                    Text(b)
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(CartoonPalette.ink)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartoonCard(fill: .white, cornerRadius: 18, strokeWidth: 2.2, shadowOffset: 3)
    }
}
