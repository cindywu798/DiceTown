import SwiftUI
import Combine

// MARK: - Lobby Playground Hub (Practice Any of the 3 Mini-Games Anytime!)

public struct PlaygroundHubSheet: View {
    @EnvironmentObject var engine: GameEngine
    @Environment(\.dismiss) private var dismiss

    @State private var activeGame: MiniGameKind? = nil
    @State private var bestScores: [MiniGameKind: Int] = [:]

    public init() {}

    public var body: some View {
        let lang = engine.language
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    VStack(spacing: 6) {
                        Text("🎪🕹️🎟️").font(.system(size: 44))
                        Text(lang == .zh ? "骰子小镇欢乐游乐场" : "DiceTown Fun Playground")
                            .font(.system(size: 24, weight: .black, design: .rounded))
                            .foregroundStyle(CartoonPalette.ink)
                        Text(lang == .zh
                             ? "随时畅玩 3 款经典大富翁赚点券小游戏！对局中踩中游乐场格也会触发哦～"
                             : "Practice all 3 Richman 4 Fun Point-Ticket mini-games anytime! Also triggered on Arcade board tiles!")
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                            .foregroundStyle(CartoonPalette.inkSoft)
                            .multilineTextAlignment(.center)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity)
                    .cartoonCard(fill: Color(hex: "#FFF7DB"), cornerRadius: 20, strokeWidth: 2.4, shadowOffset: 4)

                    ForEach(MiniGameKind.allCases) { game in
                        HStack(spacing: 14) {
                            Text(game.emoji)
                                .font(.system(size: 40))
                                .frame(width: 64, height: 64)
                                .background(RoundedRectangle(cornerRadius: 16).fill(Color(hex: game.accentHex).opacity(0.22)))
                                .overlay(RoundedRectangle(cornerRadius: 16).stroke(CartoonPalette.ink, lineWidth: 2))

                            VStack(alignment: .leading, spacing: 3) {
                                Text(game.title.text(lang))
                                    .font(.system(.headline, design: .rounded).weight(.black))
                                    .foregroundStyle(CartoonPalette.ink)
                                Text(game.subtitle.text(lang))
                                    .font(.system(.caption, design: .rounded).weight(.semibold))
                                    .foregroundStyle(CartoonPalette.inkSoft)
                                if let best = bestScores[game] {
                                    Text(lang == .zh ? "🏆 今日最佳：\(best) 点券" : "🏆 Session Best: \(best) pts")
                                        .font(.system(size: 11, weight: .black, design: .rounded))
                                        .foregroundStyle(CartoonPalette.mint)
                                }
                            }
                            Spacer()
                            Button(lang == .zh ? "开始玩" : "Play") {
                                engine.playEffect(.popTap)
                                activeGame = game
                            }
                            .buttonStyle(CartoonButtonStyle(fill: Color(hex: game.accentHex), cornerRadius: 14))
                        }
                        .padding(12)
                        .cartoonCard(fill: .white, cornerRadius: 18, strokeWidth: 2.2, shadowOffset: 3)
                    }
                }
                .padding(18)
            }
            .background(CartoonPalette.creamBg.ignoresSafeArea())
            .navigationTitle(lang == .zh ? "欢乐游乐场" : "Playground")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(lang == .zh ? "返回" : "Done") { dismiss() }
                        .fontWeight(.bold)
                }
            }
            .sheet(item: $activeGame) { game in
                MiniGameModalView(game: game, isPracticeMode: true) { earned, _ in
                    bestScores[game] = max(bestScores[game] ?? 0, earned)
                    activeGame = nil
                }
                .environmentObject(engine)
            }
        }
    }
}

// MARK: - Unified Mini-Game Modal Wrapper (with 1-Tap Skip -> Random Point Tickets!)

public struct MiniGameModalView: View {
    @EnvironmentObject var engine: GameEngine
    let game: MiniGameKind
    let isPracticeMode: Bool
    let onFinish: (Int, Bool) -> Void

    @State private var finishedScore: Int? = nil
    @State private var wasSkipped: Bool = false

    public init(game: MiniGameKind, isPracticeMode: Bool = false, onFinish: @escaping (Int, Bool) -> Void) {
        self.game = game
        self.isPracticeMode = isPracticeMode
        self.onFinish = onFinish
    }

