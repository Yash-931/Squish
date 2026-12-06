import SwiftUI
import SquishCore

struct PDFToolsTool: Tool {
    let id = "pdf-tools"
    let name = "PDF Merge & Split"
    let systemImage = "doc.on.doc"

    func makeView() -> AnyView {
        AnyView(PDFToolsView())
    }
}
