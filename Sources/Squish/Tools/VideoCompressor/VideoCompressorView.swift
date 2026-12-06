import SwiftUI
import AppKit
import UniformTypeIdentifiers
import SquishCore

struct VideoCompressorView: View {
    private let engine = VideoCompressorEngine()

    @State private var sourceURL: URL?
    @State private var originalByteCount: Int?
    @State private var targetValueText = "10"
    @State private var targetUnit: TargetSizeField.Unit = .mb
    @State private var isProcessing = false
    @State private var progress: Double = 0
    @State private var isDropTargeted = false
    @State private var isFileImporterPresented = false
    @State private var result: VideoCompressionResult?
    @State private var errorMessage: String?

    private var targetBytes: Int? {
        TargetSizeField.Unit.targetBytes(valueText: targetValueText, unit: targetUnit)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Video Compressor")
                .font(.title2.bold())
            Text("Compress a video down to a target file size. Output is always .mp4.")
                .foregroundStyle(.secondary)

            dropZone
            targetSizeControls

            if isProcessing {
                ProgressView(value: progress)
            }

            if let errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
            }

            if let result {
                resultView(result)
            }

            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .fileImporter(
            isPresented: $isFileImporterPresented,
            allowedContentTypes: [.movie],
            onCompletion: handleFileImport
        )
    }

    private var dropZone: some View {
        VStack(spacing: 8) {
            Image(systemName: sourceURL == nil ? "arrow.down.doc" : "film.fill")
                .font(.system(size: 36))
                .foregroundStyle(.secondary)

            if let sourceURL {
                Text(sourceURL.lastPathComponent)
                    .fontWeight(.medium)
                if let originalByteCount {
                    Text(ByteFormatter.string(for: originalByteCount))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else {
                Text("Drop a video here, or")
                    .foregroundStyle(.secondary)
            }

            Button("Choose Video…") {
                isFileImporterPresented = true
            }
        }
        .frame(maxWidth: .infinity)
        .padding(32)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(
                    isDropTargeted ? Color.accentColor : Color.secondary.opacity(0.3),
                    lineWidth: 2
                )
        )
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted, perform: handleDrop)
    }

    private var targetSizeControls: some View {
        HStack {
            TargetSizeField(valueText: $targetValueText, unit: $targetUnit)

            Spacer()

            Button(action: compress) {
                if isProcessing {
                    Text("Compressing…")
                } else {
                    Text("Compress")
                }
            }
            .disabled(sourceURL == nil || targetBytes == nil || isProcessing)
        }
    }

    private func resultView(_ result: VideoCompressionResult) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Divider()
            HStack {
                Image(systemName: result.metTarget ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .foregroundStyle(result.metTarget ? .green : .orange)
                Text(ByteFormatter.string(for: result.byteCount))
                    .fontWeight(.medium)
            }
            if !result.metTarget {
                Text("Couldn't reach the target size — this is the smallest this video could get.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Button("Save As…") {
                presentSavePanel(for: result)
            }
        }
    }

    private var defaultExportFilename: String {
        guard let sourceURL else { return "compressed" }
        return sourceURL.deletingPathExtension().lastPathComponent + "-compressed"
    }

    private func handleFileImport(_ importResult: Result<URL, Error>) {
        switch importResult {
        case .success(let url):
            load(url: url)
        case .failure(let error):
            errorMessage = error.localizedDescription
        }
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first(
            where: { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }
        ) else {
            return false
        }

        provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier) { item, _ in
            guard let data = item as? Data,
                  let url = URL(dataRepresentation: data, relativeTo: nil)
            else { return }
            DispatchQueue.main.async {
                load(url: url)
            }
        }
        return true
    }

    private func load(url: URL) {
        sourceURL = url
        result = nil
        errorMessage = nil
        progress = 0

        if let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
           let size = attributes[.size] as? Int {
            originalByteCount = size
        } else {
            originalByteCount = nil
        }
    }

    private func compress() {
        guard let sourceURL, let targetBytes else { return }
        isProcessing = true
        progress = 0
        errorMessage = nil
        if let previousOutput = result?.outputURL {
            try? FileManager.default.removeItem(at: previousOutput)
        }
        result = nil

        let engine = self.engine
        Task {
            do {
                let compressed = try await engine.compress(
                    sourceURL: sourceURL,
                    targetBytes: targetBytes
                ) { value in
                    Task { @MainActor in
                        progress = value
                    }
                }
                result = compressed
            } catch {
                errorMessage = "Couldn't compress this video: \(error.localizedDescription)"
            }
            isProcessing = false
        }
    }

    private func presentSavePanel(for result: VideoCompressionResult) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.mpeg4Movie]
        panel.nameFieldStringValue = defaultExportFilename
        panel.begin { response in
            guard response == .OK, let destinationURL = panel.url else { return }
            do {
                if FileManager.default.fileExists(atPath: destinationURL.path) {
                    try FileManager.default.removeItem(at: destinationURL)
                }
                try FileManager.default.copyItem(at: result.outputURL, to: destinationURL)
                try? FileManager.default.removeItem(at: result.outputURL)
            } catch {
                errorMessage = "Couldn't save file: \(error.localizedDescription)"
            }
        }
    }
}