    private func triggerRandomSkip() {
        guard finishedScore == nil else { return }
        let randomTickets = Int.random(in: 20...65)
        engine.playEffect(.coinChime)
        wasSkipped = true
        if isPracticeMode {
            finishedScore = randomTickets
        } else {
            // Instantly close & award random tickets right back on the board!
            onFinish(randomTickets, true)
        }
    }

    public var body: some View {
        let lang = engine.language
        NavigationStack {
            ZStack {
                LinearGradient(
                    colors: [CartoonPalette.creamBg, Color(hex: game.accentHex).opacity(0.16)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                if let finalTickets = finishedScore {
                    VStack(spacing: 16) {
                        Text(wasSkipped ? "⏭️🎲🎫" : "🎉🎫✨").font(.system(size: 52))
                        Text(wasSkipped
                             ? (lang == .zh ? "已跳过 · 随机手气！" : "Skipped · Lucky Roll!")
                             : (lang == .zh ? "挑战完成！" : "Mini-Game Complete!"))
                            .font(.system(size: 28, weight: .black, design: .rounded))
                            .foregroundStyle(CartoonPalette.ink)
                        Text(lang == .zh ? "随机获得 +\(finalTickets) 点券！" : "Earned +\(finalTickets) Point Tickets!")
                            .font(.system(size: 22, weight: .black, design: .rounded))
                            .foregroundStyle(CartoonPalette.coral)
                        Button(isPracticeMode ? (lang == .zh ? "太好玩了！" : "Awesome!") : (lang == .zh ? "收下点券，继续游戏！" : "Collect Tickets!")) {
                            onFinish(finalTickets, wasSkipped)
                        }
                        .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.mint, cornerRadius: 16))
                    }
                    .padding(28)
                    .cartoonCard(fill: .white, cornerRadius: 24, strokeWidth: 2.8, shadowOffset: 5)
                    .padding(24)
                } else {
                    VStack(spacing: 0) {
                        Group {
                            switch game {
                            case .coinCatch:
                                CoinCatchGameView(language: lang) { score in
                                    finishedScore = max(10, score)
                                }
                            case .spiritPop:
                                SpiritPopGameView(language: lang) { score in
                                    finishedScore = max(10, score)
                                }
                            case .hidingRabbit:
                                HidingRabbitGameView(language: lang) { score in
                                    finishedScore = max(10, score)
                                }
                            }
                        }

                        // Always-available Skip button that immediately awards random point tickets!
                        Button {
                            triggerRandomSkip()
                        } label: {
                            HStack(spacing: 6) {
                                Text("⏭️")
                                Text(lang == .zh ? "跳过小游戏（随机领 20~65 点券）" : "Skip Mini-Game (Random 20–65 🎫)")
                                    .font(.system(.subheadline, design: .rounded).weight(.black))
                            }
                        }
                        .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.sunny, textColor: CartoonPalette.ink, cornerRadius: 16))
                        .padding(.bottom, 16)
                    }
                }
            }
            .navigationTitle("\(game.emoji) \(game.title.text(lang))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if finishedScore == nil {
                    ToolbarItem(placement: .primaryAction) {
                        Button(lang == .zh ? "⏭️ 跳过随机领" : "⏭️ Skip") {
                            triggerRandomSkip()
                        }
                        .fontWeight(.black)
                    }
                }
                if isPracticeMode {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(lang == .zh ? "退出" : "Close") { onFinish(finishedScore ?? 0, wasSkipped) }
                    }
                }
            }
        }
        .interactiveDismissDisabled(!isPracticeMode)
    }
}

// MARK: - Mini-Game 1: Coin Catching (天降金币雨)

private struct FallingCoinItem: Identifiable {
    let id = UUID()
    var x: CGFloat // 0.08...0.92
    var y: CGFloat // 0.0...1.05
    let speed: CGFloat
    let emoji: String
    let value: Int
}

private struct CoinCatchGameView: View {
    @EnvironmentObject var engine: GameEngine
    let language: AppLanguage
    let onComplete: (Int) -> Void

