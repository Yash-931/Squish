import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

public enum ImageCompressionError: Error {
    case cannotLoadImage
    case cannotCreateDestination
    case cannotFinalize
}

public struct ImageCompressionResult {
    public let data: Data
    public let quality: CGFloat
    public let scale: CGFloat
    public let metTarget: Bool
}

/// Compresses images to at or below a target byte size.
///
/// Always outputs JPEG: it's the only common format with a quality knob
/// that lets us search for a target size at all. (PNG is lossless; HEIC
/// would work too but adds encoder complexity for no benefit here.) This
/// also means transparency is flattened away, same as any JPEG export.
public struct ImageCompressorEngine {
    /// Quality values below this stop being worth trying — JPEG artifacts
    /// dominate and further reduction barely shrinks the file.
    private static let minQuality: CGFloat = 0.02
    private static let qualitySearchIterations = 8
    private static let maxDownscalePasses = 6
    private static let downscaleFactor: CGFloat = 0.7

    public init() {}

    public func compress(sourceURL: URL, targetBytes: Int) throws -> ImageCompressionResult {
        guard let imageSource = CGImageSourceCreateWithURL(sourceURL as CFURL, nil),
              let originalImage = CGImageSourceCreateImageAtIndex(imageSource, 0, nil)
        else {
            throw ImageCompressionError.cannotLoadImage
        }
        return try compress(cgImage: originalImage, targetBytes: targetBytes)
    }

    func compress(cgImage originalImage: CGImage, targetBytes: Int) throws -> ImageCompressionResult {
        var scale: CGFloat = 1.0
        var bestAtMaxDownscale: ImageCompressionResult?

        for _ in 0..<Self.maxDownscalePasses {
            let image = scale < 1.0 ? Self.scaled(originalImage, by: scale) : originalImage

            if let hit = try searchQuality(for: image, targetBytes: targetBytes, scale: scale) {
                return hit
            }

            // Even the lowest quality at this scale didn't fit; remember the
            // smallest result so far in case every pass fails, then shrink
            // further and try again.
            let smallest = try encode(image, quality: Self.minQuality)
            bestAtMaxDownscale = ImageCompressionResult(
                data: smallest, quality: Self.minQuality, scale: scale, metTarget: false
            )
            scale *= Self.downscaleFactor
        }

        guard let fallback = bestAtMaxDownscale else {
            throw ImageCompressionError.cannotFinalize
        }
        return fallback
    }

    /// Binary search over JPEG quality at a fixed scale, looking for the
    /// highest quality whose encoded size is still `<= targetBytes`.
    private func searchQuality(
        for image: CGImage, targetBytes: Int, scale: CGFloat
    ) throws -> ImageCompressionResult? {
        var low = Self.minQuality
        var high: CGFloat = 1.0
        var best: ImageCompressionResult?

        for _ in 0..<Self.qualitySearchIterations {
            let mid = (low + high) / 2
            let data = try encode(image, quality: mid)

            if data.count <= targetBytes {
                best = ImageCompressionResult(data: data, quality: mid, scale: scale, metTarget: true)
                low = mid
            } else {
                high = mid
            }
        }
        return best
    }

    private func encode(_ image: CGImage, quality: CGFloat) throws -> Data {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            data, UTType.jpeg.identifier as CFString, 1, nil
        ) else {
            throw ImageCompressionError.cannotCreateDestination
        }
        let options: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: quality]
        CGImageDestinationAddImage(destination, image, options as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            throw ImageCompressionError.cannotFinalize
        }
        return data as Data
    }

    private static func scaled(_ image: CGImage, by scale: CGFloat) -> CGImage {
        let width = max(1, Int(CGFloat(image.width) * scale))
        let height = max(1, Int(CGFloat(image.height) * scale))
        let colorSpace = image.colorSpace ?? CGColorSpaceCreateDeviceRGB()

        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return image
        }

        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage() ?? image
    }
}
