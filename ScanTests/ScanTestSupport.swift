//
//  ScanTestSupport.swift
//  ScanTests
//

import Foundation
import SwiftData
@testable import Scan

/// An empty library for one test: an in-memory store and a temporary page
/// folder. Keep it alive while the test uses its context.
@MainActor
final class TestLibrary {
    let container: ModelContainer
    let store: ImageStorageService
    let library: ScanLibrary

    init() throws {
        container = try ModelContainer(for: Scan.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        store = ImageStorageService(
            directory: FileManager.default.temporaryDirectory
                .appending(path: "ScanTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        )
        library = ScanLibrary(context: container.mainContext, store: store)
    }

    var context: ModelContext { container.mainContext }

    /// Every scan in the library, newest first.
    func scans(matching query: String = "") throws -> [Scan] {
        try context.fetch(FetchDescriptor(predicate: Scan.matching(query), sortBy: [SortDescriptor(\.createdAt, order: .reverse)]))
    }

    /// The files in the page folder.
    func storedFiles() -> [String] {
        (try? FileManager.default.contentsOfDirectory(atPath: store.directory.path)) ?? []
    }

    deinit {
        try? FileManager.default.removeItem(at: store.directory)
    }
}
