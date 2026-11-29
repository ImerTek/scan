//
//  PageThumbnail.swift
//  Scan
//

import SwiftUI

extension EnvironmentValues {
    /// Where page images are kept. The app's own store unless the app was
    /// launched for UI tests, which use a temporary one.
    @Entry var imageStore: ImageStorageService = .shared
}

/// A stored page's thumbnail, loaded off the main actor, with a blank sheet
/// of paper while it loads or if it's missing.
struct PageThumbnail: View {

    @Environment(\.imageStore) private var imageStore

    let imageID: String?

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
        .task(id: imageID) {
            guard let imageID else { return }
            image = await imageStore.retrieveThumbnail(uuid: imageID)
        }
    }
}
