import Foundation
import WhisperKit

@MainActor
class TranscriptionManager: ObservableObject {
    @Published var isLoading = true
    @Published var isTranscribing = false
    @Published var transcriptionText: String = ""
    @Published var errorMessage: String?

    private var whisperKit: WhisperKit?

    private let modelPath: String = {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return "\(home)/Library/Application Support/Lagos/models/models/argmaxinc/whisperkit-coreml/openai_whisper-base"
    }()

    func loadModel() async {
        do {
            whisperKit = try await WhisperKit(
                WhisperKitConfig(
                    modelFolder: modelPath,
                    verbose: false,
                    logLevel: .none,
                    download: false
                )
            )
            isLoading = false
        } catch {
            errorMessage = "Failed to load WhisperKit model: \(error.localizedDescription)"
            isLoading = false
        }
    }

    func transcribe(fileURL: URL) async {
        guard let whisperKit = whisperKit else {
            errorMessage = "Model not loaded"
            return
        }

        isTranscribing = true
        transcriptionText = ""
        errorMessage = nil

        do {
            let results: [TranscriptionResult] = try await whisperKit.transcribe(audioPath: fileURL.path)
            transcriptionText = results.map { $0.text }.joined(separator: " ").trimmingCharacters(in: .whitespaces)
        } catch {
            errorMessage = "Transcription failed: \(error.localizedDescription)"
        }

        isTranscribing = false
    }
}
