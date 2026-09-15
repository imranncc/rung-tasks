import Testing
import Foundation
@testable import RungCore

/// The translation layer is the part that can silently produce a request the
/// other API accepts and misreads, so it is checked shape by shape rather than
/// by whether a call comes back 200.
// Serialized: these share one UserDefaults, so a parallel test switching the
// provider underneath another is a race, not a finding.
@Suite("Talking to any provider", .serialized)
struct ProviderTests {

    private func useOpenAI() {
        UserDefaults.standard.set(AssistProvider.openAI.rawValue, forKey: "ai.provider")
    }
    private func useAnthropic() {
        UserDefaults.standard.set(AssistProvider.anthropic.rawValue, forKey: "ai.provider")
    }

    @Test("A key is matched to the company that issued it")
    func detectsProviderFromKey() {
        #expect(AssistProvider.detect(fromKey: "sk-ant-api03-abc") == .anthropic)
        #expect(AssistProvider.detect(fromKey: "AIzaSyBxxxxxx") == .gemini)
        #expect(AssistProvider.detect(fromKey: "sk-proj-abc123") == .openAI)
        // A self-hosted server's key looks like nothing in particular, and
        // guessing wrong there is worse than not guessing.
        #expect(AssistProvider.detect(fromKey: "ollama") == nil)
    }

    @Test("Anthropic keeps its original Keychain slot so an existing key survives")
    func anthropicKeychainAccountUnchanged() {
        #expect(AssistProvider.anthropic.keychainAccount == Keychain.apiKeyAccount)
        // Each provider gets its own, so switching back doesn't mean pasting again.
        let accounts = AssistProvider.allCases.map(\.keychainAccount)
        #expect(Set(accounts).count == accounts.count)
    }

    @Test("A trailing slash on a custom server doesn't become a double slash")
    func baseURLIsNormalised() {
        UserDefaults.standard.set(AssistProvider.compatible.rawValue, forKey: "ai.provider")
        UserDefaults.standard.set("http://localhost:11434/v1/", forKey: "ai.baseURL")
        #expect(AssistSettings.base == "http://localhost:11434/v1")
        useAnthropic()
    }

    @Test("An OpenAI answer is read back into Anthropic's shape")
    func parsesOpenAIToolCall() throws {
        useOpenAI()
        defer { useAnthropic() }

        let json = """
        {"choices":[{"message":{"role":"assistant","content":"Staging two.",
         "tool_calls":[{"id":"call_1","type":"function","function":
         {"name":"stage_changes","arguments":"{\\"group\\":\\"2QQ9\\"}"}}]}}]}
        """
        let turn = try #require(AssistAPI.parseTurn(Data(json.utf8)))

        #expect(turn.text == "Staging two.")
        #expect(turn.uses.count == 1)
        #expect(turn.uses[0].id == "call_1")
        #expect(turn.uses[0].name == "stage_changes")
        #expect(turn.uses[0].input["group"] as? String == "2QQ9")

        // rawContent goes straight back onto the wire, so it has to come back
        // in the one format the rest of the loop understands.
        #expect(turn.rawContent.count == 2)
        #expect(turn.rawContent[0]["type"] as? String == "text")
        #expect(turn.rawContent[1]["type"] as? String == "tool_use")
        #expect(turn.rawContent[1]["name"] as? String == "stage_changes")
    }

    @Test("An Anthropic answer still parses unchanged")
    func parsesAnthropic() throws {
        useAnthropic()
        let json = """
        {"content":[{"type":"text","text":"Done."},
                    {"type":"tool_use","id":"tu_1","name":"list_tasks","input":{"query":"quiz"}}]}
        """
        let turn = try #require(AssistAPI.parseTurn(Data(json.utf8)))
        #expect(turn.text == "Done.")
        #expect(turn.uses.count == 1)
        #expect(turn.uses[0].name == "list_tasks")
        #expect(turn.uses[0].input["query"] as? String == "quiz")
    }

    @Test("Gemini's model ids lose the prefix the chat endpoint won't take")
    func stripsGeminiModelPrefix() {
        let json = #"{"data":[{"id":"models/gemini-2.5-pro"},{"id":"gpt-5"}]}"#
        let ids = AssistAPI.parseModels(Data(json.utf8))
        #expect(ids == ["gemini-2.5-pro", "gpt-5"])
    }

    @Test("A tool result becomes its own message, still behind the call it answers")
    func toolResultsBecomeTheirOwnMessages() throws {
        useOpenAI()
        defer { useAnthropic() }

        let wire: [[String: Any]] = [
            ["role": "user", "content": [["type": "text", "text": "add my quizzes"]]],
            ["role": "assistant", "content": [
                ["type": "tool_use", "id": "call_1", "name": "list_tasks", "input": [:] as [String: Any]]]],
            ["role": "user", "content": [
                ["type": "tool_result", "tool_use_id": "call_1", "content": "nothing yet"]]],
        ]

        let body = AssistAPI.openAIBodyForTesting(system: "be terse", messages: wire)
        let messages = try #require(body["messages"] as? [[String: Any]])

        #expect(messages[0]["role"] as? String == "system")
        #expect(messages[1]["role"] as? String == "user")

        // The assistant's call, then immediately the result for it - the order
        // the API checks.
        #expect(messages[2]["role"] as? String == "assistant")
        let calls = try #require(messages[2]["tool_calls"] as? [[String: Any]])
        #expect(calls[0]["id"] as? String == "call_1")

        #expect(messages[3]["role"] as? String == "tool")
        #expect(messages[3]["tool_call_id"] as? String == "call_1")
        #expect(messages[3]["content"] as? String == "nothing yet")
    }

    @Test("An attached page travels as an image the other API recognises")
    func imageBlocksAreTranslated() throws {
        useOpenAI()
        defer { useAnthropic() }

        let wire: [[String: Any]] = [
            ["role": "user", "content": [
                ["type": "image",
                 "source": ["type": "base64", "media_type": "image/png", "data": "QUJD"]],
                ["type": "text", "text": "what's due here"]]],
        ]
        let body = AssistAPI.openAIBodyForTesting(system: "", messages: wire)
        let messages = try #require(body["messages"] as? [[String: Any]])
        let parts = try #require(messages[0]["content"] as? [[String: Any]])

        #expect(parts[0]["type"] as? String == "image_url")
        let url = try #require((parts[0]["image_url"] as? [String: Any])?["url"] as? String)
        #expect(url == "data:image/png;base64,QUJD")
        #expect(parts[1]["type"] as? String == "text")
    }

    @Test("Tools are restated as functions")
    func toolsAreTranslated() throws {
        useOpenAI()
        defer { useAnthropic() }

        let body = AssistAPI.openAIBodyForTesting(
            system: "",
            messages: [],
            tools: [["name": "ask",
                     "description": "one question",
                     "input_schema": ["type": "object"] as [String: Any]]])
        let tools = try #require(body["tools"] as? [[String: Any]])
        #expect(tools[0]["type"] as? String == "function")
        let fn = try #require(tools[0]["function"] as? [String: Any])
        #expect(fn["name"] as? String == "ask")
        #expect(fn["description"] as? String == "one question")
        #expect(fn["parameters"] is [String: Any])
    }
}
