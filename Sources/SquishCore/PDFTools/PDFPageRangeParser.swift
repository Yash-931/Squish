import Foundation

public enum PDFPageRangeParseError: Error, Equatable, LocalizedError {
    case empty
    case invalidToken(String)
    case outOfBounds(String)

    public var errorDescription: String? {
        switch self {
        case .empty:
            return "Enter at least one page or page range."
        case .invalidToken(let token):
            return "\"\(token)\" isn't a valid page or range."
        case .outOfBounds(let token):
            return "\"\(token)\" is outside this document's pages."
        }
    }
}

/// Parses comma-separated page lists like "1-3, 5, 7-9" into 1-based,
/// inclusive page ranges, validated against a document's page count.
public struct PDFPageRangeParser {
    public init() {}

    public func parse(_ text: String, pageCount: Int) throws -> [ClosedRange<Int>] {
        let tokens = text
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        guard !tokens.isEmpty else { throw PDFPageRangeParseError.empty }

        return try tokens.map { try parseToken($0, pageCount: pageCount) }
    }

    private func parseToken(_ token: String, pageCount: Int) throws -> ClosedRange<Int> {
        if let dashIndex = token.firstIndex(of: "-") {
            let lowerText = token[token.startIndex..<dashIndex].trimmingCharacters(in: .whitespaces)
            let upperText = token[token.index(after: dashIndex)...].trimmingCharacters(in: .whitespaces)
            guard let lower = Int(lowerText), let upper = Int(upperText), lower <= upper else {
                throw PDFPageRangeParseError.invalidToken(token)
            }
            guard lower >= 1, upper <= pageCount else {
                throw PDFPageRangeParseError.outOfBounds(token)
            }
            return lower...upper
        }

        guard let page = Int(token) else {
            throw PDFPageRangeParseError.invalidToken(token)
        }
        guard page >= 1, page <= pageCount else {
            throw PDFPageRangeParseError.outOfBounds(token)
        }
        return page...page
    }
}
