import Foundation

struct AIResponsePayload: Decodable {
    let choices: [Choice]

    struct Choice: Decodable {
        let message: Message
    }

    struct Message: Decodable {
        let content: String
    }
}

enum AIError: LocalizedError {
    case imageConversionFailed
    case invalidResponse
    case apiError(statusCode: Int, message: String)
    case emptyResponse
    case missingAPIKey

    var errorDescription: String? {
        switch self {
        case .imageConversionFailed:
            return "Failed to convert camera frame to image data"
        case .invalidResponse:
            return "Received an invalid response from the server"
        case .apiError(let code, let message):
            return "API error (\(code)): \(message)"
        case .emptyResponse:
            return "AI returned an empty response"
        case .missingAPIKey:
            return "OpenAI API key is not configured"
        }
    }
}
