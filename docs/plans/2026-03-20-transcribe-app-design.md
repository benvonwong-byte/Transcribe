# WhatsApp Voice Message Transcriber & Conversation Mapper

## Overview

A native macOS Swift app with two features:
1. **Transcribe** — drag & drop WhatsApp voice messages, get text transcriptions using WhisperKit
2. **Diagram** — paste a conversation transcript (or use a transcription), and Claude extracts ideas & connections rendered as an interactive flowchart

## Architecture

- **SwiftUI** single-window app with two tabs (Transcribe / Diagram)
- **WhisperKit** Swift Package for audio transcription, pointed at existing CoreML models at `~/Library/Application Support/Lagos/models/models/argmaxinc/whisperkit-coreml/openai_whisper-base/`
- **Claude OAuth** for LLM-powered idea extraction (no API key needed — users sign in with their Claude account)
- **WKWebView** embedding Cytoscape.js for interactive diagram rendering

## Tab 1: Transcribe

### UI Flow
1. App shows a drop zone: "Drop voice message here"
2. User drags an audio file onto the window
3. Drop zone shows "Transcribing..." spinner
4. Transcription text appears as selectable text
5. User can drop another file to start over

### Technical Details
- Accepts `.opus`, `.ogg`, `.m4a`, `.mp3`, `.wav` formats
- WhisperKit loaded once on app launch, reused across transcriptions
- Model path: `~/Library/Application Support/Lagos/models/models/argmaxinc/whisperkit-coreml/openai_whisper-base/`
- Audio conversion handled by AVFoundation if needed (WhisperKit expects 16kHz mono WAV)

## Tab 2: Diagram

### UI Flow
1. User pastes a conversation transcript into a text area (or clicks "Diagram this" after a transcription)
2. App sends transcript to Claude via OAuth asking it to extract ideas and connections
3. Claude returns structured JSON: `{nodes: [{id, label, summary}], edges: [{source, target, relationship}]}`
4. Cytoscape.js renders an interactive force-directed flowchart in a WKWebView
5. Nodes are draggable, zoomable, pannable

### Technical Details
- **Claude OAuth**: Uses OAuth 2.0 PKCE flow to authenticate with Claude — no API key storage needed
- **Prompt**: System prompt instructs Claude to extract main ideas as nodes and logical connections as edges, returning structured JSON
- **Cytoscape.js**: Loaded from a bundled HTML file in the app resources, communicates with Swift via WKWebView message handlers
- **Layout**: CoSE (Compound Spring Embedder) force-directed layout for organic positioning
- **Styling**: Card-like nodes with rounded corners, labeled edges showing relationships

## Components

| Component | Responsibility |
|---|---|
| `TranscribeApp` | App entry point, tab navigation |
| `DropZoneView` | Drag & drop UI for audio files |
| `TranscriptionView` | Displays transcription result text |
| `TranscriptionManager` | Loads WhisperKit, runs transcription |
| `DiagramInputView` | Text area for pasting transcripts |
| `DiagramWebView` | WKWebView wrapper for Cytoscape.js |
| `ClaudeOAuthManager` | OAuth 2.0 PKCE flow with Claude |
| `ConversationAnalyzer` | Sends transcript to Claude, parses response |
| `diagram.html` | Bundled HTML/JS with Cytoscape.js rendering |

## Dependencies

- **WhisperKit** (Swift Package) — `github.com/argmaxinc/WhisperKit`
- **Cytoscape.js** (bundled JS) — loaded from app resources in WebView
- No other external dependencies

## Out of Scope

- Conversation history / persistence
- Settings / preferences
- Clipboard auto-copy
- Direct WhatsApp integration
- Editing diagram nodes/content
