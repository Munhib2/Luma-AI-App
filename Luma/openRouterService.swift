import Foundation

struct OpenRouterService {
    private static var apiKey: String {
        Bundle.main.object(forInfoDictionaryKey: "OPENROUTER_API_KEY") as? String ?? ""
    }
    
    private static let model = "openrouter/free"
    private static let endpoint = URL(string: "https://openrouter.ai/api/v1/chat/completions")!
    static func sendMessage(history: [ContentView.Message]) async throws -> String {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("LumaApp", forHTTPHeaderField: "X-Title")

        let apiMessages = history.map { message in
            [
                "role": message.role.rawValue,
                "content": message.text
            ]
        }

        let body: [String: Any] = [
            "model": model,
            "messages": apiMessages
        ]

        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            let errorText = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw NSError(domain: "OpenRouter", code: (response as? HTTPURLResponse)?.statusCode ?? -1, userInfo: [NSLocalizedDescriptionKey: errorText])
        }

        let decoded = try JSONDecoder().decode(ChatCompletionResponse.self, from: data)
        return decoded.choices.first?.message.content ?? ""
    }
}

private struct ChatCompletionResponse: Decodable {
    struct Choice: Decodable {
        struct MessageContent: Decodable {
            let content: String
        }
        let message: MessageContent
    }
    let choices: [Choice]
}
