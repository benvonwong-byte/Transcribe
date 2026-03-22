import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct DropZoneView: View {
    let onFileDrop: (URL) -> Void
    @State private var isTargeted = false

    var body: some View {
        ZStack {
            DropTargetView(isTargeted: $isTargeted, onFileDrop: onFileDrop)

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
            .allowsHitTesting(false)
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
    }
}

struct DropTargetView: NSViewRepresentable {
    @Binding var isTargeted: Bool
    let onFileDrop: (URL) -> Void

    func makeNSView(context: Context) -> DropNSView {
        let view = DropNSView()
        view.onFileDrop = onFileDrop
        view.onTargetChange = { targeted in
            DispatchQueue.main.async { isTargeted = targeted }
        }
        return view
    }

    func updateNSView(_ nsView: DropNSView, context: Context) {}
}

class DropNSView: NSView {
    var onFileDrop: ((URL) -> Void)?
    var onTargetChange: ((Bool) -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        registerForDraggedTypes([.fileURL])
        debugLog("[DROPVIEW] registered for drag types")
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        registerForDraggedTypes([.fileURL])
    }

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        debugLog("[DROPVIEW] draggingEntered")
        onTargetChange?(true)
        return .copy
    }

    override func draggingExited(_ sender: (any NSDraggingInfo)?) {
        debugLog("[DROPVIEW] draggingExited")
        onTargetChange?(false)
    }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        debugLog("[DROPVIEW] performDragOperation")
        onTargetChange?(false)
        guard let items = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [
            .urlReadingFileURLsOnly: true
        ]) as? [URL], let url = items.first else {
            debugLog("[DROPVIEW] no URL from pasteboard")
            return false
        }
        debugLog("[DROPVIEW] dropped file: \(url.path)")
        onFileDrop?(url)
        return true
    }
}
