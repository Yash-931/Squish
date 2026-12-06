import SwiftUI
import AppKit
import PDFKit
import UniformTypeIdentifiers
import SquishCore

struct PDFSplitView: View {
    private enum SplitMode: String, CaseIterable, Identifiable {
        case everyPage = "Every Page"
        case customRanges = "Custom Ranges"
        var id: String { rawValue }
    }

    @State private var sourceURL: URL?
    @State private var pageCount: Int?
    @State private var splitMode: SplitMode = .everyPage
    @State private var rangesText = ""
    @State private var results: [PDFSplitResult] = []
    @State private var errorMessage: String?
    @State private var isFileImporterPresented = false
    @State private var isDropTargeted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Split one PDF into several.")
                .foregroundStyle(.secondary)

            dropZone

            if sourceURL != nil {
                splitControls
            }

            if let errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
            }

            if !results.isEmpty {
                resultsList
            }
        }
        .fileImporter(
            isPresented: $isFileImporterPresented,
            allowedContentTypes: [.pdf],
            onCompletion: handleFileImport
        )
    }

    private var dropZone: some View {
        VStack(spacing: 8) {
            Image(systemName: sourceURL == nil ? "arrow.down.doc" : "doc.fill")
                .font(.system(size: 36))
                .foregroundStyle(.secondary)

            if let sourceURL, let pageCount {
                Text(sourceURL.lastPathComponent)
                    .fontWeight(.medium)
                Text("\(pageCount) pages")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("Drop a PDF here, or")
                    .foregroundStyle(.secondary)
            }

            Button("Choose PDF…") {
                isFileImporterPresented = true
            }
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(
                    isDropTargeted ? Color.accentColor : Color.secondary.opacity(0.3),
                    lineWidth: 2
                )
        )
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted, perform: handleDrop)
    }

    private var splitControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Split by", selection: $splitMode) {
                ForEach(SplitMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 280)
            .labelsHidden()

            if splitMode == .customRanges {
                TextField("e.g. 1-3, 5, 7-9", text: $rangesText)
                    .textFieldStyle(.roundedBorder)
            }

            Button("Split", action: split)
        }
    }

    private var resultsList: some View {
        VStack(alignment: .leading, spacing: 8) {
            Divider()
            ForEach(Array(results.enumerated()), id: \.offset) { _, result in
                HStack {
                    Image(systemName: "doc.fill")
                        .foregroundStyle(.secondary)
                    Text(rangeLabel(result.pageRange))
                    Spacer()
                    Text("\(result.document.pageCount) page\(result.document.pageCount == 1 ? "" : "s")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Button("Save All to Folder…", action: presentFolderPanel)
        }
    }

    private func rangeLabel(_ range: ClosedRange<Int>) -> String {
        range.lowerBound == range.upperBound ? "Page \(range.lowerBound)" : "Pages \(range.lowerBound)–\(range.upperBound)"
    }

    private func handleFileImport(_ result: Result<URL, Error>) {
        switch result {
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
        guard let document = PDFDocument(url: url) else {
            errorMessage = "Couldn't open \(url.lastPathComponent) as a PDF."
            return
        }
        sourceURL = url
        pageCount = document.pageCount
        results = []
        errorMessage = nil
    }

    private func split() {
        guard let sourceURL, let pageCount else { return }
        errorMessage = nil

        do {
            switch splitMode {
            case .everyPage:
                results = try PDFSplitEngine().splitEveryPage(url: sourceURL)
            case .customRanges:
                let ranges = try PDFPageRangeParser().parse(rangesText, pageCount: pageCount)
                results = try PDFSplitEngine().split(url: sourceURL, ranges: ranges)
            }
        } catch {
            errorMessage = error.localizedDescription
            results = []
        }
    }

    private func presentFolderPanel() {
        guard let sourceURL, !results.isEmpty else { return }
        let baseName = sourceURL.deletingPathExtension().lastPathComponent

        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "Choose"
        panel.begin { response in
            guard response == .OK, let folder = panel.url else { return }
            var failureCount = 0
            for result in results {
                let filename = fileName(for: result.pageRange, baseName: baseName)
                if !result.document.write(to: folder.appendingPathComponent(filename)) {
                    failureCount += 1
                }
            }
            if failureCount > 0 {
                errorMessage = "Couldn't save \(failureCount) of \(results.count) file(s)."
            }
        }
    }

    private func fileName(for range: ClosedRange<Int>, baseName: String) -> String {
        if range.lowerBound == range.upperBound {
            return "\(baseName)-page-\(range.lowerBound).pdf"
        }
        return "\(baseName)-pages-\(range.lowerBound)-\(range.upperBound).pdf"
    }
}
