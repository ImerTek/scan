//
//  ImageStorageService.swift
//  Scan
//
//  Created by Claude Code on 2025-12-27.
//  Carried over from GFPriceChecker (MIT), commit 502ee12. Scan keeps one
//  kind of image, the scanned page, so the product and receipt folders are
//  gone; the folder lives in Application Support rather than Documents and
//  can be swapped for a temporary one in tests. It now runs off the main
//  actor, throws instead of returning nil, saves at a higher JPEG quality
//  (the stored page is the original every PDF is made from), and sizes the
//  thumbnail in pixels at 1×. The storage-size and clear-all helpers were
//  left behind, unused.
//

import Foundation
import UIKit

/// Stores scanned page images, and a thumbnail of each, under a UUID.
///
/// Each page is saved as `<uuid>.jpg` with `<uuid>_thumb.jpg` beside it, in a
/// single folder. The library keeps the UUIDs; deleting a scan deletes its
/// pages' files.
nonisolated struct ImageStorageService: Sendable {

    // MARK: - Types

    /// Errors that can occur during image operations
    enum ImageStorageError: LocalizedError {
        case invalidImageData

        var errorDescription: String? {
            switch self {
            case .invalidImageData:
                return "The page image could not be saved"
            }
        }
    }

    // MARK: - Properties

    /// The app's page store, in Application Support, where Files can't see it
    /// and the system backs it up with the rest of the app's data.
    static let shared = ImageStorageService(
        directory: URL.applicationSupportDirectory.appending(path: "Pages", directoryHint: .isDirectory)
    )

    /// The folder holding the page images and thumbnails.
    let directory: URL

    /// JPEG compression quality (0.0 to 1.0). High, because every PDF is drawn
    /// from the stored page.
    private let compressionQuality: CGFloat = 0.9

    /// The thumbnail's longer side, in pixels: sharp in a grid tile on a 3× screen.
    private let thumbnailMaxPixels: CGFloat = 600

    // MARK: - Initialization

    init(directory: URL) {
        self.directory = directory
    }

    // MARK: - Save Image

    /// Saves an image and creates a thumbnail
    ///
    /// The JPEG keeps the image's orientation flag, so the page reads back the
    /// way it was scanned and its recognised text still lines up with it.
    ///
    /// - Parameter image: The page to save
    /// - Returns: UUID string for the saved image
    /// - Throws: `ImageStorageError` or a file system error if the save failed
    @concurrent
    func saveImage(_ image: UIImage) async throws -> String {
        let uuid = UUID().uuidString
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        guard let fullImageData = image.jpegData(compressionQuality: compressionQuality) else {
            throw ImageStorageError.invalidImageData
        }
        try fullImageData.write(to: imageURL(uuid: uuid), options: .atomic)

        // A missing thumbnail only costs a blank tile, so it doesn't fail the save.
        if let thumbnailData = createThumbnail(from: image).jpegData(compressionQuality: compressionQuality) {
            try? thumbnailData.write(to: thumbnailURL(uuid: uuid), options: .atomic)
        }

        return uuid
    }

    // MARK: - Retrieve Image

    /// Where the full-size image for `uuid` is stored.
    func imageURL(uuid: String) -> URL {
        directory.appending(path: "\(uuid).jpg")
    }

    /// Retrieves the full-size image by UUID
    ///
    /// - Parameter uuid: The UUID string of the image
    /// - Returns: UIImage if found, nil otherwise
    @concurrent
    func retrieveImage(uuid: String) async -> UIImage? {
        UIImage(contentsOfFile: imageURL(uuid: uuid).path)
    }

    /// Retrieves the thumbnail image by UUID
    ///
    /// - Parameter uuid: The UUID string of the image
    /// - Returns: UIImage thumbnail if found, nil otherwise
    @concurrent
    func retrieveThumbnail(uuid: String) async -> UIImage? {
        UIImage(contentsOfFile: thumbnailURL(uuid: uuid).path)
    }

    // MARK: - Delete Image

    /// Deletes both the full image and thumbnail
    ///
    /// - Parameter uuid: The UUID string of the image to delete
    /// - Returns: True if deletion was successful, false otherwise
    @discardableResult
    func deleteImage(uuid: String) -> Bool {
        var success = true
        for url in [imageURL(uuid: uuid), thumbnailURL(uuid: uuid)]
        where FileManager.default.fileExists(atPath: url.path) {
            do {
                try FileManager.default.removeItem(at: url)
            } catch {
                success = false
            }
        }
        return success
    }

    // MARK: - Helper Methods

    private func thumbnailURL(uuid: String) -> URL {
        directory.appending(path: "\(uuid)_thumb.jpg")
    }

    /// Creates a thumbnail from an image
    ///
    /// Drawn at 1×, so its size is in pixels whatever the source's scale, and
    /// upright, since drawing applies the source's orientation.
    ///
    /// - Parameter image: The source image
    /// - Returns: Thumbnail whose longer side is at most `thumbnailMaxPixels`
    private func createThumbnail(from image: UIImage) -> UIImage {
        let pixels = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        let factor = min(1, thumbnailMaxPixels / max(pixels.width, pixels.height, 1))
        let thumbnailSize = CGSize(width: (pixels.width * factor).rounded(), height: (pixels.height * factor).rounded())

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: thumbnailSize, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: thumbnailSize))
        }
    }
}
