import Foundation

/// Human-readable file sizes (e.g. "482 KB"), shared by any tool that
/// reports before/after sizes.
enum ByteFormatter {
    private static let formatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter
    }()

    static func string(for byteCount: Int) -> String {
        formatter.string(fromByteCount: Int64(byteCount))
    }
}