    @State private var basketX: CGFloat = 0.5
    @State private var items: [FallingCoinItem] = []
    @State private var score: Int = 10
    @State private var timeRemaining: Double = 12.0
    @State private var spawnAccum: Double = 0
    @State private var flashText: String = ""

    private let ticker = Timer.publish(every: 0.033, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text("🎫 \(score)")
                    .font(.system(.title3, design: .rounded).weight(.black))
                    .foregroundStyle(CartoonPalette.coral)
                    .padding(.horizontal, 12).padding(.vertical, 5)
                    .cartoonCard(fill: .white, cornerRadius: 12, strokeWidth: 2, shadowOffset: 2)
                Spacer()
                if !flashText.isEmpty {
                    Text(flashText)
                        .font(.system(.headline, design: .rounded).weight(.black))
                        .foregroundStyle(flashText.hasPrefix("-") ? CartoonPalette.coral : CartoonPalette.mint)
                }
                Spacer()
                Text(String(format: "⏱️ %.1fs", max(0, timeRemaining)))
                    .font(.system(.title3, design: .rounded).weight(.black))
                    .foregroundStyle(CartoonPalette.ink)
                    .padding(.horizontal, 12).padding(.vertical, 5)
                    .cartoonCard(fill: CartoonPalette.sunny.opacity(0.65), cornerRadius: 12, strokeWidth: 2, shadowOffset: 2)
            }
            .padding(.horizontal, 18)

            Text(language == .zh ? "左右滑动接住 🪙(+5) 和 💎(+15)，避开 💣(-10)！" : "Drag basket to catch 🪙(+5) & 💎(+15), dodge 💣(-10)!")
                .font(.system(.caption, design: .rounded).weight(.bold))
                .foregroundStyle(CartoonPalette.inkSoft)

            GeometryReader { geo in
                ZStack {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(LinearGradient(colors: [Color(hex: "#E0F2FE"), Color(hex: "#FEFCE8")], startPoint: .top, endPoint: .bottom))
                        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(CartoonPalette.ink, lineWidth: 2.6))

                    ForEach(items) { item in
                        Text(item.emoji)
                            .font(.system(size: 32))
                            .position(x: geo.size.width * item.x, y: geo.size.height * item.y)
                    }

                    // Player Basket
                    VStack(spacing: 0) {
                        Text("🧺")
                            .font(.system(size: 46))
                    }
                    .position(x: geo.size.width * basketX, y: geo.size.height * 0.88)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { val in
                            basketX = min(0.90, max(0.10, val.location.x / max(1, geo.size.width)))
                        }
                )
            }
            .frame(maxHeight: 380)
            .padding(.horizontal, 18)
        }
        .padding(.vertical, 12)
        .onReceive(ticker) { _ in
            guard timeRemaining > 0 else { return }
            timeRemaining -= 0.033
            spawnAccum += 0.033
            if spawnAccum >= 0.42 {
                spawnAccum = 0
                let roll = Int.random(in: 0..<10)
                let (em, val, spd): (String, Int, CGFloat) = roll < 6 ? ("🪙", 5, 0.017) : (roll < 8 ? ("💎", 15, 0.021) : ("💣", -10, 0.019))
                items.append(FallingCoinItem(x: CGFloat.random(in: 0.10...0.90), y: 0.02, speed: spd, emoji: em, value: val))
            }

            var kept: [FallingCoinItem] = []
            for var item in items {
                item.y += item.speed
                if item.y >= 0.80 && item.y <= 0.94 && abs(item.x - basketX) < 0.13 {
                    score = max(5, score + item.value)
                    flashText = item.value > 0 ? "+\(item.value)!" : "\(item.value)!"
                    engine.playEffect(item.value > 0 ? .coinChime : .jailBoing)
                    continue
                }
                if item.y < 1.04 { kept.append(item) }
            }
            items = kept

            if timeRemaining <= 0 {
                onComplete(score)
            }
        }
    }
}

// MARK: - Mini-Game 2: Spirit Pop Shooting (欢乐射神明)

private struct SpiritPopGameView: View {
    @EnvironmentObject var engine: GameEngine
    let language: AppLanguage
    let onComplete: (Int) -> Void

    @State private var slots: [TownSpiritKind?] = Array(repeating: nil, count: 9)
    @State private var score: Int = 10
    @State private var timeRemaining: Double = 12.0
    @State private var tickCount: Int = 0

