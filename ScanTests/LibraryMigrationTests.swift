//
//  LibraryMigrationTests.swift
//  ScanTests
//

import Foundation
import ScanCore
import SwiftData
import Testing
@testable import Scan

/// Phase 2 as it shipped: a scan with no output settings, and pages with no
/// turn or crop. SwiftData names the entity after the class, so this writes a
/// store the app's own `Scan` then has to open.
enum Phase2 {
    @Model
    final class Scan {
        var title: String
        var createdAt: Date
        var pages: [ScanPage]
        var recognizedText: String

        init(title: String, createdAt: Date, pages: [ScanPage], recognizedText: String) {
            self.title = title
            self.createdAt = createdAt
            self.pages = pages
            self.recognizedText = recognizedText
        }
    }

    struct ScanPage: Codable, Hashable {
        var imageID: String
        var lines: [RecognizedLine]
    }
}

@MainActor
@Suite("Library migration", .serialized)
struct LibraryMigrationTests {

    @Test("A library saved before editing existed opens with its pages unedited")
    func phase2LibraryOpens() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "Migration-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let storeURL = folder.appending(path: "Scans.store")
        let line = RecognizedLine(text: "renewal", box: NormalizedBox(x: 0.1, y: 0.2, width: 0.3, height: 0.04))

        do {
            let old = try ModelContainer(for: Phase2.Scan.self, configurations: ModelConfiguration(url: storeURL))
            old.mainContext.insert(Phase2.Scan(
                title: "Old scan",
                createdAt: Date(timeIntervalSince1970: 1_795_000_000),
                pages: [Phase2.ScanPage(imageID: "A", lines: [line]), Phase2.ScanPage(imageID: "B", lines: [])],
                recognizedText: "renewal"
            ))
            try old.mainContext.save()
        }

        let reopened = try ModelContainer(for: Scan.self, configurations: ModelConfiguration(url: storeURL))
        let scan = try #require(try reopened.mainContext.fetch(FetchDescriptor<Scan>()).first)
        #expect(scan.title == "Old scan")
        #expect(scan.pages == [ScanPage(imageID: "A", lines: [line]), ScanPage(imageID: "B", lines: [])])
        #expect(scan.color == .color)
        #expect(scan.quality == .standard)

        // And it keeps an edit once it's been migrated.
        scan.pages[0].turn = .half
        scan.quality = .small
        try reopened.mainContext.save()
        let again = try ModelContainer(for: Scan.self, configurations: ModelConfiguration(url: storeURL))
        let edited = try #require(try again.mainContext.fetch(FetchDescriptor<Scan>()).first)
        #expect(edited.pages[0].turn == .half)
        #expect(edited.quality == .small)
    }
}
