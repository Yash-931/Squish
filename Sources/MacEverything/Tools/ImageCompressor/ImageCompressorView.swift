import SwiftUI
import AppKit
import UniformTypeIdentifiers
import MacEverythingCore

struct ImageCompressorView: View {
    private enum SizeUnit: String, CaseIterable, Identifiable {
        case kb = "KB"
        case mb = "MB"

        var id: String { rawValue }

        var bytesPerUnit: Int {
            switch self {
            case .kb: return 1024
            case .mb: return 1024 * 1024
            }
        }
    }

    private let engine = ImageCompressorEngine()

    @State private var sourceURL: URL?
    @State private var originalByteCount: Int?
    @State private var targetValueText = "500"
    @State private var targetUnit: SizeUnit = .kb
    @State private var isProcessing = false
    @State private var isDropTargeted = false
    @State private var isFileImporterPresented = false
    @State private var result: ImageCompressionResult?
    @State private var errorMessage: String?

    private var targetBytes: Int? {
        guard let value = Double(targetValueText), value > 0 else { return nil }
        return Int(value * Double(targetUnit.bytesPerUnit))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Image Compressor")
                .font(.title2.bold())
            Text("Compress an image down to a target file size. Output is always JPEG.")
                .foregroundStyle(.secondary)

            dropZone
            targetSizeControls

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
            allowedContentTypes: [.image],
            onCompletion: handleFileImport
        )
    }

    private var dropZone: some View {
        VStack(spacing: 8) {
            Image(systemName: sourceURL == nil ? "arrow.down.doc" : "photo.fill")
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
                Text("Drop an image here, or")
                    .foregroundStyle(.secondary)
            }

            Button("Choose Image…") {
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
            Text("Target size:")
            TextField("500", text: $targetValueText)
                .frame(width: 80)
                .textFieldStyle(.roundedBorder)
            Picker("Unit", selection: $targetUnit) {
                ForEach(SizeUnit.allCases) { unit in
                    Text(unit.rawValue).tag(unit)
                }
            }
            .labelsHidden()
            .frame(width: 80)

            Spacer()

            Button(action: compress) {
                if isProcessing {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Text("Compress")
                }
            }
            .disabled(sourceURL == nil || targetBytes == nil || isProcessing)
        }
    }

    private func resultView(_ result: ImageCompressionResult) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Divider()
            HStack {
                Image(systemName: result.metTarget ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .foregroundStyle(result.metTarget ? .green : .orange)
                Text(ByteFormatter.string(for: result.data.count))
                    .fontWeight(.medium)
                Text(resultDetailText(result))
                    .foregroundStyle(.secondary)
            }
            if !result.metTarget {
                Text("Couldn't reach the target size — this is the smallest this image could get.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Button("Save As…") {
                presentSavePanel(for: result)
            }
        }
    }

    private func resultDetailText(_ result: ImageCompressionResult) -> String {
        var detail = "at \(Int(result.quality * 100))% quality"
        if result.scale < 1 {
            detail += ", \(Int(result.scale * 100))% size"
        }
        return detail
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
        errorMessage = nil
        result = nil

        let engine = self.engine
        Task {
            do {
                let compressed = try await Task.detached(priority: .userInitiated) {
                    try engine.compress(sourceURL: sourceURL, targetBytes: targetBytes)
                }.value
                result = compressed
            } catch {
                errorMessage = "Couldn't compress this image: \(error.localizedDescription)"
            }
            isProcessing = false
        }
    }

    private func presentSavePanel(for result: ImageCompressionResult) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.jpeg]
        panel.nameFieldStringValue = defaultExportFilename
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            do {
                try result.data.write(to: url)
            } catch {
                errorMessage = "Couldn't save file: \(error.localizedDescription)"
            }
        }
    }
}
