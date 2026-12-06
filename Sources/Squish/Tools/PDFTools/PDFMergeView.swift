import SwiftUI
import AppKit
import PDFKit
import UniformTypeIdentifiers
import SquishCore

struct PDFMergeView: View {
    private struct Entry: Identifiable {
        let id = UUID()
        let url: URL
        let pageCount: Int
    }

    @State private var entries: [Entry] = []
    @State private var isFileImporterPresented = false
    @State private var isDropTargeted = false
    @State private var mergedDocument: PDFDocument?
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Combine PDFs into one, in the order listed below.")
                .foregroundStyle(.secondary)

            dropZone

            if !entries.isEmpty {
                fileList
            }

            if let errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
            }

            HStack {
                Button("Merge", action: merge)
                    .disabled(entries.count < 2)

                if mergedDocument != nil {
                    Button("Save As…", action: presentSavePanel)
                }
            }
        }
        .fileImporter(
            isPresented: $isFileImporterPresented,
            allowedContentTypes: [.pdf],
            allowsMultipleSelection: true,
            onCompletion: handleFileImport
        )
    }

    private var dropZone: some View {
        VStack(spacing: 8) {
            Image(systemName: "arrow.down.doc")
                .font(.system(size: 36))
                .foregroundStyle(.secondary)
            Text("Drop PDFs here, or")
                .foregroundStyle(.secondary)
            Button("Add PDFs…") {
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

    private var fileList: some View {
        VStack(spacing: 4) {
            ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                HStack {
                    Text("\(index + 1).")
                        .foregroundStyle(.secondary)
                        .frame(width: 24, alignment: .trailing)
                    Text(entry.url.lastPathComponent)
                    Spacer()
                    Text("\(entry.pageCount) pages")
                        .foregroundStyle(.secondary)
                        .font(.caption)
                    Button { moveUp(entry) } label: { Image(systemName: "chevron.up") }
                        .disabled(index == 0)
                    Button { moveDown(entry) } label: { Image(systemName: "chevron.down") }
                        .disabled(index == entries.count - 1)
                    Button { remove(entry) } label: { Image(systemName: "trash") }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.08)))
    }

    private func handleFileImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            add(urls: urls)
        case .failure(let error):
            errorMessage = error.localizedDescription
        }
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        let fileProviders = providers.filter {
            $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier)
        }
        guard !fileProviders.isEmpty else { return false }

        let group = DispatchGroup()
        var droppedURLs: [URL] = []
        for provider in fileProviders {
            group.enter()
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier) { item, _ in
                if let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) {
                    droppedURLs.append(url)
                }
                group.leave()
            }
        }
        group.notify(queue: .main) {
            add(urls: droppedURLs)
        }
        return true
    }

    private func add(urls: [URL]) {
        for url in urls {
            guard let document = PDFDocument(url: url) else {
                errorMessage = "Couldn't open \(url.lastPathComponent) as a PDF."
                continue
            }
            entries.append(Entry(url: url, pageCount: document.pageCount))
        }
        mergedDocument = nil
    }

    private func moveUp(_ entry: Entry) {
        guard let index = entries.firstIndex(where: { $0.id == entry.id }), index > 0 else { return }
        entries.swapAt(index, index - 1)
        mergedDocument = nil
    }

    private func moveDown(_ entry: Entry) {
        guard let index = entries.firstIndex(where: { $0.id == entry.id }), index < entries.count - 1 else { return }
        entries.swapAt(index, index + 1)
        mergedDocument = nil
    }

    private func remove(_ entry: Entry) {
        entries.removeAll { $0.id == entry.id }
        mergedDocument = nil
    }

    private func merge() {
        errorMessage = nil
        do {
            mergedDocument = try PDFMergeEngine().merge(urls: entries.map { $0.url })
        } catch {
            errorMessage = "Couldn't merge: \(error.localizedDescription)"
            mergedDocument = nil
        }
    }

    private func presentSavePanel() {
        guard let mergedDocument else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = "merged"
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            if !mergedDocument.write(to: url) {
                errorMessage = "Couldn't save the merged PDF."
            }
        }
    }
}
