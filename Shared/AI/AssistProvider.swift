import Foundation

/// Which company's API the key belongs to, and how to talk to it.
///
/// ## Why this exists
///
/// The assistant used to be wired to Anthropic: one base URL, one auth header,
/// one response shape. That is a poor deal for whoever is holding the key -
/// plenty of people have an OpenAI or Gemini key already and no reason to buy a
/// second one, and a self-hosted model costs nothing to point at.
///
/// There are only two wire formats in practice. Anthropic has its own; OpenAI's
/// is the one everybody else copied, including Google, whose compatibility
/// endpoint is a first-class part of their API rather than a courtesy. So the
/// app speaks two dialects, not four, and "any OpenAI-compatible URL" covers
/// Ollama, OpenRouter, Groq, Together, DeepSeek and whatever comes next without
/// another release.
///
/// Anthropic's shape is the one kept internally, because the tool loop was
/// written against it. Translation happens once, at the boundary.
public enum AssistProvider: String, CaseIterable, Identifiable, Sendable {
    case anthropic, openAI, gemini, compatible

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .anthropic:  "Anthropic - Claude"
        case .openAI:     "OpenAI - GPT"
        case .gemini:     "Google - Gemini"
        case .compatible: "Anything OpenAI-compatible"
        }
    }

    /// False means it speaks OpenAI's dialect.
    public var speaksAnthropic: Bool { self == .anthropic }

    public var defaultBase: String {
        switch self {
        case .anthropic:  "https://api.anthropic.com/v1"
        case .openAI:     "https://api.openai.com/v1"
        case .gemini:     "https://generativelanguage.googleapis.com/v1beta/openai"
        case .compatible: ""
        }
    }

    public var keyPrompt: String {
        switch self {
        case .anthropic:  "sk-ant-..."
        case .openAI:     "sk-..."
        case .gemini:     "AIza..."
        case .compatible: "your key, or anything if the server wants none"
        }
    }

    public var whereToGetOne: String {
        switch self {
        case .anthropic:  "console.anthropic.com - API Keys"
        case .openAI:     "platform.openai.com - API keys"
        case .gemini:     "aistudio.google.com - Get API key"
        case .compatible: "whoever runs the endpoint. Ollama and other local servers usually take any value."
        }
    }

    /// Used until the live list arrives, and if that request fails.
    public var fallbackModels: [String] {
        switch self {
        case .anthropic:  ["claude-opus-5", "claude-sonnet-5", "claude-haiku-4-5-20251001"]
        case .openAI:     ["gpt-5", "gpt-5-mini", "gpt-4.1"]
        case .gemini:     ["gemini-2.5-pro", "gemini-2.5-flash"]
        case .compatible: []
        }
    }

    public var defaultModel: String { fallbackModels.first ?? "" }

    /// A separate slot each, so switching back does not mean pasting again.
    /// Anthropic keeps the original account name so an existing key survives.
    public var keychainAccount: String {
        switch self {
        case .anthropic:  Keychain.apiKeyAccount
        case .openAI:     "openai.apiKey"
        case .gemini:     "gemini.apiKey"
        case .compatible: "compatible.apiKey"
        }
    }

    /// Saves a paste of the wrong key into the wrong provider. Returns nil when
    /// the prefix says nothing, which is normal for self-hosted servers.
    public static func detect(fromKey key: String) -> AssistProvider? {
        let k = key.trimmingCharacters(in: .whitespacesAndNewlines)
        if k.hasPrefix("sk-ant-") { return .anthropic }
        if k.hasPrefix("AIza")    { return .gemini }
        if k.hasPrefix("sk-")     { return .openAI }
        return nil
    }
}

// MARK: - What the user chose

public enum AssistSettings {
    private static let providerKey = "ai.provider"
    private static let baseKey     = "ai.baseURL"

    public static var provider: AssistProvider {
        get {
            AssistProvider(rawValue: UserDefaults.standard.string(forKey: providerKey) ?? "")
                ?? .anthropic
        }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: providerKey) }
    }

    /// Only meaningful for `.compatible`; the named providers have one address.
    public static var customBase: String {
        get { UserDefaults.standard.string(forKey: baseKey) ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: baseKey) }
    }

    /// No trailing slash, so appending a path is not a guessing game.
    public static var base: String {
        let raw = provider == .compatible ? customBase : provider.defaultBase
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while s.hasSuffix("/") { s.removeLast() }
        return s
    }

    public static var hasKey: Bool {
        !(Keychain.get(provider.keychainAccount) ?? "").isEmpty
    }
}

