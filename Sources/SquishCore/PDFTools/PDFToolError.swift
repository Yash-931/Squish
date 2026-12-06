import Foundation

public enum PDFToolError: Error, Equatable, LocalizedError {
    case cannotLoadDocument
    case noPagesToMerge
    case invalidPageRange

    public var errorDescription: String? {
        switch self {
        case .cannotLoadDocument: return "Couldn't open that file as a PDF."
        case .noPagesToMerge: return "There are no pages to merge."
        case .invalidPageRange: return "That page range is invalid for this document."
        }
    }
}
