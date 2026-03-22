import Foundation
import WhisperKit

let debugLogPath: String = {
    let p = "/Users/vonwong/transcribe_debug.log"
    FileManager.default.createFile(atPath: p, contents: nil)
    return p
}()

func debugLog(_ msg: String) {
    let line = "\(Date()): \(msg)\n"
    fputs(line, stderr)
    if let data = line.data(using: .utf8),
       let fh = try? FileHandle(forWritingTo: URL(fileURLWithPath: debugLogPath)) {
        fh.seekToEndOfFile()
        fh.write(data)
        try? fh.close()
    }
}

@MainActor
class TranscriptionManager: ObservableObject {
    @Published var isLoading = true
    @Published var isTranscribing = false
    @Published var isProcessing = false
    @Published var rawTranscription: String = ""
    @Published var transcriptionText: String = ""
    @Published var errorMessage: String?
    @Published var transcriptionProgress: Double = 0
    @Published var partialText: String = ""

    private var whisperKit: WhisperKit?

    private let modelPath: String = {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return "\(home)/Library/Application Support/Lagos/models/models/argmaxinc/whisperkit-coreml/openai_whisper-base"
    }()

    func loadModel() async {
        do {
            let computeOptions = ModelComputeOptions(
                melCompute: .cpuAndGPU,
                audioEncoderCompute: .cpuAndNeuralEngine,
                textDecoderCompute: .cpuAndNeuralEngine,
                prefillCompute: .cpuOnly
            )
            whisperKit = try await WhisperKit(
                WhisperKitConfig(
                    modelFolder: modelPath,
                    computeOptions: computeOptions,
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

    nonisolated func transcribeOffMain(kit: WhisperKit, audioPath: String, audioDuration: Double) async throws -> [TranscriptionResult] {
        let totalWindows = max(1, Int(ceil(audioDuration / 30.0)))
        var lastWindowId = -1
        let results = try await kit.transcribe(
            audioPath: audioPath,
            callback: { [weak self] progress in
                let windowId = progress.windowId
                // Only update UI when we move to a new window (not every token)
                let isNewWindow = windowId != lastWindowId
                lastWindowId = windowId
                let text = progress.text
                    .replacingOccurrences(of: "<\\|[^|]+\\|>", with: "", options: .regularExpression)
                    .trimmingCharacters(in: .whitespaces)
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    Task { @MainActor in
                        if !text.isEmpty {
                            self.partialText = text
                        }
                        if isNewWindow {
                            self.transcriptionProgress = min(Double(windowId + 1) / Double(totalWindows), 0.99)
                        }
                    }
                }
                return nil
            }
        )
        return results
    }

    func transcribe(fileURL: URL) async {
        guard let whisperKit = whisperKit else {
            errorMessage = "Model not loaded"
            return
        }

        isTranscribing = true
        transcriptionText = ""
        partialText = ""
        transcriptionProgress = 0
        errorMessage = nil

        do {
            debugLog("[DEBUG] Starting prepareAudio for: \(fileURL.path)")
            let audioPath = try await prepareAudio(fileURL: fileURL)
            // Estimate duration from WAV file size (16kHz, 16-bit mono = 32000 bytes/sec)
            let fileSize = (try? FileManager.default.attributesOfItem(atPath: audioPath)[.size] as? Int) ?? 0
            let estimatedDuration = Double(fileSize) / 32000.0
            let results = try await transcribeOffMain(kit: whisperKit, audioPath: audioPath, audioDuration: estimatedDuration)
            transcriptionProgress = 1.0
            rawTranscription = results.map { $0.text }.joined(separator: " ").trimmingCharacters(in: .whitespaces)
            isTranscribing = false

            // Process through Claude to clean up and summarize
            isProcessing = true
            transcriptionText = try await processWithClaude(rawText: rawTranscription)
            isProcessing = false
        } catch {
            errorMessage = "Failed: \(error.localizedDescription)"
        }

        isTranscribing = false
        isProcessing = false
    }

    /// Process raw transcription through Claude CLI to clean up and summarize.
    private func processWithClaude(rawText: String) async throws -> String {
        try await runClaude(prompt: """
        Clean up this raw voice message transcription. Remove filler words, fix grammar, and remove repetition. Keep it as one continuous text block preserving the speaker's original meaning and flow. Make minimal edits — don't restructure, summarize, or add bullet points. Just make it readable.

        \(rawText)
        """)
    }

    /// Run claude CLI with a prompt via stdin pipe, return output.
    nonisolated static func runClaude(prompt: String) async throws -> String {
        let claudePath = FileManager.default.homeDirectoryForCurrentUser.path
            + "/Library/Application Support/Claude/claude-code/2.1.72/claude"

        let process = Process()
        process.executableURL = URL(fileURLWithPath: claudePath)
        process.arguments = ["--print", "-"]
        var env = ProcessInfo.processInfo.environment
        env.removeValue(forKey: "CLAUDECODE")
        process.environment = env

        let inputPipe = Pipe()
        let outputPipe = Pipe()
        let errorPipe = Pipe()
        process.standardInput = inputPipe
        process.standardOutput = outputPipe
        process.standardError = errorPipe

        return try await withCheckedThrowingContinuation { continuation in
            process.terminationHandler = { _ in
                let data = outputPipe.fileHandleForReading.readDataToEndOfFile()
                if let output = String(data: data, encoding: .utf8), !output.isEmpty {
                    continuation.resume(returning: output.trimmingCharacters(in: .whitespacesAndNewlines))
                } else {
                    let errData = errorPipe.fileHandleForReading.readDataToEndOfFile()
                    let errStr = String(data: errData, encoding: .utf8) ?? "Unknown error"
                    continuation.resume(throwing: NSError(
                        domain: "Transcribe", code: 1,
                        userInfo: [NSLocalizedDescriptionKey: "Claude failed: \(errStr)"]
                    ))
                }
            }
            do {
                try process.run()
                // Write prompt to stdin and close
                inputPipe.fileHandleForWriting.write(prompt.data(using: .utf8)!)
                inputPipe.fileHandleForWriting.closeFile()
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }

    private func runClaude(prompt: String) async throws -> String {
        try await TranscriptionManager.runClaude(prompt: prompt)
    }

    /// Convert opus/ogg files to WAV via ffmpeg; pass other formats through directly.
    private func prepareAudio(fileURL: URL) async throws -> String {
        let ext = fileURL.pathExtension.lowercased()
        guard ["opus", "ogg", "webm"].contains(ext) else {
            return fileURL.path
        }

        let tempDir = FileManager.default.temporaryDirectory
        let wavURL = tempDir.appendingPathComponent(UUID().uuidString + ".wav")

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/opt/homebrew/bin/ffmpeg")
        process.arguments = ["-y", "-nostdin", "-i", fileURL.path, "-ar", "16000", "-ac", "1", "-f", "wav", wavURL.path]
        process.standardInput = Pipe()
        process.standardOutput = Pipe()
        process.standardError = Pipe()

        return try await withCheckedThrowingContinuation { continuation in
            process.terminationHandler = { proc in
                if proc.terminationStatus == 0 {
                    continuation.resume(returning: wavURL.path)
                } else {
                    continuation.resume(throwing: NSError(
                        domain: "Transcribe", code: Int(proc.terminationStatus),
                        userInfo: [NSLocalizedDescriptionKey: "ffmpeg conversion failed"]
                    ))
                }
            }
            do {
                try process.run()
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }
}