    private let ticker = Timer.publish(every: 0.55, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Text("🎫 \(score)")
                    .font(.system(.title3, design: .rounded).weight(.black))
                    .foregroundStyle(CartoonPalette.coral)
                    .padding(.horizontal, 12).padding(.vertical, 5)
                    .cartoonCard(fill: .white, cornerRadius: 12, strokeWidth: 2, shadowOffset: 2)
                Spacer()
                Text(String(format: "⏱️ %.0fs", max(0, timeRemaining)))
                    .font(.system(.title3, design: .rounded).weight(.black))
                    .foregroundStyle(CartoonPalette.ink)
                    .padding(.horizontal, 12).padding(.vertical, 5)
                    .cartoonCard(fill: CartoonPalette.sunny.opacity(0.65), cornerRadius: 12, strokeWidth: 2, shadowOffset: 2)
            }
            .padding(.horizontal, 18)

            Text(language == .zh ? "快点 🧧🍀⛰️ 赢点券，别点到 😈💨！" : "Tap 🧧🍀⛰️ fast for tickets, skip 😈💨!")
                .font(.system(.caption, design: .rounded).weight(.bold))
                .foregroundStyle(CartoonPalette.inkSoft)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                ForEach(0..<9, id: \.self) { idx in
                    Button {
                        if let spirit = slots[idx] {
                            let delta = spirit.isGood ? 8 : -6
                            score = max(5, score + delta)
                            slots[idx] = nil
                            engine.playEffect(spirit.isGood ? .coinChime : .softError)
                        }
                    } label: {
                        ZStack {
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .fill(slots[idx] == nil ? Color(hex: "#F1F5F9") : (slots[idx]!.isGood ? Color(hex: "#FEF3C7") : Color(hex: "#EDE9FE")))
                                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(CartoonPalette.ink, lineWidth: 2.2))
                            if let sp = slots[idx] {
                                VStack(spacing: 2) {
                                    Text(sp.emoji).font(.system(size: 40))
                                    Text(sp.isGood ? "+8" : "-6")
                                        .font(.system(size: 11, weight: .black, design: .rounded))
                                        .foregroundStyle(sp.isGood ? CartoonPalette.mint : CartoonPalette.coral)
                                }
                                .transition(.scale)
                            } else {
                                Text("☁️").font(.title2).opacity(0.45)
                            }
                        }
                        .frame(height: 98)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 18)
            Spacer()
        }
        .padding(.vertical, 12)
        .onReceive(ticker) { _ in
            guard timeRemaining > 0 else { return }
            timeRemaining -= 0.55
            tickCount += 1
            var next: [TownSpiritKind?] = Array(repeating: nil, count: 9)
            let count = Int.random(in: 2...3)
            let picked = Array(0..<9).shuffled().prefix(count)
            for idx in picked {
                let goodBias: [TownSpiritKind] = [.wealth, .blessing, .land, .wealth, .misfortune, .broke]
                next[idx] = goodBias.randomElement()
            }
            withAnimation(.spring(response: 0.2, dampingFraction: 0.7)) {
                slots = next
            }
            if timeRemaining <= 0 {
                onComplete(score)
            }
        }
    }
}

// MARK: - Mini-Game 3: Hiding Rabbit Shell Game (猜猜萌兔兔)

private struct HidingRabbitGameView: View {
    @EnvironmentObject var engine: GameEngine
    let language: AppLanguage
    let onComplete: (Int) -> Void

    @State private var roundIndex: Int = 1
    @State private var totalEarned: Int = 10
    @State private var rabbitHatIndex: Int = 1
    @State private var hatOrder: [Int] = [0, 1, 2]
    @State private var revealed: Bool = true
    @State private var isShuffling: Bool = false
    @State private var statusBanner: String = ""

