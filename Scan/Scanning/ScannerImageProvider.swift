//
//  ScannerImageProvider.swift
//  Scan
//
//  Created by Claude Code on 2026-09-13.
//  Carried over from GFPriceChecker (MIT), changed to queue whole scans.
//

#if DEBUG
import UIKit

/// The programmatic half of the no-camera seam: scans handed to the next
/// scanner presentation instead of a tap.
///
/// `SubstituteScannerView` normally asks the developer to pick pages. When
/// this queue holds anything, it takes the head of the queue and returns it
/// without drawing UI at all, which is what lets the scan flow be driven
/// end to end with no human in it.
///
/// DEBUG only, and `@MainActor` because the scanner drains it during a view
/// update.
@MainActor
enum ScannerImageProvider {

    private static var pending: [[UIImage]] = []

    /// Whether the next scanner presentation will supply a scan on its own.
    static var hasPendingScans: Bool { !pending.isEmpty }

    /// Queues one scan of `pages`, to be returned by a later scanner presentation.
    /// Scans come back in the order they were queued.
    static func enqueue(_ pages: UIImage...) {
        pending.append(pages)
    }

    /// Takes the next queued scan, if any.
    static func takeNext() -> [UIImage]? {
        pending.isEmpty ? nil : pending.removeFirst()
    }

    /// Drops anything still queued. Call between tests — the queue is process-wide.
    static func reset() {
        pending.removeAll()
    }
}
#endif
