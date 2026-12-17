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
        // UI tests and screenshots use a library of their own and leave nothing behind.
        if Self.hasArgument(Self.temporaryLibraryArgument) || Self.hasArgument(Self.sampleLibraryArgument) {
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
                #if DEBUG
                .task {
                    if Self.hasArgument(Self.sampleLibraryArgument) {
                        await SampleLibrary.fill(ScanLibrary(context: container.mainContext, store: imageStore))
                    }
                }
                #endif
        }
        .modelContainer(container)
        .environment(\.imageStore, imageStore)
    }

    #if DEBUG
    /// The launch argument that gives the app an empty, temporary library.
    static let temporaryLibraryArgument = "-temporaryLibrary"
    /// The launch argument that gives the app a temporary library of sample
    /// scans, for the App Store screenshots.
    static let sampleLibraryArgument = "-sampleLibrary"

    private static func hasArgument(_ argument: String) -> Bool {
        ProcessInfo.processInfo.arguments.contains(argument)
    }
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
