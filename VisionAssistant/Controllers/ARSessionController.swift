import Foundation
import ARKit
import RealityKit
import Combine
import UIKit

final class ARSessionController: NSObject, ObservableObject {

    // MARK: - Published State

    @Published var depthSummary = DepthSummary.zero
    @Published var obstacleProximity: ObstacleProximity = .clear
    @Published var aiResponseText: String = ""
    @Published var isProcessingAI: Bool = false
    @Published var isSupported: Bool = true

    // MARK: - AR

    let arView = ARView(frame: .zero)

    // MARK: - Sub-Controllers

    let speechController = SpeechController()
    private let aiController = AIController()

    // MARK: - Throttling

    private var lastDepthProcessTime: TimeInterval = 0
    private let depthThrottleInterval: TimeInterval = 0.3
    private var previousProximity: ObstacleProximity = .clear

    // MARK: - Init

    override init() {
        super.init()
        configureSession()
    }

    private func configureSession() {
        guard ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth) else {
            isSupported = false
            return
        }

        let config = ARWorldTrackingConfiguration()
        config.frameSemantics = .sceneDepth
        config.planeDetection = [.horizontal, .vertical]

        arView.session.delegate = self
        arView.session.run(config)
    }

    // MARK: - Depth Processing

    private func processDepth(frame: ARFrame) {
        guard let sceneDepth = frame.sceneDepth else { return }

        let depthMap = sceneDepth.depthMap
        CVPixelBufferLockBaseAddress(depthMap, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(depthMap, .readOnly) }

        let width = CVPixelBufferGetWidth(depthMap)
        let height = CVPixelBufferGetHeight(depthMap)
        guard let base = CVPixelBufferGetBaseAddress(depthMap) else { return }

        let floatBuffer = base.assumingMemoryBound(to: Float32.self)
        let bytesPerRow = CVPixelBufferGetBytesPerRow(depthMap)
        let floatsPerRow = bytesPerRow / MemoryLayout<Float32>.size

        let gridRows = DepthGrid.rows
        let gridCols = DepthGrid.cols
        var grid = Array(repeating: Array(repeating: Float(0), count: gridCols), count: gridRows)

        for r in 0..<gridRows {
            let y = (height * (r * 2 + 1)) / (gridRows * 2)
            for c in 0..<gridCols {
                let x = (width * (c * 2 + 1)) / (gridCols * 2)
                grid[r][c] = floatBuffer[y * floatsPerRow + x]
            }
        }

        let summary = DepthGrid(samples: grid)

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.depthSummary = summary
            self.evaluateObstacle(summary)
        }
    }

    private func evaluateObstacle(_ summary: DepthSummary) {
        let minDist = summary.pathDistance

        let newProximity: ObstacleProximity
        if minDist < 1.0 {
            newProximity = .critical
        } else if minDist < 2.0 {
            newProximity = .nearby
        } else if minDist < 3.5 {
            newProximity = .far
        } else {
            newProximity = .clear
        }

        obstacleProximity = newProximity
        previousProximity = newProximity

        speechController.updateProximityHaptic(newProximity)
    }

    // MARK: - Ask What's Ahead

    func askWhatsAhead() {
        guard !isProcessingAI else { return }
        guard let frame = arView.session.currentFrame else { return }

        isProcessingAI = true
        aiResponseText = ""

        let image = captureFrameImage(from: frame)
        let summary = depthSummary

        Task {
            do {
                let response = try await aiController.analyzeScene(
                    image: image,
                    depthSummary: summary
                )
                await MainActor.run {
                    self.aiResponseText = response
                    self.isProcessingAI = false
                    self.speechController.speak(response, interrupt: true)
                }
            } catch {
                await MainActor.run {
                    self.aiResponseText = "Error: \(error.localizedDescription)"
                    self.isProcessingAI = false
                }
            }
        }
    }

    private func captureFrameImage(from frame: ARFrame) -> UIImage {
        let pixelBuffer = frame.capturedImage
        let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
        let context = CIContext()
        guard let cgImage = context.createCGImage(ciImage, from: ciImage.extent) else {
            return UIImage()
        }
        return UIImage(cgImage: cgImage)
    }
}

// MARK: - ARSessionDelegate

extension ARSessionController: ARSessionDelegate {
    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        let now = frame.timestamp
        guard now - lastDepthProcessTime >= depthThrottleInterval else { return }
        lastDepthProcessTime = now
        processDepth(frame: frame)
    }
}