// MARK: - One request builder for every provider

public enum AssistAPI {
    public struct Use {
        public var id: String
        public var name: String
        public var input: [String: Any]
    }

    /// Always Anthropic-shaped, whoever answered. `rawContent` goes straight
    /// back onto the wire, so the conversation stays in one format regardless
    /// of which API produced this turn.
    public struct Turn {
        public var text: String
        public var uses: [Use]
        public var rawContent: [[String: Any]]
    }

    public enum Trouble: LocalizedError {
        case noKey, noBase
        public var errorDescription: String? {
            switch self {
            case .noKey:  "No API key yet. Add one in Settings - Assist."
            case .noBase: "No server address yet. Add one in Settings - Assist."
            }
        }
    }

    static func key() throws -> String {
        guard let k = Keychain.get(AssistSettings.provider.keychainAccount), !k.isEmpty
        else { throw Trouble.noKey }
        return k
    }

    private static func signed(_ url: URL, key: String) -> URLRequest {
        var req = URLRequest(url: url)
        if AssistSettings.provider.speaksAnthropic {
            req.setValue(key, forHTTPHeaderField: "x-api-key")
            req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        } else {
            req.setValue("Bearer \(key)", forHTTPHeaderField: "authorization")
        }
        return req
    }

    // MARK: A turn

    public static func chatRequest(model: String,
                                   system: String,
                                   tools: [[String: Any]],
                                   messages: [[String: Any]],
                                   maxTokens: Int,
                                   thinking: Bool,
                                   timeout: TimeInterval) throws -> URLRequest {
        let provider = AssistSettings.provider
        let base = AssistSettings.base
        guard !base.isEmpty else { throw Trouble.noBase }
        let key = try key()

        var body: [String: Any]
        let path: String

        if provider.speaksAnthropic {
            path = "/messages"
            body = ["model": model,
                    "max_tokens": maxTokens,
                    "messages": messages]
            if !system.isEmpty { body["system"] = system }
            if !tools.isEmpty  { body["tools"] = tools }
            // A term schedule with irregular weeks is exactly the reading that
            // falls apart without room to reason first.
            if thinking {
                body["thinking"] = ["type": "enabled", "budget_tokens": 4000]
            }
        } else {
            path = "/chat/completions"
            body = ["model": model,
                    "messages": openAIMessages(system: system, messages)]
            // OpenAI renamed this and rejects the old spelling on new models;
            // most other servers only know the old one.
            body[provider == .openAI ? "max_completion_tokens" : "max_tokens"] = maxTokens
            if !tools.isEmpty { body["tools"] = openAITools(tools) }
        }

        var req = signed(URL(string: base + path)!, key: key)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        req.timeoutInterval = timeout
        return req
    }

