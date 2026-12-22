import PhotosUI
import SwiftUI
import UIKit

struct VideoFrameScrubberSection<ControlsContent: View>: View {
    @Bindable var scrubber: VideoFrameScrubber
    let pickButtonTitle: String
    let emptyHintText: String
    let onLoadVideoItem: (PhotosPickerItem) async -> Void
    @ViewBuilder let controlsContent: () -> ControlsContent

    @State private var selectedVideoItem: PhotosPickerItem?

    var body: some View {
        let hasVideo = scrubber.hasVideo
        VStack(alignment: .leading, spacing: 12) {
            PhotosPicker(
                selection: $selectedVideoItem,
                matching: .videos,
                photoLibrary: .shared()
            ) {
                Label(
                    hasVideo ? "Обрати інше відео" : pickButtonTitle,
                    systemImage: "video.badge.plus"
                )
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .onChange(of: selectedVideoItem) { _, newItem in
                guard let newItem else { return }
                let loader = onLoadVideoItem
                Task {
                    await loader(newItem)
                }
            }

            if scrubber.isLoadingVideo {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Завантаження відео та кадрів...")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 16)
            } else if let error = scrubber.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
            } else if scrubber.hasVideo {
                videoFramePreview
                timelineControls
                controlsContent()
            } else {
                Text(emptyHintText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var videoFramePreview: some View {
        ZStack(alignment: .topLeading) {
            if let image = scrubber.currentFrameImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
                    .frame(maxHeight: 280)
                    .background(Color.black)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.black.opacity(0.85))
                    .frame(height: 220)
                    .overlay {
                        ProgressView()
                            .tint(.white)
                    }
            }

            HStack(spacing: 6) {
                Text("\(SprintStopwatch.formatPreciseSeconds(scrubber.currentTimeSeconds)) с")
                    .font(.caption.monospacedDigit().weight(.semibold))
                Text("•")
                Text("\(Int(scrubber.frameRate.rounded())) к/с")
                    .font(.caption.monospacedDigit())
                Text("•")
                Text("Кадр \(scrubber.currentFrameIndex)/\(scrubber.totalFramesEstimate)")
                    .font(.caption.monospacedDigit())
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(.ultraThinMaterial, in: Capsule())
            .padding(8)
        }
    }

    private var timelineControls: some View {
        VStack(spacing: 8) {
            Slider(
                value: Binding(
                    get: { scrubber.currentTimeSeconds },
                    set: { scrubber.seek(to: $0) }
                ),
                in: 0...max(scrubber.durationSeconds, 0.01)
            )

            HStack(spacing: 8) {
                Button("-5") {
                    scrubber.stepFrames(-5)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button("-1 кадр") {
                    scrubber.stepFrames(-1)
                }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity)

                Button("+1 кадр") {
                    scrubber.stepFrames(1)
                }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity)

                Button("+5") {
                    scrubber.stepFrames(5)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
    }
}
