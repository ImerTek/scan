//
//  CropView.swift
//  Scan
//

import ScanCore
import SwiftUI

/// A manual rectangle crop. VisionKit hands back the page already cropped and
/// straightened, so this only trims what it left on.
///
/// The page is shown whole and turned the way the user sees it, with the crop
/// drawn over it. Rectangles are normalized and measured from the top-left,
/// as SwiftUI lays them out; `PageEdits` converts to and from the stored crop.
struct CropView: View {

    @Environment(\.dismiss) private var dismiss

    let image: UIImage
    let title: String
    /// Called with the rectangle to keep when the user taps Done.
    let onCrop: (NormalizedBox) -> Void

    @State private var rect: NormalizedBox
    /// The rectangle when the current drag began.
    @State private var dragStart: NormalizedBox?

    private let handleSize: CGFloat = 24
    private let hitSize: CGFloat = 44

    init(image: UIImage, title: String, initial: NormalizedBox, onCrop: @escaping (NormalizedBox) -> Void) {
        self.image = image
        self.title = title
        self.onCrop = onCrop
        _rect = State(initialValue: initial)
    }

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                let page = fittedFrame(in: proxy.size)
                let crop = frame(of: rect, in: page)

                ZStack(alignment: .topLeading) {
                    Image(uiImage: image)
                        .resizable()
                        .frame(width: page.width, height: page.height)
                        .offset(x: page.minX, y: page.minY)
                        .accessibilityLabel(title)

                    // Dims what will be cut away.
                    Path { path in
                        path.addRect(page)
                        path.addRect(crop)
                    }
                    .fill(.black.opacity(0.55), style: FillStyle(eoFill: true))
                    .allowsHitTesting(false)

                    Rectangle()
                        .strokeBorder(.white, lineWidth: 2)
                        .contentShape(.rect)
                        .frame(width: crop.width, height: crop.height)
                        .offset(x: crop.minX, y: crop.minY)
                        .gesture(dragGesture(in: page) { start, dx, dy in
                            PageEdits.move(start, dx: dx, dy: dy)
                        })
                        .accessibilityHidden(true)

                    ForEach(PageEdits.Corner.allCases, id: \.self) { corner in
                        handle(corner, in: page, crop: crop)
                    }
                }
            }
            .padding(28)
            .background(.black)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.visible, for: .navigationBar, .bottomBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        onCrop(rect)
                        dismiss()
                    }
                }
                ToolbarItem(placement: .bottomBar) {
                    Button("Reset", systemImage: "arrow.counterclockwise") {
                        withAnimation(.snappy) { rect = .whole }
                    }
                    .labelStyle(.titleAndIcon)
                    .disabled(rect == .whole)
                }
            }
        }
    }

    private func handle(_ corner: PageEdits.Corner, in page: CGRect, crop: CGRect) -> some View {
        let point = switch corner {
        case .topLeft: CGPoint(x: crop.minX, y: crop.minY)
        case .topRight: CGPoint(x: crop.maxX, y: crop.minY)
        case .bottomLeft: CGPoint(x: crop.minX, y: crop.maxY)
        case .bottomRight: CGPoint(x: crop.maxX, y: crop.maxY)
        }
        return Circle()
            .fill(.white)
            .shadow(radius: 2)
            .frame(width: handleSize, height: handleSize)
            .frame(width: hitSize, height: hitSize)
            .contentShape(.rect)
            .offset(x: point.x - hitSize / 2, y: point.y - hitSize / 2)
            .gesture(dragGesture(in: page) { start, dx, dy in
                PageEdits.drag(corner, of: start, dx: dx, dy: dy)
            })
            .accessibilityHidden(true)
    }

    /// A drag that reshapes the rectangle from where it was when the drag began.
    private func dragGesture(
        in page: CGRect,
        reshape: @escaping (NormalizedBox, Double, Double) -> NormalizedBox
    ) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let start = dragStart ?? rect
                dragStart = start
                rect = reshape(
                    start,
                    Double(value.translation.width / page.width),
                    Double(value.translation.height / page.height)
                )
            }
            .onEnded { _ in dragStart = nil }
    }

    /// Where the page sits: as large as fits, centred.
    private func fittedFrame(in space: CGSize) -> CGRect {
        guard image.size.width > 0, image.size.height > 0 else { return .zero }
        let scale = min(space.width / image.size.width, space.height / image.size.height)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        return CGRect(
            origin: CGPoint(x: (space.width - size.width) / 2, y: (space.height - size.height) / 2),
            size: size
        )
    }

    private func frame(of rect: NormalizedBox, in page: CGRect) -> CGRect {
        CGRect(
            x: page.minX + rect.x * page.width,
            y: page.minY + rect.y * page.height,
            width: rect.width * page.width,
            height: rect.height * page.height
        )
    }
}
