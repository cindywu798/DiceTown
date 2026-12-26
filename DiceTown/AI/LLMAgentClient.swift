import Foundation

public enum LLMAgentError: LocalizedError, Sendable {
    case missingAPIKey
    case invalidURL
    case httpError(statusCode: Int, message: String)
    case invalidResponseFormat(String)

    public var errorDescription: String? {
        switch self {
        case .missingAPIKey: return "API Key not configured in Keychain."
        case .invalidURL: return "Invalid endpoint URL."
        case .httpError(let code, let msg): return "HTTP \(code): \(msg)"
        case .invalidResponseFormat(let detail): return "Unexpected LLM response: \(detail)"
        }
    }
}

private struct LLMBuyPayload: Codable, Sendable {
    let buy: Bool
    let tableTalk: String?
    let reasoning: String?
}

private struct LLMTradePayload: Codable, Sendable {
    let decision: String // "accept", "decline", "counter"
    let tableTalk: String?
    let reasoning: String?
    let counterCashOffer: Int?
}

/// Pure URLSession client supporting Google Gemini, OpenAI, Anthropic Claude, and Custom OpenAI/Ollama servers.
public enum LLMAgentClient {

    private static let session: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 14
        cfg.timeoutIntervalForResource = 18
        return URLSession(configuration: cfg)
    }()

    public static func testConnection(config: LLMAgentConfig, apiKey: String) async throws -> String {
        let sys = "You are a cheerful board-game AI assistant. Respond with valid JSON: {\"status\":\"ok\",\"greeting\":\"short cute greeting\"}."
        let usr = "Confirm you are ready to play DiceTown!"
        let raw = try await completeJSON(config: config, apiKey: apiKey, systemPrompt: sys, userPrompt: usr)
        return raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    @MainActor
    public static func decideBuyOrAuction(tileId: Int, playerId: Int, in engine: GameEngine) async throws -> (buy: Bool, talk: String, reasoning: String) {
        let player = engine.players[playerId]
        let config = player.llmConfig
        let apiKey = KeychainStore.load(account: config.keychainAccountID) ?? ""
        if config.provider != .customOpenAI && apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw LLMAgentError.missingAPIKey
        }

        let tile = BoardDefinition.tile(tileId)
        let cost = engine.effectivePurchasePrice(for: tileId, buyerId: playerId)
        let langInst = engine.language == .zh
            ? "Reply with tableTalk and reasoning in cute, concise Simplified Chinese."
            : "Reply with tableTalk and reasoning in cute, concise English."
        let personaPrompt = config.customPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? player.persona.defaultLLMSystemPrompt
            : config.customPrompt

        let sys = """
        \(personaPrompt)
        You are playing DiceTown (a Monopoly-style board game).
        \(langInst)
        Respond ONLY with valid JSON: {"buy":true|false,"tableTalk":"<short fun remark, max 24 words>","reasoning":"<1 sentence tactical reason>"}
        """
        let usr = """
        Your cash: $\(player.cash). Net worth: $\(engine.netWorth(of: playerId)).
        You landed on unowned \(tile.name.en) (\(tile.name.zh)), price $\(cost), group: \(tile.colorGroup?.rawValue ?? tile.kind.rawValue).
        Owned properties count: \(engine.ownedTileIds(for: playerId).count).
        Should you buy it now or send it to public auction?
        """

        let raw = try await completeJSON(config: config, apiKey: apiKey, systemPrompt: sys, userPrompt: usr)
        let payload: LLMBuyPayload = try decodeJSON(from: raw)
        let canBuy = payload.buy && player.cash >= cost
        return (canBuy, payload.tableTalk ?? "", payload.reasoning ?? "")
    }

    @MainActor
    public static func evaluateTradeOffer(_ proposal: TradeProposal, in engine: GameEngine) async throws -> TradeResponse {
        let responder = engine.players[proposal.toPlayerId]
        let proposer = engine.players[proposal.fromPlayerId]
        let config = responder.llmConfig
        let apiKey = KeychainStore.load(account: config.keychainAccountID) ?? ""
        if config.provider != .customOpenAI && apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw LLMAgentError.missingAPIKey
        }

        let langInst = engine.language == .zh
            ? "Reply with tableTalk and reasoning in lively, cute Simplified Chinese."
            : "Reply with tableTalk and reasoning in lively, cute English."
        let personaPrompt = config.customPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? responder.persona.defaultLLMSystemPrompt
            : config.customPrompt

        let sys = """
        \(personaPrompt)
        You are negotiating a property/cash trade in DiceTown.
        \(langInst)
        Respond ONLY with valid JSON:
        {"decision":"accept"|"decline"|"counter","tableTalk":"<in-character reply, max 28 words>","reasoning":"<1 sentence tactical thought>","counterCashOffer":<integer cash from proposer if counter, else null>}
        """

        let offeredTiles = proposal.offeredTileIds.map { "\(BoardDefinition.tile($0).name.en) ($\(BoardDefinition.tile($0).price))" }.joined(separator: ", ")
        let requestedTiles = proposal.requestedTileIds.map { "\(BoardDefinition.tile($0).name.en) ($\(BoardDefinition.tile($0).price))" }.joined(separator: ", ")
        let usr = """
        Your cash: $\(responder.cash). Proposer (\(proposer.name)) cash: $\(proposer.cash).
        Proposer offers: $\(proposal.offeredCash) cash, tiles [\(offeredTiles)], jailCards \(proposal.offeredJailCards).
        Proposer requests from you: $\(proposal.requestedCash) cash, tiles [\(requestedTiles)], jailCards \(proposal.requestedJailCards).
        Proposer's message: "\(proposal.message)"
        Decide accept, decline, or counter (if counter, specify a fair counterCashOffer <= \(proposer.cash)).
        """

        let raw = try await completeJSON(config: config, apiKey: apiKey, systemPrompt: sys, userPrompt: usr)
        let payload: LLMTradePayload = try decodeJSON(from: raw)
        let decision = payload.decision.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)

        if decision == "accept" && engine.validateTrade(proposal) {
            return TradeResponse(
                verdict: .accept,
                tableTalk: payload.tableTalk ?? "Deal!",
                reasoning: payload.reasoning ?? "",
                counterProposal: nil,
                usedLLM: true
            )
        } else if decision == "counter", let counterCash = payload.counterCashOffer, counterCash >= 0, counterCash <= proposer.cash {
            var counter = proposal
            counter.offeredCash = counterCash
            if engine.validateTrade(counter) {
                return TradeResponse(
                    verdict: .counter,
                    tableTalk: payload.tableTalk ?? "How about $\(counterCash)?",
                    reasoning: payload.reasoning ?? "",
                    counterProposal: counter,
                    usedLLM: true
                )
            }
        }

        return TradeResponse(
            verdict: .decline,
            tableTalk: payload.tableTalk ?? "No thanks!",
            reasoning: payload.reasoning ?? "",
            counterProposal: nil,
            usedLLM: true
        )
    }

    // MARK: - Provider HTTP Transport

    private static func completeJSON(config: LLMAgentConfig, apiKey: String, systemPrompt: String, userPrompt: String) async throws -> String {
        switch config.provider {
        case .gemini:
            return try await callGemini(model: config.modelName, apiKey: apiKey, systemPrompt: systemPrompt, userPrompt: userPrompt)
        case .openai:
            return try await callOpenAICompatible(endpoint: LLMProvider.openai.defaultEndpoint, model: config.modelName, apiKey: apiKey, systemPrompt: systemPrompt, userPrompt: userPrompt)
        case .customOpenAI:
            return try await callOpenAICompatible(endpoint: config.customEndpoint, model: config.modelName, apiKey: apiKey, systemPrompt: systemPrompt, userPrompt: userPrompt)
        case .claude:
            return try await callClaude(model: config.modelName, apiKey: apiKey, systemPrompt: systemPrompt, userPrompt: userPrompt)
        }
    }

    private static func callGemini(model: String, apiKey: String, systemPrompt: String, userPrompt: String) async throws -> String {
        let safeModel = model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? LLMProvider.gemini.defaultModel : model
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(safeModel):generateContent?key=\(apiKey)") else {
            throw LLMAgentError.invalidURL
        }
        let body: [String: Any] = [
            "systemInstruction": ["parts": [["text": systemPrompt]]],
            "contents": [["role": "user", "parts": [["text": userPrompt]]]],
            "generationConfig": ["temperature": 0.45, "responseMimeType": "application/json"]
        ]
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, resp) = try await session.data(for: req)
        try validateHTTP(resp: resp, data: data)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = json["candidates"] as? [[String: Any]],
              let content = candidates.first?["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]],
              let text = parts.first?["text"] as? String else {
            throw LLMAgentError.invalidResponseFormat("Missing Gemini text part")
        }
        return text
    }

    private static func callOpenAICompatible(endpoint: String, model: String, apiKey: String, systemPrompt: String, userPrompt: String) async throws -> String {
        guard let url = URL(string: endpoint.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            throw LLMAgentError.invalidURL
        }
        let body: [String: Any] = [
            "model": model,
            "temperature": 0.45,
            "messages": [
                ["role": "system", "content": systemPrompt],
                ["role": "user", "content": userPrompt]
            ]
        ]
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, resp) = try await session.data(for: req)
        try validateHTTP(resp: resp, data: data)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any],
              let text = message["content"] as? String else {
            throw LLMAgentError.invalidResponseFormat("Missing OpenAI content")
        }
        return text
    }

    private static func callClaude(model: String, apiKey: String, systemPrompt: String, userPrompt: String) async throws -> String {
        guard let url = URL(string: LLMProvider.claude.defaultEndpoint) else {
            throw LLMAgentError.invalidURL
        }
        let body: [String: Any] = [
            "model": model,
            "max_tokens": 300,
            "system": systemPrompt,
            "messages": [["role": "user", "content": userPrompt]]
        ]
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, resp) = try await session.data(for: req)
        try validateHTTP(resp: resp, data: data)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let content = json["content"] as? [[String: Any]],
              let text = content.first?["text"] as? String else {
            throw LLMAgentError.invalidResponseFormat("Missing Claude content")
        }
        return text
    }

    private static func validateHTTP(resp: URLResponse, data: Data) throws {
        guard let http = resp as? HTTPURLResponse else { return }
        guard (200...299).contains(http.statusCode) else {
            let msg = String(data: data, encoding: .utf8) ?? "HTTP Error"
            throw LLMAgentError.httpError(statusCode: http.statusCode, message: String(msg.prefix(180)))
        }
    }

    private static func decodeJSON<T: Decodable>(from raw: String) throws -> T {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let start = trimmed.firstIndex(of: "{"), let end = trimmed.lastIndex(of: "}") {
            let sub = String(trimmed[start...end])
            if let data = sub.data(using: .utf8), let obj = try? JSONDecoder().decode(T.self, from: data) {
                return obj
            }
        }
        throw LLMAgentError.invalidResponseFormat(String(trimmed.prefix(120)))
    }
}
