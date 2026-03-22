import SwiftUI

struct TranscribeTabView: View {
    @StateObject private var manager = TranscriptionManager()
    var onDiagramRequest: ((String) -> Void)?

    var body: some View {
        VStack(spacing: 0) {
            let _ = debugLog("[VIEW] isLoading=\(manager.isLoading) isTranscribing=\(manager.isTranscribing) hasText=\(!manager.transcriptionText.isEmpty)")
            if manager.isLoading {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("Loading WhisperKit model...")
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if manager.isProcessing {
                VStack(spacing: 16) {
                    Spacer()
                    ProgressView()
                        .controlSize(.large)
                    Text("Processing with Claude...")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    if !manager.rawTranscription.isEmpty {
                        ScrollView {
                            Text(manager.rawTranscription)
                                .font(.caption)
                                .foregroundColor(.secondary.opacity(0.5))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal)
                        }
                        .frame(maxHeight: 150)
                    }
                    Spacer()
                }
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if manager.isTranscribing {
                VStack(spacing: 16) {
                    Spacer()
                    ProgressView(value: manager.transcriptionProgress)
                        .progressViewStyle(.linear)
                        .frame(maxWidth: 300)
                        .animation(.easeInOut(duration: 0.3), value: manager.transcriptionProgress)
                    Text(manager.transcriptionProgress > 0
                         ? "\(Int(manager.transcriptionProgress * 100))% — Transcribing..."
                         : "Transcribing...")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    if !manager.partialText.isEmpty {
                        ScrollView {
                            Text(manager.partialText)
                                .font(.body)
                                .foregroundColor(.secondary.opacity(0.7))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal)
                        }
                        .frame(maxHeight: 200)
                    }
                    Spacer()
                }
                .padding()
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
                Button("Or click to browse...") {
                    let panel = NSOpenPanel()
                    panel.allowedContentTypes = [.audio, .mpeg4Audio, .mp3]
                    panel.allowsOtherFileTypes = true
                    panel.canChooseFiles = true
                    if panel.runModal() == .OK, let url = panel.url {
                        Task { await manager.transcribe(fileURL: url) }
                    }
                }
                .buttonStyle(.link)
                .padding(.bottom, 8)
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
