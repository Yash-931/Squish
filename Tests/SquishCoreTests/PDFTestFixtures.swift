import CoreGraphics
import Foundation

/// Creates a temporary PDF file whose pages have the given sizes, so tests
/// can verify page order/count by checking page dimensions rather than
/// needing to render or parse text content.
func makeTestPDF(pageSizes: [CGSize]) -> URL {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString)
        .appendingPathExtension("pdf")

    var mediaBox = CGRect(origin: .zero, size: pageSizes.first ?? CGSize(width: 200, height: 200))
    guard let context = CGContext(url as CFURL, mediaBox: &mediaBox, nil) else {
        fatalError("could not create test PDF context")
    }

    for size in pageSizes {
        var box = CGRect(origin: .zero, size: size)
        // kCGPDFContextMediaBox needs the CGRect wrapped as CFData — handing
        // over the CGRect value directly is silently ignored, leaving every
        // page at the context's original (first page's) media box size.
        let boxData = Data(bytes: &box, count: MemoryLayout<CGRect>.size)
        context.beginPDFPage([kCGPDFContextMediaBox as String: boxData] as CFDictionary)
        context.setFillColor(CGColor(gray: 0.5, alpha: 1))
        context.fill(box)
        context.endPDFPage()
    }
    context.closePDF()

    return url
}
