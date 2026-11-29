//
//  ImageStorageServiceTests.swift
//  ScanTests
//

import Foundation
import Testing
import UIKit
@testable import Scan

/// Saves the drawn samples into a temporary folder and reads them back.
@MainActor
@Suite("Image storage")
struct ImageStorageServiceTests {

    private let store = ImageStorageService(
        directory: FileManager.default.temporaryDirectory
            .appending(path: "ImageStorageTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    )

    @Test("A saved page comes back full size, with a small thumbnail")
    func savesAndRetrieves() async throws {
        defer { try? FileManager.default.removeItem(at: store.directory) }
        let page = SampleScanImages.letterPage(SampleScanImages.libraryLetter, page: 0)

        let uuid = try await store.saveImage(page)

        let full = try #require(await store.retrieveImage(uuid: uuid), "no image saved")
        #expect(full.size.width * full.scale == page.size.width * page.scale)
        #expect(full.size.height * full.scale == page.size.height * page.scale)

        let thumbnail = try #require(await store.retrieveThumbnail(uuid: uuid), "no thumbnail saved")
        let longest = max(thumbnail.size.width, thumbnail.size.height) * thumbnail.scale
        #expect(longest <= 600 && longest > 300, "thumbnail is \(thumbnail.size) at \(thumbnail.scale)x")
    }

    @Test("A page's orientation flag survives the save")
    func keepsOrientation() async throws {
        defer { try? FileManager.default.removeItem(at: store.directory) }
        let upright = SampleScanImages.letterPage(SampleScanImages.libraryLetter, page: 0)
        let flipped = UIImage(cgImage: try #require(upright.cgImage), scale: 1, orientation: .down)

        let uuid = try await store.saveImage(flipped)

        let read = try #require(await store.retrieveImage(uuid: uuid))
        #expect(read.imageOrientation == .down)
    }

    @Test("Deleting a page removes its image and thumbnail")
    func deletesBothFiles() async throws {
        defer { try? FileManager.default.removeItem(at: store.directory) }
        let uuid = try await store.saveImage(SampleScanImages.receipt(SampleScanImages.cornerPantryReceipt))

        #expect(store.deleteImage(uuid: uuid))

        #expect(await store.retrieveImage(uuid: uuid) == nil)
        #expect(await store.retrieveThumbnail(uuid: uuid) == nil)
        let left = try FileManager.default.contentsOfDirectory(atPath: store.directory.path)
        #expect(left.isEmpty, "files left behind: \(left)")
    }
}