    var body: some View {
        VStack(spacing: 18) {
            HStack {
                Text("🎫 \(totalEarned)")
                    .font(.system(.title3, design: .rounded).weight(.black))
                    .foregroundStyle(CartoonPalette.coral)
                    .padding(.horizontal, 12).padding(.vertical, 5)
                    .cartoonCard(fill: .white, cornerRadius: 12, strokeWidth: 2, shadowOffset: 2)
                Spacer()
                Text(language == .zh ? "第 \(roundIndex) / 3 局" : "Round \(roundIndex) / 3")
                    .font(.system(.title3, design: .rounded).weight(.black))
                    .foregroundStyle(CartoonPalette.ink)
                    .padding(.horizontal, 12).padding(.vertical, 5)
                    .cartoonCard(fill: CartoonPalette.sunny.opacity(0.65), cornerRadius: 12, strokeWidth: 2, shadowOffset: 2)
            }
            .padding(.horizontal, 18)

            Text(statusBanner.isEmpty
                 ? (language == .zh ? "盯紧戴草帽的小兔兔，洗帽结束后猜猜它在哪顶帽子下！" : "Watch where the little bunny hides, then pick the right hat!")
                 : statusBanner)
                .font(.system(.subheadline, design: .rounded).weight(.black))
                .foregroundStyle(CartoonPalette.ink)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 18)

            HStack(spacing: 16) {
                ForEach(hatOrder, id: \.self) { hatId in
                    Button {
                        pickHat(hatId)
                    } label: {
                        VStack(spacing: 8) {
                            Text("👒")
                                .font(.system(size: 56))
                                .offset(y: revealed ? -18 : 0)
                            if revealed && hatId == rabbitHatIndex {
                                Text("🐰🥕")
                                    .font(.system(size: 32))
                                    .transition(.scale)
                            } else {
                                Text("🌿")
                                    .font(.title3)
                                    .opacity(0.45)
                            }
                        }
                        .frame(width: 96, height: 138)
                        .cartoonCard(
                            fill: (revealed && hatId == rabbitHatIndex) ? Color(hex: "#FFE4F0") : .white,
                            cornerRadius: 20, strokeWidth: 2.4, shadowOffset: 4
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(isShuffling || revealed)
                }
            }
            .animation(.spring(response: 0.28, dampingFraction: 0.72), value: hatOrder)
            .animation(.spring(response: 0.28, dampingFraction: 0.7), value: revealed)

            if revealed && !isShuffling && roundIndex <= 3 {
                Button(language == .zh ? "开始洗帽！" : "Shuffle Hats!") {
                    startShuffle()
                }
                .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.berry, cornerRadius: 16))
            }

            Spacer()
        }
        .padding(.vertical, 16)
    }

    private func startShuffle() {
        isShuffling = true
        revealed = false
        statusBanner = language == .zh ? "洗帽中，盯紧咯…" : "Shuffling fast — keep watching!"
        engine.playEffect(.cardWhoosh)

        let swaps = 3 + roundIndex
        Task {
            for _ in 0..<swaps {
                try? await Task.sleep(nanoseconds: 290_000_000)
                let a = Int.random(in: 0..<3)
                var b = Int.random(in: 0..<3)
                if b == a { b = (a + 1) % 3 }
                hatOrder.swapAt(a, b)
                engine.playEffect(.popTap)
            }
            isShuffling = false
            statusBanner = language == .zh ? "👆 点击一顶草帽猜猜兔兔在哪！" : "👆 Tap a straw hat to find Bunny!"
        }
    }

    private func pickHat(_ hatId: Int) {
        revealed = true
        if hatId == rabbitHatIndex {
            totalEarned += 18
            engine.playEffect(.coinChime)
            statusBanner = language == .zh ? "🎯 猜对啦！+18 点券！" : "🎯 Found Bunny! +18 Tickets!"
        } else {
            totalEarned += 4
            engine.playEffect(.softError)
            statusBanner = language == .zh ? "🐰 差一点点！鼓励奖 +4 点券" : "🐰 Almost! Consolation +4 Tickets"
        }

        Task {
            try? await Task.sleep(nanoseconds: 1_100_000_000)
            if roundIndex >= 3 {
                onComplete(totalEarned)
            } else {
                roundIndex += 1
                rabbitHatIndex = Int.random(in: 0..<3)
                hatOrder = [0, 1, 2]
                revealed = true
                statusBanner = language == .zh ? "准备下一局，记住兔兔的新位置！" : "Next round — spot Bunny's new hiding spot!"
            }
        }
    }
}