    public static func parseTurn(_ data: Data) -> Turn? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return nil }

        if AssistSettings.provider.speaksAnthropic {
            guard let content = root["content"] as? [[String: Any]] else { return nil }
            var text = ""
            var uses: [Use] = []
            for block in content {
                switch block["type"] as? String {
                case "text":
                    text += (block["text"] as? String ?? "")
                case "tool_use":
                    if let id = block["id"] as? String, let name = block["name"] as? String {
                        uses.append(Use(id: id, name: name,
                                        input: block["input"] as? [String: Any] ?? [:]))
                    }
                default: break
                }
            }
            return Turn(text: text.trimmingCharacters(in: .whitespacesAndNewlines),
                        uses: uses, rawContent: content)
        }

        guard let choice = (root["choices"] as? [[String: Any]])?.first,
              let message = choice["message"] as? [String: Any] else { return nil }
        let text = (message["content"] as? String ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        // Rebuilt in Anthropic's shape so the rest of the loop never learns
        // which provider it is talking to.
        var raw: [[String: Any]] = []
        if !text.isEmpty { raw.append(["type": "text", "text": text]) }
        var uses: [Use] = []
        for call in (message["tool_calls"] as? [[String: Any]] ?? []) {
            guard let id = call["id"] as? String,
                  let fn = call["function"] as? [String: Any],
                  let name = fn["name"] as? String else { continue }
            let args = fn["arguments"] as? String ?? "{}"
            let input = (try? JSONSerialization.jsonObject(with: Data(args.utf8)))
                as? [String: Any] ?? [:]
            uses.append(Use(id: id, name: name, input: input))
            raw.append(["type": "tool_use", "id": id, "name": name, "input": input])
        }
        return Turn(text: text, uses: uses, rawContent: raw)
    }

    /// Just the words, for the one-shot calls that have no tools.
    public static func parseText(_ data: Data) -> String? {
        parseTurn(data)?.text
    }

    // MARK: The model list

    public static func modelsRequest() throws -> URLRequest {
        let base = AssistSettings.base
        guard !base.isEmpty else { throw Trouble.noBase }
        let key = try key()
        let suffix = AssistSettings.provider.speaksAnthropic ? "/models?limit=100" : "/models"
        var req = signed(URL(string: base + suffix)!, key: key)
        req.timeoutInterval = 30
        return req
    }

    /// Both dialects answer with `data: [{ id }]`.
    public static func parseModels(_ data: Data) -> [String] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rows = root["data"] as? [[String: Any]] else { return [] }
        return rows.compactMap { $0["id"] as? String }
            // Gemini answers with "models/gemini-2.5-pro"; the chat endpoint
            // wants it without the prefix.
            .map { $0.hasPrefix("models/") ? String($0.dropFirst(7)) : $0 }
    }

    // MARK: Anthropic -> OpenAI

    #if DEBUG
    /// The translated body on its own, with no key and no network, so the
    /// shape of what gets sent can be asserted rather than hoped for.
    static func openAIBodyForTesting(system: String,
                                     messages: [[String: Any]],
                                     tools: [[String: Any]] = []) -> [String: Any] {
        var body: [String: Any] = ["messages": openAIMessages(system: system, messages)]
        if !tools.isEmpty { body["tools"] = openAITools(tools) }
        return body
    }
    #endif

    private static func openAITools(_ tools: [[String: Any]]) -> [[String: Any]] {
        tools.map { tool in
            ["type": "function",
             "function": ["name": tool["name"] ?? "",
                          "description": tool["description"] ?? "",
                          "parameters": tool["input_schema"] ?? ["type": "object"]]]
        }
    }

    private static func openAIMessages(system: String,
                                       _ messages: [[String: Any]]) -> [[String: Any]] {
        var out: [[String: Any]] = []
        if !system.isEmpty { out.append(["role": "system", "content": system]) }

        for message in messages {
            let role = message["role"] as? String ?? "user"
            guard let blocks = message["content"] as? [[String: Any]] else {
                out.append(message)
                continue
            }

            if role == "assistant" {
                var text = ""
                var calls: [[String: Any]] = []
                for block in blocks {
                    switch block["type"] as? String {
                    case "text":
                        text += (block["text"] as? String ?? "")
                    case "tool_use":
                        let input = block["input"] as? [String: Any] ?? [:]
                        let json = (try? JSONSerialization.data(withJSONObject: input))
                            .flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
                        calls.append(["id": block["id"] ?? "",
                                      "type": "function",
                                      "function": ["name": block["name"] ?? "",
                                                   "arguments": json]])
                    default: break
                    }
                }
                var msg: [String: Any] = ["role": "assistant"]
                if !text.isEmpty  { msg["content"] = text }
                if !calls.isEmpty { msg["tool_calls"] = calls }
                out.append(msg)
                continue
            }

            // A tool result is its own message here rather than a block inside
            // the next user turn. Emitting them in order keeps each one
            // directly behind the assistant message that asked for it, which
            // is what the API checks.
            var parts: [[String: Any]] = []
            for block in blocks {
                switch block["type"] as? String {
                case "tool_result":
                    out.append(["role": "tool",
                                "tool_call_id": block["tool_use_id"] ?? "",
                                "content": flatten(block["content"])])
                case "text":
                    parts.append(["type": "text", "text": block["text"] ?? ""])
                case "image":
                    if let source = block["source"] as? [String: Any],
                       let type = source["media_type"] as? String,
                       let bytes = source["data"] as? String {
                        parts.append(["type": "image_url",
                                      "image_url": ["url": "data:\(type);base64,\(bytes)"]])
                    }
                case "document":
                    if let source = block["source"] as? [String: Any],
                       let bytes = source["data"] as? String {
                        parts.append(["type": "file",
                                      "file": ["filename": "attachment.pdf",
                                               "file_data": "data:application/pdf;base64,\(bytes)"]])
                    }
                default: break
                }
            }
            if !parts.isEmpty { out.append(["role": role, "content": parts]) }
        }
        return out
    }

    /// Tool results arrive as a string here or as text blocks there.
    private static func flatten(_ content: Any?) -> String {
        if let s = content as? String { return s }
        if let blocks = content as? [[String: Any]] {
            return blocks.compactMap { $0["text"] as? String }.joined()
        }
        return ""
    }
}
