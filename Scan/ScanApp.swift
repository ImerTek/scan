//
//  ScanApp.swift
//  Scan
//
//  Created by Curtis Williams on 2026-11-29.
//

import SwiftData
import SwiftUI

@main
struct ScanApp: App {

    private let container: ModelContainer
    private let imageStore: ImageStorageService

    init() {
        ScanPDF.removeLeftoverExports()

        #if DEBUG
        // UI tests start from an empty library each run and leave nothing behind.
        if ProcessInfo.processInfo.arguments.contains(Self.temporaryLibraryArgument) {
            let folder = FileManager.default.temporaryDirectory
                .appending(path: "UITestPages-\(UUID().uuidString)", directoryHint: .isDirectory)
            imageStore = ImageStorageService(directory: folder)
            container = Self.makeContainer(inMemory: true)
            return
        }
        #endif

        imageStore = .shared
        container = Self.makeContainer(inMemory: false)
    }

    var body: some Scene {
        WindowGroup {
            LibraryView()
        }
        .modelContainer(container)
        .environment(\.imageStore, imageStore)
    }

    #if DEBUG
    /// The launch argument that gives the app an empty, temporary library.
    static let temporaryLibraryArgument = "-temporaryLibrary"
    #endif

    private static func makeContainer(inMemory: Bool) -> ModelContainer {
        do {
            let configuration = ModelConfiguration(isStoredInMemoryOnly: inMemory)
            return try ModelContainer(for: Scan.self, configurations: configuration)
        } catch {
            // Without its store the app has nothing to show; this is a bug to fix, not a state to handle.
            fatalError("Could not open the scan library: \(error)")
        }
    }
}
