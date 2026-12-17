//
//  SampleLibrary.swift
//  Scan
//

#if DEBUG
import Foundation
import UIKit

/// A library of invented documents for the App Store screenshots.
///
/// The pages are drawn by `SampleScanImages` and read by the app's own text
/// recognition, so the search results and selections in a screenshot are real.
@MainActor
enum SampleLibrary {

    /// Fills `library`, oldest scan first.
    static func fill(_ library: ScanLibrary) async {
        let session = ScanSession()
        for document in documents {
            guard let date = try? Date(document.date, strategy: .iso8601),
                  let scan = await session.process(document.pages(), into: library, scannedAt: date) else { continue }
            do {
                try library.rename(scan, to: document.title)
            } catch {
                ErrorHandler.shared.log(error, context: "Naming a sample scan")
            }
        }
    }

    private struct Document {
        let title: String
        let date: String
        let pages: @MainActor () -> [UIImage]
    }

    private static let documents = [
        Document(title: "Furnace Service Report", date: "2026-10-06T15:20:00Z") {
            SampleScanImages.letterPages(furnaceReport)
        },
        Document(title: "Hardware Store Receipt", date: "2026-10-24T18:05:00Z") {
            [SampleScanImages.receipt(hardwareReceipt)]
        },
        Document(title: "Boat Slip Agreement", date: "2026-11-02T14:10:00Z") {
            SampleScanImages.letterPages(slipAgreement)
        },
        Document(title: "Grocery Receipt", date: "2026-11-14T19:40:00Z") {
            [SampleScanImages.receipt(SampleScanImages.cornerPantryReceipt)]
        },
        Document(title: "Letter from the Library", date: "2026-11-23T16:30:00Z") {
            SampleScanImages.letterPages(SampleScanImages.libraryLetter)
        },
        Document(title: "Fish Chowder Recipe", date: "2026-12-05T22:15:00Z") {
            SampleScanImages.letterPages(chowderRecipe)
        },
    ]

    private static let furnaceReport = SampleScanImages.Letter(
        sender: "Fernhollow Heating",
        senderAddress: "9 Mill Street, Fernhollow ON  K0L 2H0",
        date: "October 6, 2026",
        salutation: "Annual service report",
        pages: [[
            "The furnace was cleaned and inspected today. The burner, the fan and the safety switch are all working as they should.",
            "The air filter was replaced. Please change it again in three months, or sooner if the house has been dusty.",
            "The next service is due in October 2027.",
        ]],
        closing: "Thank you,\nFernhollow Heating"
    )

    private static let hardwareReceipt = SampleScanImages.Receipt(
        store: "MILL ST HARDWARE",
        address: "21 MILL STREET",
        city: "FERNHOLLOW ON  K0L 2H0",
        date: "2026-10-24",
        time: "14:02",
        lines: [
            .init(name: "FURNACE FILTER", amount: "18.99"),
            .init(name: "ROPE 15 M", amount: "12.49"),
            .init(name: "LAMP OIL 1 L", amount: "9.79"),
        ],
        subtotal: "$41.27",
        tax: "$5.37",
        total: "$46.64"
    )

    private static let slipAgreement = SampleScanImages.Letter(
        sender: "Fernhollow Harbour",
        senderAddress: "1 Wharf Road, Fernhollow ON  K0L 2H0",
        date: "November 2, 2026",
        salutation: "Boat slip agreement, 2027 season",
        pages: [
            [
                "This agreement reserves slip 14 at Fernhollow Harbour from May 1 to October 15, 2027.",
                "The season fee covers the slip, fresh water and the use of the boat ramp. Half is due on signing, and the rest by April 1.",
                "The boat must be tied with two lines at the bow and two at the stern.",
            ],
            [
                "The harbour office is open from eight until four, every day of the season.",
                "Either side may end this agreement with thirty days of notice in writing.",
            ],
        ],
        closing: "Signed,\nThomas Arden\nHarbour Master"
    )

    private static let chowderRecipe = SampleScanImages.Letter(
        sender: "Fish Chowder",
        senderAddress: "Serves six. Ready in one hour.",
        date: "From the kitchen at Wharf Road",
        salutation: "You will need two pounds of haddock, four potatoes, two onions, butter, milk and a bay leaf.",
        pages: [[
            "Melt the butter in a heavy pot and cook the onions slowly until they are soft. Add the potatoes and the bay leaf, cover with water, and simmer for fifteen minutes.",
            "Lay the haddock on top of the potatoes. Cover the pot and cook gently for ten minutes, until the fish flakes.",
            "Pour in the milk and warm it through, but do not let it boil. Season with salt and plenty of pepper.",
        ]],
        closing: "Better the next day."
    )
}
#endif
