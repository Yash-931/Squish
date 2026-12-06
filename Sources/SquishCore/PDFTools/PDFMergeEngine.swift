import PDFKit

/// Combines PDFs into one, in the given order.
public struct PDFMergeEngine {
    public init() {}

    public func merge(urls: [URL]) throws -> PDFDocument {
        guard !urls.isEmpty else { throw PDFToolError.noPagesToMerge }

        let merged = PDFDocument()
        var insertIndex = 0
        for url in urls {
            guard let document = PDFDocument(url: url) else {
                throw PDFToolError.cannotLoadDocument
            }
            for pageIndex in 0..<document.pageCount {
                // Copy each page: inserting a PDFPage into a new document
                // reparents it, which would corrupt the still-open source
                // document if we handed over the original instance.
                guard let page = document.page(at: pageIndex),
                      let copy = page.copy() as? PDFPage
                else { continue }
                merged.insert(copy, at: insertIndex)
                insertIndex += 1
            }
        }

        guard merged.pageCount > 0 else { throw PDFToolError.noPagesToMerge }
        return merged
    }
}
