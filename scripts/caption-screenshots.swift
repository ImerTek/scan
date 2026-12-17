// Puts each captured screen under its caption, at the App Store's 6.9-inch size.
// Usage: swift caption-screenshots.swift <exported attachments> <output folder>
import AppKit

struct Shot {
    let name: String
    let caption: String
    var isLead = false
}

/// In the order the App Store shows them.
let shots = [
    Shot(name: "select", caption: "Select and copy text\nfrom the page", isLead: true),
    Shot(name: "library", caption: "All your scans\nin one place"),
    Shot(name: "search", caption: "Find a scan by\nthe words in it"),
    Shot(name: "share", caption: "Pick the colour\nand size, then share"),
    Shot(name: "edit", caption: "Rotate, crop, reorder\nor add pages"),
]

struct Attachments: Decodable {
    struct File: Decodable {
        let exportedFileName: String
        let suggestedHumanReadableName: String
    }
    let attachments: [File]
}

func colour(_ hex: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 0xff) / 255, green: CGFloat(hex >> 8 & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255, alpha: 1)
}

let size = CGSize(width: 1320, height: 2868)
let paper = colour(0xf2ede3), ink = colour(0x1c1a16), navy = colour(0x10243a)

func compose(_ shot: Shot, screen: CGImage) -> CGImage {
    // No alpha channel: App Store Connect refuses screenshots that have one.
    let context = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                            bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    context.interpolationQuality = .high
    context.setFillColor((shot.isLead ? navy : paper).cgColor)
    context.fill(CGRect(origin: .zero, size: size))

    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    let style = NSMutableParagraphStyle()
    style.alignment = .center
    style.lineHeightMultiple = 0.95
    let text = NSAttributedString(string: shot.caption, attributes: [
        .font: NSFont.systemFont(ofSize: 112, weight: .bold), .kern: -2,
        .foregroundColor: shot.isLead ? paper : ink, .paragraphStyle: style,
    ])
    text.draw(in: CGRect(x: 40, y: size.height - 400, width: size.width - 80, height: 290))

    let width: CGFloat = 1056, height = width * size.height / size.width
    let frame = CGRect(x: (size.width - width) / 2, y: 90, width: width, height: height)
    let bezel = CGPath(roundedRect: frame.insetBy(dx: -14, dy: -14), cornerWidth: 162, cornerHeight: 162, transform: nil)
    context.addPath(bezel)
    context.setFillColor((shot.isLead ? colour(0x2b5d80) : ink).cgColor)
    context.fillPath()
    context.addPath(CGPath(roundedRect: frame, cornerWidth: 148, cornerHeight: 148, transform: nil))
    context.clip()
    context.draw(screen, in: frame)
    return context.makeImage()!
}

let raw = URL(filePath: CommandLine.arguments[1]), output = URL(filePath: CommandLine.arguments[2])
let manifest = try JSONDecoder().decode([Attachments].self, from: Data(contentsOf: raw.appending(path: "manifest.json")))
let files = manifest.flatMap(\.attachments)
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

for (index, shot) in shots.enumerated() {
    guard let file = files.first(where: { $0.suggestedHumanReadableName.hasPrefix(shot.name + "_") }),
          let screen = NSBitmapImageRep(data: try Data(contentsOf: raw.appending(path: file.exportedFileName)))?.cgImage,
          screen.width == Int(size.width), screen.height == Int(size.height) else {
        fatalError("No 1320 x 2868 capture named \(shot.name)")
    }
    let png = NSBitmapImageRep(cgImage: compose(shot, screen: screen)).representation(using: .png, properties: [:])!
    try png.write(to: output.appending(path: "\(index + 1)-\(shot.name).png"))
}
