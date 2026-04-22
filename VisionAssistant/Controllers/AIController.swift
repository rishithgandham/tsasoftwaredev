import Foundation
import UIKit

final class AIController {
    private let endpoint = "https://api.openai.com/v1/chat/completions"

    func analyzeScene(image: UIImage, depthSummary: DepthSummary) async throws -> String {
        let apiKey = Secrets.openAIAPIKey
        guard apiKey != "YOUR_OPENAI_API_KEY_HERE" else {
            throw AIError.missingAPIKey
        }

        guard let jpegData = image.jpegData(compressionQuality: 0.85) else {
            throw AIError.imageConversionFailed
        }

        let base64Image = jpegData.base64EncodedString()

        let depthText = depthSummary.asTextGrid

        let systemPrompt = """
        You are a navigation assistant for a blind user holding their phone camera forward. \
        You receive a photo plus a supplementary 5×5 LiDAR depth grid. \
        IMPORTANT: Base your object identification and navigation advice PRIMARILY on what you \
        actually see in the photo. The depth grid is only supplementary — use it to estimate \
        distances, but NEVER let it override what the image clearly shows. \
        If the image shows a clear open path in a direction, recommend that direction even if \
        a depth cell happens to read a shorter distance there. \
        You MUST:\
        1. Name the specific objects you see in the photo (e.g. "a wooden chair", "a parked red car"). \
        2. State roughly how far away each object is, using the depth grid only as a distance reference. \
        3. Give one clear, image-based navigation instruction (e.g. "the path is open straight ahead, keep walking forward"). \
        Keep it to 2-3 short sentences. Speak naturally as if talking to the person. Never say "the image shows".
        """

        let userPrompt = """
        Supplementary depth data (use only for distance estimates, not navigation direction):
        \(depthText)

        Look at the photo carefully. Tell me what objects are around me and the best way to navigate.
        """

        let payload: [String: Any] = [
            "model": "gpt-4o",
            "max_tokens": 300,
            "messages": [
                ["role": "system", "content": systemPrompt],
                [
                    "role": "user",
                    "content": [
                        ["type": "text", "text": userPrompt],
                        [
                            "type": "image_url",
                            "image_url": [
                                "url": "data:image/jpeg;base64,\(base64Image)",
                                "detail": "high"
                            ]
                        ]
                    ]
                ]
            ]
        ]

        let jsonData = try JSONSerialization.data(withJSONObject: payload)

        var request = URLRequest(url: URL(string: endpoint)!)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = jsonData
        request.timeoutInterval = 30

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw AIError.invalidResponse
        }

        guard http.statusCode == 200 else {
            let body = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw AIError.apiError(statusCode: http.statusCode, message: body)
        }

        let decoded = try JSONDecoder().decode(AIResponsePayload.self, from: data)
        guard let content = decoded.choices.first?.message.content else {
            throw AIError.emptyResponse
        }

        return content.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
