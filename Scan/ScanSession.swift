//
//  ScanSession.swift
//  Scan
//

import Foundation
import Observation
import UIKit

/// A scan on its way into the library: reads the text on each page, then
/// saves the pages and their text as a new `Scan`.
@Observable
final class ScanSession {

    enum State {
        case idle
        case reading(page: Int, of: Int)
        case saving
        case failed(String)
    }

    private(set) var state: State = .idle

    var isWorking: Bool {
        switch state {
        case .reading, .saving: return true
        case .idle, .failed: return false
        }
    }

    /// The message to show when the last scan couldn't be saved.
    var failureMessage: String? {
        if case .failed(let message) = state { return message }
        return nil
    }

    /// Reads `images` and saves them to `library` as a new scan.
    ///
    /// - Returns: The new scan, or nil if it failed, in which case `state`
    ///   holds the message and nothing was saved
    @discardableResult
    func process(_ images: [UIImage], into library: ScanLibrary, scannedAt date: Date = .now) async -> Scan? {
        guard !images.isEmpty, !isWorking else { return nil }

        do {
            var pages: [ScannedPage] = []
            for (index, image) in images.enumerated() {
                state = .reading(page: index + 1, of: images.count)
                let lines = try await OCRService.extractText(from: image)
                pages.append(ScannedPage(image: image, lines: lines))
            }

            state = .saving
            let scan = try await library.add(pages, scannedAt: date)
            state = .idle
            return scan
        } catch {
            ErrorHandler.shared.log(error, context: "Saving the scan")
            state = .failed(ErrorHandler.shared.userMessage(for: error))
            return nil
        }
    }

    /// Clears a failure once its message has been seen.
    func dismissFailure() {
        if case .failed = state { state = .idle }
    }
}
