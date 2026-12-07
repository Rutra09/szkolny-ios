// szkolny-ios/Sources/SzkolnyApp/Components/QuickLookPreviewSheet.swift

import SwiftUI
#if canImport(QuickLook)
import QuickLook
#endif

public struct QuickLookPreviewSheet: View {
    @Environment(\.dismiss) private var dismiss

    public let fileURL: URL
    public let title: String

    public init(fileURL: URL, title: String? = nil) {
        self.fileURL = fileURL
        self.title = title ?? fileURL.lastPathComponent
    }

    public var body: some View {
        NavigationStack {
            Group {
                #if canImport(QuickLook) && canImport(UIKit)
                QuickLookControllerRepresentable(fileURL: fileURL)
                    .ignoresSafeArea(edges: .bottom)
                #else
                ContentUnavailableView(
                    "Podgląd niedostępny",
                    systemImage: "doc",
                    description: Text(fileURL.lastPathComponent)
                )
                #endif
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Zamknij") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: fileURL) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("Udostępnij plik")
                }
            }
        }
    }
}

#if canImport(QuickLook) && canImport(UIKit)
private struct QuickLookControllerRepresentable: UIViewControllerRepresentable {
    let fileURL: URL

    func makeCoordinator() -> Coordinator {
        Coordinator(fileURL: fileURL)
    }

    func makeUIViewController(context: Context) -> QLPreviewController {
        let controller = QLPreviewController()
        controller.dataSource = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: QLPreviewController, context: Context) {
        context.coordinator.fileURL = fileURL
        uiViewController.reloadData()
    }

    final class Coordinator: NSObject, QLPreviewControllerDataSource {
        var fileURL: URL

        init(fileURL: URL) {
            self.fileURL = fileURL
        }

        func numberOfPreviewItems(in controller: QLPreviewController) -> Int {
            1
        }

        func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> any QLPreviewItem {
            fileURL as NSURL
        }
    }
}
#endif
