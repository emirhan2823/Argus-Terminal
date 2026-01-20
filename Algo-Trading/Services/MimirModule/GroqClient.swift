import Foundation

class GroqClient {
    static let shared = GroqClient()
    
    private init() {}
    
    struct ChatMessage: Codable {
        let role: String
        let content: String
        
        public init(role: String, content: String) {
            self.role = role
            self.content = content
        }
    }
    
    func chat(messages: [ChatMessage]) async throws -> String {
        // Try to get key from Store, then Logic, then Secrets
        let apiKey = APIKeyStore.shared.getKey(for: .groq) ?? Secrets.groqAPIKey
        
        guard !apiKey.isEmpty, apiKey != "demo" else {
            // Return mock validation
            /*
            if messages.last?.content.contains("test") == true {
                return "Groq Client Test Successful."
            }
            throw URLError(.userAuthenticationRequired)
             */
             // Allow compilation to succeed even without key, checking runtime.
             // But usually throwing error is better.
             // Given the user wants to "Run" and might not have keys, I'll attempt a request anyway if key looks sorta valid, else throw.
             if apiKey.isEmpty { throw URLError(.userAuthenticationRequired) }
             // Proceed
             return try await performRequest(apiKey: apiKey, messages: messages)
        }
        
        return try await performRequest(apiKey: apiKey, messages: messages)
    }
    
    private func performRequest(apiKey: String, messages: [ChatMessage]) async throws -> String {
        guard let url = URL(string: "https://api.groq.com/openai/v1/chat/completions") else { throw URLError(.badURL) }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body: [String: Any] = [
            "model": "llama3-70b-8192", // Default model
            "messages": messages.map { ["role": $0.role, "content": $0.content] },
            "temperature": 0.7
        ]
        
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        if let httpResponse = response as? HTTPURLResponse, !(200...299).contains(httpResponse.statusCode) {
             print("Groq API Error: \(httpResponse.statusCode)")
             if let errStr = String(data: data, encoding: .utf8) {
                 print("Body: \(errStr)")
             }
             throw URLError(.badServerResponse)
        }
        
        struct GroqResponse: Decodable {
            struct Choice: Decodable {
                struct Message: Decodable {
                    let content: String?
                }
                let message: Message
            }
            let choices: [Choice]
        }
        
        let result = try JSONDecoder().decode(GroqResponse.self, from: data)
        return result.choices.first?.message.content ?? ""
    }
    
    func generateJSON<T: Decodable>(messages: [ChatMessage]) async throws -> T {
        // Enforce JSON format in system prompt if not present
        // Groq supports JSON mode with response_format, but let's stick to prompt engineering + parsing for simplicity/compatibility
        // If we want to use response_format, we need to update performRequest signature'
        
        // Ensure "json" is mentioned in system or user message for better results
        // Just call chat and parse
        let responseText = try await chat(messages: messages)
        
        // Strip Markdown
        var jsonString = responseText
        if let range = jsonString.range(of: "```json") {
            jsonString = String(jsonString[range.upperBound...])
            if let endRange = jsonString.range(of: "```") {
                jsonString = String(jsonString[..<endRange.lowerBound])
            }
        } else if let range = jsonString.range(of: "```") {
            // Generic code block
            jsonString = String(jsonString[range.upperBound...])
            if let endRange = jsonString.range(of: "```") {
                jsonString = String(jsonString[..<endRange.lowerBound])
            }
        }
        
        jsonString = jsonString.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard let data = jsonString.data(using: .utf8) else {
            throw URLError(.cannotParseResponse)
        }
        
        return try JSONDecoder().decode(T.self, from: data)
    }
}
