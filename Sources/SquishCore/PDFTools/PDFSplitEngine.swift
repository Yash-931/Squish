import PDFKit

public struct PDFSplitResult {
    public let pageRange: ClosedRange<Int>
    public let document: PDFDocument
}

/// Splits one PDF into several, by 1-based inclusive page ranges.
public struct PDFSplitEngine {
    public init() {}

    public func split(url: URL, ranges: [ClosedRange<Int>]) throws -> [PDFSplitResult] {
        guard let source = PDFDocument(url: url) else {
            throw PDFToolError.cannotLoadDocument
        }
        return try split(document: source, ranges: ranges)
    }

    func split(document source: PDFDocument, ranges: [ClosedRange<Int>]) throws -> [PDFSplitResult] {
        let pageCount = source.pageCount
        guard pageCount > 0 else { throw PDFToolError.noPagesToMerge }

        return try ranges.map { range in
            guard range.lowerBound >= 1, range.upperBound <= pageCount else {
                throw PDFToolError.invalidPageRange
            }

            let output = PDFDocument()
            var insertIndex = 0
            for pageNumber in range {
                guard let page = source.page(at: pageNumber - 1),
                      let copy = page.copy() as? PDFPage
                else { continue }
                output.insert(copy, at: insertIndex)
                insertIndex += 1
            }
            return PDFSplitResult(pageRange: range, document: output)
        }
    }

    /// Convenience: one output document per page.
    public func splitEveryPage(url: URL) throws -> [PDFSplitResult] {
        guard let source = PDFDocument(url: url) else {
            throw PDFToolError.cannotLoadDocument
        }
        guard source.pageCount > 0 else { throw PDFToolError.noPagesToMerge }
        let ranges = (1...source.pageCount).map { $0...$0 }
        return try split(document: source, ranges: ranges)
    }
}
