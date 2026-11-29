//
//  OCRService.swift
//  Scan
//
//  Created by Claude Code on 2025-12-27.
//  Carried over from GFPriceChecker (MIT): extractText(from:) only, now
//  recognizeLines. It runs off the main actor, honours the image's
//  orientation, and returns ScanCore lines. RecognizeDocumentsRequest is new.
//

import ImageIO
import ScanCore
import UIKit
import Vision

/// Recognises the text on a scanned page with Vision.
nonisolated enum OCRService {

    /// The two ways Vision can read a page.
    ///
    /// `.lines` is the proven `VNRecognizeTextRequest` carried over from
    /// GFPriceChecker. `.documents` is iOS 26's `RecognizeDocumentsRequest`,
    /// which understands paragraphs, lists and tables and may give a better
    /// text layer. Phase 1 offers both, in Debug builds, to compare on real
    /// scans; the one that loses is then removed.
    enum Engine: String, CaseIterable, Identifiable {
        case lines
        case documents

        var id: Self { self }

        var title: String {
            switch self {
            case .lines: "Text Lines"
            case .documents: "Documents"
            }
        }
    }

    /// Extracts every line of text from an image.
    ///
    /// Runs on a background thread: recognition at `.accurate` takes around a
    /// second a page, which would otherwise freeze the screen.
    ///
    /// The image's orientation is passed to Vision, so the boxes come back
    /// relative to the image as it is drawn. A photo from the library is often
    /// stored sideways with an orientation flag, and without this its text layer
    /// would be laid across the page at right angles to the print.
    ///
    /// - Parameters:
    ///   - image: The page to read
    ///   - engine: Which Vision request reads it
    /// - Returns: Each recognised line with its box, in Vision's reading order
    /// - Throws: OCRError if recognition fails
    @concurrent
    static func extractText(from image: UIImage, using engine: Engine = .lines) async throws -> [RecognizedLine] {
        guard let cgImage = image.cgImage else {
            throw OCRError.invalidImage
        }
        let orientation = CGImagePropertyOrientation(image.imageOrientation)

        switch engine {
        case .lines:
            return try recognizeLines(in: cgImage, orientation: orientation)
        case .documents:
            return try await recognizeDocument(in: cgImage, orientation: orientation)
        }
    }

    private static func recognizeLines(
        in cgImage: CGImage,
        orientation: CGImagePropertyOrientation
    ) throws -> [RecognizedLine] {
        let request = VNRecognizeTextRequest()

        // Configure for accurate recognition
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["en-US"]
        request.usesLanguageCorrection = true

        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation, options: [:])

        do {
            try handler.perform([request])
        } catch {
            throw OCRError.recognitionFailed(error)
        }

        return (request.results ?? []).compactMap { observation in
            guard let text = observation.topCandidates(1).first?.string else { return nil }
            let box = observation.boundingBox
            return RecognizedLine(
                text: text,
                box: NormalizedBox(x: box.minX, y: box.minY, width: box.width, height: box.height)
            )
        }
    }

    private static func recognizeDocument(
        in cgImage: CGImage,
        orientation: CGImagePropertyOrientation
    ) async throws -> [RecognizedLine] {
        var request = RecognizeDocumentsRequest()
        request.textRecognitionOptions.recognitionLanguages = [Locale.Language(identifier: "en-US")]
        request.textRecognitionOptions.useLanguageCorrection = true

        let observations: [DocumentObservation]
        do {
            observations = try await request.perform(on: cgImage, orientation: orientation)
        } catch {
            throw OCRError.recognitionFailed(error)
        }

        return observations.flatMap(\.document.text.lines).compactMap { line in
            guard let text = line.topCandidates(1).first?.string else { return nil }
            let box = line.boundingBox
            return RecognizedLine(
                text: text,
                box: NormalizedBox(x: box.origin.x, y: box.origin.y, width: box.width, height: box.height)
            )
        }
    }
}

// MARK: - Error Types

enum OCRError: LocalizedError {
    case invalidImage
    case recognitionFailed(Error)

    var errorDescription: String? {
        switch self {
        case .invalidImage:
            return "The page image is invalid or cannot be processed"
        case .recognitionFailed(let error):
            return "Text recognition failed: \(error.localizedDescription)"
        }
    }
}

// MARK: - Orientation

private extension CGImagePropertyOrientation {
    /// The ImageIO orientation that matches a UIKit one. The two enums name the
    /// same eight orientations with different raw values.
    nonisolated init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .down: self = .down
        case .left: self = .left
        case .right: self = .right
        case .upMirrored: self = .upMirrored
        case .downMirrored: self = .downMirrored
        case .leftMirrored: self = .leftMirrored
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}
