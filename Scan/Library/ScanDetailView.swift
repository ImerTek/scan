//
//  ScanDetailView.swift
//  Scan
//

import PDFKit
import ScanCore
import SwiftData
import SwiftUI

/// One scan: its pages, editing them, the PDF's colour and size, sharing it,
/// renaming and deleting it.
struct ScanDetailView: View {

    @Environment(\.modelContext) private var modelContext
    @Environment(\.imageStore) private var imageStore

    let scan: Scan
    /// Called once the scan has been deleted, to leave this screen.
    let onDelete: () -> Void

    @State private var session = ScanSession()
    @State private var editMode: EditMode = .inactive
    @State private var isShowingScanner = false
    @State private var viewedPage: ViewedPage?
    @State private var croppingPage: CroppingPage?
    @State private var isRenaming = false
    @State private var draftTitle = ""
    @State private var pendingDeletion: Scan?
    @State private var previewImage: UIImage?

    private var library: ScanLibrary {
        ScanLibrary(context: modelContext, store: imageStore)
    }

    private var isEditing: Bool { editMode.isEditing }

    var body: some View {
        Group {
            if isEditing {
                pageList
            } else {
                pageGrid
            }
        }
        .navigationTitle(scan.title)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(isEditing)
        .environment(\.editMode, $editMode)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(isEditing ? "Done" : "Edit") {
                    withAnimation { editMode = isEditing ? .inactive : .active }
                }
                .bold(isEditing)
            }
            if !isEditing {
                ToolbarItem(placement: .primaryAction) {
                    Menu("More", systemImage: "ellipsis") {
                        Button("Add Pages", systemImage: "doc.badge.plus") {
                            isShowingScanner = true
                        }
                        Button("Rename", systemImage: "pencil") {
                            draftTitle = scan.title
                            isRenaming = true
                        }
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            pendingDeletion = scan
                        }
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if !isEditing {
                shareBar
            }
        }
        .overlay {
            if session.isWorking {
                ProgressOverlay(state: session.state)
            }
        }
        .task(id: PageThumbnailKey(page: scan.pages.first, color: scan.color)) {
            if let page = scan.pages.first, let stored = await imageStore.retrieveThumbnail(uuid: page.imageID) {
                previewImage = await PageRenderer.preview(stored, crop: page.crop, turn: page.turn, color: scan.color)
            }
        }
        .sheet(item: $viewedPage) { page in
            PDFPageViewer(document: page.document, title: "Page \(page.number)")
        }
        .sheet(item: $croppingPage) { page in
            CropView(image: page.image, title: "Crop Page \(page.number)", initial: page.initial) { rect in
                crop(page, to: rect)
            }
        }
        .sheet(isPresented: $isShowingScanner) {
            DocumentScannerView { images in
                guard let images, !images.isEmpty else { return }
                Task {
                    await session.addPages(images, to: scan, in: library)
                }
            }
        }
        .scanFailureAlert(for: session)
        .alert("Rename Scan", isPresented: $isRenaming) {
            TextField("Title", text: $draftTitle)
                .submitLabel(.done)
            Button("Rename") {
                perform("Renaming a scan") { try library.rename(scan, to: draftTitle) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The title is also the shared PDF's file name.")
        }
        .deleteScanConfirmation(for: $pendingDeletion) { scan in
            onDelete()
            perform("Deleting a scan") { try library.delete(scan) }
        }
    }

    // MARK: - Pages

    private var pageGrid: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("\(scan.createdAt, format: .dateTime.day().month().year().hour().minute()) · ^[\(scan.pages.count) page](inflect: true)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 16)], spacing: 16) {
                    ForEach(Array(scan.pages.enumerated()), id: \.element.imageID) { index, page in
                        Button {
                            showPage(number: index + 1)
                        } label: {
                            VStack(spacing: 6) {
                                PageThumbnail(page: page, color: scan.color)
                                    .shadow(color: .black.opacity(0.2), radius: 3, y: 1)
                                Text("Page \(index + 1)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            pageActions(for: page, at: index)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Page \(index + 1)")
                        .accessibilityHint("Shows the page full screen")
                        .accessibilityAddTraits(.isButton)
                        .accessibilityActions {
                            pageActions(for: page, at: index)
                        }
                    }
                }
            }
            .padding()
        }
    }

    /// The pages as a list to reorder, turn, crop and delete, with a way to add more.
    private var pageList: some View {
        List {
            Section {
                ForEach(Array(scan.pages.enumerated()), id: \.element.imageID) { index, page in
                    HStack(spacing: 12) {
                        PageThumbnail(page: page, color: scan.color)
                            .frame(width: 44, height: 56)
                        Text("Page \(index + 1)")
                        Spacer()
                        Group {
                            Button("Rotate Left", systemImage: "rotate.left") {
                                turnPage(at: index, clockwise: false)
                            }
                            Button("Rotate Right", systemImage: "rotate.right") {
                                turnPage(at: index, clockwise: true)
                            }
                            Button("Crop", systemImage: "crop") {
                                startCropping(page, number: index + 1)
                            }
                        }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                        .imageScale(.large)
                    }
                    .padding(.vertical, 2)
                    .deleteDisabled(scan.pages.count == 1)
                }
                .onMove { source, destination in
                    perform("Moving pages") { try library.movePages(of: scan, from: source, to: destination) }
                }
                .onDelete { offsets in
                    if let index = offsets.first {
                        perform("Deleting a page") { try library.deletePage(at: index, of: scan) }
                    }
                }
            } footer: {
                if scan.pages.count == 1 {
                    Text("A scan keeps at least one page. To remove it, delete the scan.")
                }
            }

            Section {
                Button("Add Pages", systemImage: "doc.badge.plus") {
                    isShowingScanner = true
                }
            }
        }
    }

    @ViewBuilder
    private func pageActions(for page: ScanPage, at index: Int) -> some View {
        Button("Rotate Left", systemImage: "rotate.left") {
            turnPage(at: index, clockwise: false)
        }
        Button("Rotate Right", systemImage: "rotate.right") {
            turnPage(at: index, clockwise: true)
        }
        Button("Crop", systemImage: "crop") {
            startCropping(page, number: index + 1)
        }
        if scan.pages.count > 1 {
            Button("Delete Page", systemImage: "trash", role: .destructive) {
                perform("Deleting a page") { try library.deletePage(at: index, of: scan) }
            }
        }
    }

    // MARK: - Sharing

    private var shareBar: some View {
        VStack(spacing: 12) {
            OutputOptions(scan: scan, library: library)

            ShareLink(
                item: library.pdf(for: scan),
                preview: SharePreview(scan.title, image: previewImage.map(Image.init(uiImage:)) ?? Image(systemName: "doc.text"))
            ) {
                Label("Share PDF", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .padding()
        .background(.bar)
    }

    // MARK: - Actions

    private func turnPage(at index: Int, clockwise: Bool) {
        perform("Rotating a page") { try library.turnPage(at: index, of: scan, clockwise: clockwise) }
    }

    /// Draws the page as a one-page PDF, exactly as it will be shared, then
    /// shows it, so its text can be searched and selected as a reader would.
    private func showPage(number: Int) {
        let pdf = library.pdf(for: scan)
        Task {
            do {
                let data = try await pdf.pageData(at: number - 1)
                if let document = PDFDocument(data: data) {
                    viewedPage = ViewedPage(number: number, document: document)
                }
            } catch {
                ErrorHandler.shared.log(error, context: "Showing a page")
            }
        }
    }

    /// Loads the whole page, turned but uncropped, then opens the crop screen.
    private func startCropping(_ page: ScanPage, number: Int) {
        Task {
            if let stored = await imageStore.retrieveImage(uuid: page.imageID),
               let image = await PageRenderer.preview(stored, crop: nil, turn: page.turn, color: .color) {
                croppingPage = CroppingPage(
                    number: number,
                    imageID: page.imageID,
                    turn: page.turn,
                    image: image,
                    initial: PageEdits.displayedCrop(page.crop, turn: page.turn)
                )
            }
        }
    }

    private func crop(_ page: CroppingPage, to rect: NormalizedBox) {
        // Found again by its image, in case the pages changed while cropping.
        guard let index = scan.pages.firstIndex(where: { $0.imageID == page.imageID }) else { return }
        let crop = PageEdits.crop(fromDisplayed: rect, turn: page.turn)
        perform("Cropping a page") { try library.cropPage(at: index, of: scan, to: crop) }
    }

    private func perform(_ context: String, _ action: () throws -> Void) {
        do {
            try action()
        } catch {
            ErrorHandler.shared.log(error, context: context)
        }
    }
}

/// The PDF's colour and size, and about how big it will be.
private struct OutputOptions: View {
    let scan: Scan
    let library: ScanLibrary

    @State private var estimate: Int?

    var body: some View {
        HStack(spacing: 4) {
            Picker("Colour", selection: Binding(get: { scan.color }, set: { set(color: $0) })) {
                ForEach(PageColor.allCases) { Text($0.title).tag($0) }
            }
            Picker("Size", selection: Binding(get: { scan.quality }, set: { set(quality: $0) })) {
                ForEach(PDFQuality.allCases) { Text($0.title).tag($0) }
            }
            Spacer(minLength: 8)
            Group {
                if let estimate {
                    Text("About \(Int64(estimate), format: .byteCount(style: .file))")
                        .accessibilityLabel("Estimated PDF size, about \(Int64(estimate), format: .byteCount(style: .file))")
                } else {
                    ProgressView()
                        .accessibilityLabel("Estimating the PDF's size")
                }
            }
            .font(.subheadline)
            .monospacedDigit()
            .foregroundStyle(.secondary)
        }
        .pickerStyle(.menu)
        .task(id: Key(pages: scan.pages, color: scan.color, quality: scan.quality)) {
            estimate = nil
            do {
                estimate = try await library.pdf(for: scan).estimatedSize()
            } catch is CancellationError {
            } catch {
                ErrorHandler.shared.log(error, context: "Estimating the PDF's size")
            }
        }
    }

    private func set(color: PageColor? = nil, quality: PDFQuality? = nil) {
        do {
            try library.setOutput(of: scan, color: color ?? scan.color, quality: quality ?? scan.quality)
        } catch {
            ErrorHandler.shared.log(error, context: "Changing the PDF's settings")
        }
    }

    private struct Key: Hashable {
        let pages: [ScanPage]
        let color: PageColor
        let quality: PDFQuality
    }
}

extension PageColor {
    var title: String {
        switch self {
        case .color: "Colour"
        case .greyscale: "Greyscale"
        case .blackAndWhite: "Black & White"
        }
    }
}

extension PDFQuality {
    var title: String {
        switch self {
        case .small: "Small"
        case .standard: "Standard"
        case .best: "Best"
        }
    }
}

/// Redraws the share sheet's preview when the first page or the colour changes.
private struct PageThumbnailKey: Hashable {
    let page: ScanPage?
    let color: PageColor
}

/// A page shown full screen, keyed so `sheet(item:)` presents with its PDF
/// already drawn.
private struct ViewedPage: Identifiable {
    let number: Int
    let document: PDFDocument
    var id: Int { number }
}

/// A page on the crop screen: the whole page, turned, and the crop it has now.
private struct CroppingPage: Identifiable {
    let number: Int
    let imageID: String
    let turn: QuarterTurn
    let image: UIImage
    let initial: NormalizedBox
    var id: String { imageID }
}
