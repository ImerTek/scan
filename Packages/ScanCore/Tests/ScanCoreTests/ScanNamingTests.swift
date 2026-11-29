import Foundation
import Testing
@testable import ScanCore

@Suite struct ScanNamingTests {

    @Test func defaultTitleUsesDateAndTimeWithoutColons() throws {
        let tz = try #require(TimeZone(identifier: "America/St_Johns"))
        var c = DateComponents()
        c.year = 2026; c.month = 11; c.day = 29; c.hour = 14; c.minute = 5
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        let date = try #require(cal.date(from: c))
        #expect(ScanNaming.defaultTitle(for: date, timeZone: tz) == "Scan 2026-11-29 14.05")
    }

    @Test func fileNameReplacesForbiddenCharacters() {
        #expect(ScanNaming.pdfFileName(for: "Hydro bill: Nov/Dec") == "Hydro bill- Nov-Dec.pdf")
    }

    @Test func fileNameCollapsesWhitespaceAndTrimsDots() {
        #expect(ScanNaming.pdfFileName(for: "  ..Tax   letter\n2026.  ") == "Tax letter 2026.pdf")
    }

    @Test func blankTitleStillGetsAName() {
        #expect(ScanNaming.pdfFileName(for: "   ") == "Scan.pdf")
        #expect(ScanNaming.pdfFileName(for: "///") == "Scan.pdf")
    }

    @Test func longTitlesAreCapped() {
        let name = ScanNaming.pdfFileName(for: String(repeating: "a", count: 200))
        #expect(name.count == 80 + ".pdf".count)
    }
}
