//
//  PageThumbnail.swift
//  Scan
//

import ScanCore
import SwiftUI

extension EnvironmentValues {
    /// Where page images are kept. The app's own store unless the app was
    /// launched for UI tests, which use a temporary one.
    @Entry var imageStore: ImageStorageService = .shared
}

/// A stored page's thumbnail as the PDF will show it: cropped, turned and
/// coloured. Drawn off the main actor, with a blank sheet of paper while it
/// loads or if it's missing.
struct PageThumbnail: View {

    @Environment(\.imageStore) private var imageStore

    let page: ScanPage?
    let color: PageColor

    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
            } else {
                Rectangle()
                    .fill(.background.secondary)
                    .aspectRatio(8.5 / 11, contentMode: .fit)
            }
        }
        .clipShape(.rect(cornerRadius: 6))
        .task(id: Key(page: page, color: color)) {
            // The stored thumbnail is the whole page, so a crop is cut from it
            // like any other edit.
            guard let page, let stored = await imageStore.retrieveThumbnail(uuid: page.imageID) else { return }
            image = await PageRenderer.preview(stored, crop: page.crop, turn: page.turn, color: color)
        }
    }

    /// Redraws when the page is edited or the scan's colour changes.
    private struct Key: Hashable {
        let page: ScanPage?
        let color: PageColor
    }
}
