import Foundation
import WhisperKit

let home = FileManager.default.homeDirectoryForCurrentUser.path
let modelPath = "\(home)/Library/Application Support/Lagos/models/models/argmaxinc/whisperkit-coreml/openai_whisper-base"
let audioPath = "/tmp/whatsapp_test.wav"

print("Loading model...")
let kit = try await WhisperKit(
    WhisperKitConfig(
        modelFolder: modelPath,
        verbose: false,
        logLevel: .none,
        download: false
    )
)

print("Transcribing...")
let results: [TranscriptionResult] = try await kit.transcribe(audioPath: audioPath)
let text = results.map { $0.text }.joined(separator: " ").trimmingCharacters(in: .whitespaces)
print("\n=== TRANSCRIPTION ===")
print(text)

// Write to file for easy access
try text.write(toFile: "/tmp/transcription.txt", atomically: true, encoding: .utf8)
print("\nSaved to /tmp/transcription.txt")
