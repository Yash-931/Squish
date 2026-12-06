import AVFoundation

public enum VideoCompressionError: Error, LocalizedError {
    case cannotCreateExportSession
    case exportFailed(String)
    case exportCancelled

    public var errorDescription: String? {
        switch self {
        case .cannotCreateExportSession:
            return "Couldn't set up video export for this file."
        case .exportFailed(let message):
            return "Video export failed: \(message)"
        case .exportCancelled:
            return "Video export was cancelled."
        }
    }
}

public struct VideoCompressionResult {
    public let outputURL: URL
    public let byteCount: Int
    public let metTarget: Bool
}

/// Compresses a video toward a target file size using AVFoundation's
/// built-in `fileLengthLimit` — the documented mechanism for this (not a
/// hand-rolled bitrate pipeline): AVFoundation picks the bitrate needed
/// to try to stay under the limit, starting from a high-quality encode.
public struct VideoCompressorEngine {
    public init() {}

    @discardableResult
    public func compress(
        sourceURL: URL,
        targetBytes: Int,
        progress: (@Sendable (Double) -> Void)? = nil
    ) async throws -> VideoCompressionResult {
        let asset = AVURLAsset(url: sourceURL)

        guard let session = AVAssetExportSession(
            asset: asset,
            presetName: AVAssetExportPresetHighestQuality
        ) else {
            throw VideoCompressionError.cannotCreateExportSession
        }

        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mp4")

        session.outputURL = outputURL
        session.outputFileType = .mp4
        session.fileLengthLimit = Int64(targetBytes)

        let progressTask = progress.map { callback in
            Task {
                while !Task.isCancelled {
                    callback(Double(session.progress))
                    if session.status != .exporting && session.status != .waiting {
                        return
                    }
                    try? await Task.sleep(nanoseconds: 100_000_000)
                }
            }
        }

        await withCheckedContinuation { continuation in
            session.exportAsynchronously {
                continuation.resume()
            }
        }
        progressTask?.cancel()

        switch session.status {
        case .completed:
            let attributes = try FileManager.default.attributesOfItem(atPath: outputURL.path)
            let byteCount = (attributes[.size] as? Int) ?? 0
            return VideoCompressionResult(
                outputURL: outputURL,
                byteCount: byteCount,
                metTarget: byteCount <= targetBytes
            )
        case .cancelled:
            throw VideoCompressionError.exportCancelled
        default:
            throw VideoCompressionError.exportFailed(session.error?.localizedDescription ?? "unknown error")
        }
    }
}
