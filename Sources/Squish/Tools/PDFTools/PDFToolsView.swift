import SwiftUI

struct PDFToolsView: View {
    private enum Mode: String, CaseIterable, Identifiable {
        case merge = "Merge"
        case split = "Split"
        var id: String { rawValue }
    }

    @State private var mode: Mode = .merge

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("PDF Merge & Split")
                .font(.title2.bold())

            Picker("Mode", selection: $mode) {
                ForEach(Mode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 200)
            .labelsHidden()

            switch mode {
            case .merge:
                PDFMergeView()
            case .split:
                PDFSplitView()
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
