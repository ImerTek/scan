//
//  PDFPageViewer.swift
//  Scan
//

import PDFKit
import SwiftUI

/// A page full screen, shown as the PDF a reader will get.
///
/// It's the shared PDF's own page, so its text can be searched, selected and
/// copied here as in Files or Preview, and what works here works there.
/// Pinch to zoom; Fit Page appears once the page no longer fits the screen.
struct PDFPageViewer: View {

    @Environment(\.dismiss) private var dismiss

    let document: PDFDocument
    let title: String

    @State private var isZoomed = false
    /// Bumped to ask the page to fit the screen again.
    @State private var fitRequests = 0

    var body: some View {
        NavigationStack {
            PDFPageView(document: document, isZoomed: $isZoomed, fitRequests: fitRequests)
                .ignoresSafeArea(edges: .bottom)
                .background(.black)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                // The page sits on black, so the title and buttons need to be light.
                .toolbarColorScheme(.dark, for: .navigationBar)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Done") { dismiss() }
                    }
                    if isZoomed {
                        ToolbarItem(placement: .primaryAction) {
                            Button("Fit Page", systemImage: "arrow.down.right.and.arrow.up.left") {
                                fitRequests += 1
                            }
                        }
                    }
                }
        }
    }
}

/// PDFKit's view of one document, reporting whether it's zoomed.
private struct PDFPageView: UIViewRepresentable {

    let document: PDFDocument
    @Binding var isZoomed: Bool
    let fitRequests: Int

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.displayMode = .singlePage
        view.autoScales = true
        view.backgroundColor = .black
        view.document = document
        context.coordinator.watch(view)
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {
        let coordinator = context.coordinator
        coordinator.isZoomed = $isZoomed
        if fitRequests != coordinator.fitRequests {
            coordinator.fitRequests = fitRequests
            view.scaleFactor = view.scaleFactorForSizeToFit
        }
    }

    final class Coordinator: NSObject {
        var isZoomed: Binding<Bool>?
        var fitRequests = 0

        func watch(_ view: PDFView) {
            NotificationCenter.default.addObserver(
                self, selector: #selector(scaleChanged(_:)), name: .PDFViewScaleChanged, object: view
            )
        }

        @objc private func scaleChanged(_ notification: Notification) {
            guard let view = notification.object as? PDFView else { return }
            let fit = view.scaleFactorForSizeToFit
            // Zoomed either way: a page pinched smaller than the screen needs fitting too.
            isZoomed?.wrappedValue = fit > 0 && abs(view.scaleFactor - fit) > fit * 0.01
        }
    }
}
