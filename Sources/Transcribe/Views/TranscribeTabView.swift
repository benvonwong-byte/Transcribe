import SwiftUI

struct TranscribeTabView: View {
    @StateObject private var manager = TranscriptionManager()
    var onDiagramRequest: ((String) -> Void)?

    var body: some View {
        VStack(spacing: 0) {
            if manager.isLoading {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("Loading WhisperKit model...")
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if manager.isTranscribing {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("Transcribing...")
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if !manager.transcriptionText.isEmpty {
                VStack(spacing: 16) {
                    ScrollView {
                        Text(manager.transcriptionText)
                            .textSelection(.enabled)
                            .padding()
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    HStack {
                        Button("Diagram this →") {
                            onDiagramRequest?(manager.transcriptionText)
                        }
                        .buttonStyle(.bordered)
                        Spacer()
                    }

                    DropZoneView { url in
                        Task { await manager.transcribe(fileURL: url) }
                    }
                    .frame(height: 120)
                }
                .padding()
            } else {
                DropZoneView { url in
                    Task { await manager.transcribe(fileURL: url) }
                }
            }

            if let error = manager.errorMessage {
                Text(error)
                    .foregroundColor(.red)
                    .font(.caption)
                    .padding()
            }
        }
        .task {
            await manager.loadModel()
        }
    }
}
