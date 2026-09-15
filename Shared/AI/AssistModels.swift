import Foundation

/// Model ids change, and now so does the company answering. Rather than
/// hard-coding one and waiting for a 404, the app asks whichever API the key
/// belongs to which models it can reach, and falls back to a known-good list
/// for that provider when the request fails.
public enum AssistModels {
    /// Used until the live list arrives, and if that request fails.
    public static var fallback: [String] { AssistSettings.provider.fallbackModels }

    /// The strongest model of whichever family is configured. This job is a
    /// careful read of a messy document, which is where that actually shows up;
    /// the cheaper ones are a click away in Settings.
    public static var defaultModel: String { AssistSettings.provider.defaultModel }

    /// Every model id the key can use, as the API returns them.
    public static func list() async throws -> [String] {
        let req = try AssistAPI.modelsRequest()
        let (data, response) = try await URLSession.shared.data(for: req)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else {
            throw AssistEngine.Failure.http(code, String(data: data, encoding: .utf8) ?? "")
        }
        let ids = AssistAPI.parseModels(data)
        guard !ids.isEmpty else {
            throw AssistEngine.Failure.badResponse(String(data: data, encoding: .utf8) ?? "")
        }
        return ids
    }

    /// One cheap round trip, so the key can be checked at the moment it's
    /// pasted rather than the first time a real request fails.
    public static func check(model: String) async -> String {
        do {
            let req = try AssistAPI.chatRequest(model: model,
                                                system: "",
                                                tools: [],
                                                messages: [["role": "user",
                                                            "content": [["type": "text",
                                                                         "text": "hi"]]]],
                                                maxTokens: 16,
                                                thinking: false,
                                                timeout: 30)
            let (data, response) = try await URLSession.shared.data(for: req)
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            if code == 200 { return "Working. \(model) is reachable." }
            return AssistEngine.Failure.http(code, String(data: data, encoding: .utf8) ?? "")
                .errorDescription ?? "Failed (\(code))."
        } catch let trouble as AssistAPI.Trouble {
            return trouble.errorDescription ?? "Not configured yet."
        } catch {
            return error.localizedDescription
        }
    }
}
