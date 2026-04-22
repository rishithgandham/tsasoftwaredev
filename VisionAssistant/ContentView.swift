import SwiftUI

struct ContentView: View {
    @StateObject private var controller = ARSessionController()

    var body: some View {
        ZStack {
            ARViewContainer(arView: controller.arView)
                .ignoresSafeArea()

            if !controller.isSupported {
                unsupportedOverlay
            } else {
                mainOverlay
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Main Overlay

    private var mainOverlay: some View {
        VStack(spacing: 0) {
            Spacer()

            warningBanner

            if !controller.aiResponseText.isEmpty {
                responseCard
            }

            askButton
                .padding(.bottom, 40)
        }
        .padding(.horizontal, 20)
    }

    // MARK: - Warning Banner

    @ViewBuilder
    private var warningBanner: some View {
        if controller.obstacleProximity == .critical {
            Text("⚠ OBSTACLE — STOP ⚠")
                .font(.headline)
                .fontWeight(.bold)
                .foregroundStyle(.white)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity)
                .background(.red.opacity(0.85), in: RoundedRectangle(cornerRadius: 12))
                .padding(.bottom, 12)
        } else if controller.obstacleProximity == .nearby {
            Text("Caution — Object Nearby")
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundStyle(.white)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .background(.orange.opacity(0.75), in: RoundedRectangle(cornerRadius: 12))
                .padding(.bottom, 12)
        }
    }

    // MARK: - AI Response

    private var responseCard: some View {
        ScrollView {
            Text(controller.aiResponseText)
                .font(.body)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxHeight: 150)
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
        .padding(.bottom, 12)
    }

    // MARK: - Ask Button

    private var askButton: some View {
        Button(action: { controller.askWhatsAhead() }) {
            HStack(spacing: 10) {
                if controller.isProcessingAI {
                    ProgressView()
                        .tint(.white)
                } else {
                    Image(systemName: "eye.fill")
                        .font(.title3)
                }
                Text(controller.isProcessingAI ? "Analyzing…" : "Ask What's Ahead")
                    .fontWeight(.semibold)
                    .font(.title3)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background(
                controller.isProcessingAI
                    ? AnyShapeStyle(.gray)
                    : AnyShapeStyle(.blue.gradient)
            )
            .foregroundStyle(.white)
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .disabled(controller.isProcessingAI)
        .accessibilityLabel("Ask what is ahead")
        .accessibilityHint("Captures the scene and asks AI to describe what is in front of you")
    }

    // MARK: - Unsupported Device

    private var unsupportedOverlay: some View {
        VStack(spacing: 16) {
            Image(systemName: "sensor.fill")
                .font(.system(size: 48))
                .foregroundStyle(.yellow)
            Text("LiDAR Scanner Required")
                .font(.title2.bold())
            Text("This device does not have a LiDAR scanner.\nVision Assistant requires LiDAR for scene depth.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        }
        .padding(32)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24))
        .padding()
    }
}
