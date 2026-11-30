import Foundation

/// Names for scans and the files shared from them.
public enum ScanNaming {

    /// The title a new scan gets before the user renames it, e.g. "Scan 2026-11-29 14.05".
    ///
    /// The time uses a full stop, not a colon, because the title becomes a file name and
    /// Files on macOS shows a colon as a slash.
    public static func defaultTitle(for date: Date, timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        return String(
            format: "Scan %04d-%02d-%02d %02d.%02d",
            c.year ?? 0, c.month ?? 0, c.day ?? 0, c.hour ?? 0, c.minute ?? 0
        )
    }

    /// A title the user typed, tidied for keeping: whitespace and line breaks collapse to
    /// single spaces and the ends are trimmed. Returns nil when nothing is left, so a rename
    /// to a blank title can be refused and the old title kept.
    public static func cleanedTitle(_ input: String) -> String? {
        let cleaned = input.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        return cleaned.isEmpty ? nil : cleaned
    }

    /// A safe file name for a scan's PDF: characters the file system or other apps object
    /// to are replaced, whitespace is collapsed, and the length is capped.
    public static func pdfFileName(for title: String, maxLength: Int = 80) -> String {
        let forbidden = CharacterSet(charactersIn: "/\\:*?\"<>|").union(.controlCharacters)
        // Collapse whitespace first, so a line break becomes a space rather than a "-".
        let collapsed = title
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
        var base = collapsed.unicodeScalars
            .map { forbidden.contains($0) ? "-" : String($0) }
            .joined()
            .trimmingCharacters(in: CharacterSet(charactersIn: ". -"))
        if base.count > maxLength {
            base = String(base.prefix(maxLength)).trimmingCharacters(in: .whitespaces)
        }
        return (base.isEmpty ? "Scan" : base) + ".pdf"
    }
}
