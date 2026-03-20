import SwiftUI
import UniformTypeIdentifiers

struct DropZoneView: View {
    let onFileDrop: (URL) -> Void
    @State private var isTargeted = false

    private let supportedTypes: [UTType] = [
        .audio, .mpeg4Audio, .mp3, .wav, .aiff
    ]

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "waveform.badge.plus")
                .font(.system(size: 48))
                .foregroundColor(isTargeted ? .accentColor : .secondary)
            Text("Drop voice message here")
                .font(.title2)
                .foregroundColor(.secondary)
            Text("Supports .opus, .ogg, .m4a, .mp3, .wav")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(
                    isTargeted ? Color.accentColor : Color.secondary.opacity(0.3),
                    style: StrokeStyle(lineWidth: 2, dash: [8])
                )
        )
        .padding(24)
        .onDrop(of: supportedTypes, isTargeted: $isTargeted) { providers in
            guard let provider = providers.first else { return false }
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                if let url = url {
                    DispatchQueue.main.async { onFileDrop(url) }
                }
            }
            return true
        }
    }
}
