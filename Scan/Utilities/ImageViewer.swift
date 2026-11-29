//
//  ImageViewer.swift
//  Scan
//
//  Created by Claude Code on 2025-12-31.
//  Carried over from GFPriceChecker (MIT), moved to MagnifyGesture.
//

import SwiftUI

/// Full-screen zoomable image viewer
///
/// Provides professional image viewing experience with:
/// - Pinch-to-zoom gesture (1.0x to 4.0x)
/// - Pan/drag gesture for navigation
/// - Double-tap to reset zoom
/// - Reset button in toolbar
/// - Black background for focus
struct ImageViewer: View {

    // MARK: - Environment

    @Environment(\.dismiss) private var dismiss

    // MARK: - Properties

    /// The image to display
    let image: UIImage

    /// Title for the navigation bar
    let title: String

    // MARK: - State

    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    // MARK: - Initializer

    /// Creates a new image viewer
    /// - Parameters:
    ///   - image: The image to display
    ///   - title: Navigation bar title (default: "Image")
    init(image: UIImage, title: String = "Image") {
        self.image = image
        self.title = title
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(scale)
                    .offset(offset)
                    .gesture(
                        MagnifyGesture()
                            .onChanged { value in
                                let delta = value.magnification / lastScale
                                lastScale = value.magnification
                                scale *= delta
                            }
                            .onEnded { _ in
                                lastScale = 1.0
                                // Constrain scale
                                if scale < 1.0 {
                                    withAnimation {
                                        scale = 1.0
                                    }
                                } else if scale > 4.0 {
                                    withAnimation {
                                        scale = 4.0
                                    }
                                }
                            }
                    )
                    .gesture(
                        DragGesture()
                            .onChanged { value in
                                offset = CGSize(
                                    width: lastOffset.width + value.translation.width,
                                    height: lastOffset.height + value.translation.height
                                )
                            }
                            .onEnded { _ in
                                lastOffset = offset
                            }
                    )
                    .onTapGesture(count: 2) {
                        // Double-tap to reset zoom
                        resetZoom()
                    }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .primaryAction) {
                    Button {
                        resetZoom()
                    } label: {
                        Label("Reset Zoom", systemImage: "arrow.counterclockwise")
                    }
                }
            }
        }
    }

    private func resetZoom() {
        withAnimation {
            scale = 1.0
            offset = .zero
            lastOffset = .zero
        }
    }
}

#if DEBUG
// MARK: - Preview

#Preview {
    ImageViewer(image: SampleScanImages.letterPage(SampleScanImages.libraryLetter, page: 0),
                title: "Page 1")
}
#endif
