//
//  ScanDetailView.swift
//  Scan
//

import SwiftData
import SwiftUI

/// One scan: its pages, sharing its PDF, renaming and deleting it.
struct ScanDetailView: View {

    @Environment(\.modelContext) private var modelContext
    @Environment(\.imageStore) private var imageStore

    let scan: Scan
    /// Called once the scan has been deleted, to leave this screen.
    let onDelete: () -> Void

    @State private var viewedPage: ViewedPage?
    @State private var isRenaming = false
    @State private var draftTitle = ""
    @State private var pendingDeletion: Scan?
    @State private var previewImage: UIImage?

    private var library: ScanLibrary {
        ScanLibrary(context: modelContext, store: imageStore)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("\(scan.createdAt, format: .dateTime.day().month().year().hour().minute()) · ^[\(scan.pages.count) page](inflect: true)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 16)], spacing: 16) {
                    ForEach(Array(scan.pages.enumerated()), id: \.element.imageID) { index, page in
                        Button {
                            showPage(page, number: index + 1)
                        } label: {
                            VStack(spacing: 6) {
                                PageThumbnail(imageID: page.imageID)
                                    .shadow(color: .black.opacity(0.2), radius: 3, y: 1)
                                Text("Page \(index + 1)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Page \(index + 1)")
                        .accessibilityHint("Shows the page full screen")
                        .accessibilityAddTraits(.isButton)
                    }
                }
            }
            .padding()
        }
        .navigationTitle(scan.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu("More", systemImage: "ellipsis") {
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
        .safeAreaInset(edge: .bottom) {
            ShareLink(
                item: library.pdf(for: scan),
                preview: SharePreview(scan.title, image: previewImage.map(Image.init(uiImage:)) ?? Image(systemName: "doc.text"))
            ) {
                Label("Share PDF", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding()
        }
        .task(id: scan.pages.first?.imageID) {
            if let id = scan.pages.first?.imageID {
                previewImage = await imageStore.retrieveThumbnail(uuid: id)
            }
        }
        .sheet(item: $viewedPage) { page in
            ImageViewer(image: page.image, title: "Page \(page.number)")
        }
        .alert("Rename Scan", isPresented: $isRenaming) {
            TextField("Title", text: $draftTitle)
                .submitLabel(.done)
            Button("Rename") {
                do {
                    try library.rename(scan, to: draftTitle)
                } catch {
                    ErrorHandler.shared.log(error, context: "Renaming a scan")
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The title is also the shared PDF's file name.")
        }
        .deleteScanConfirmation(for: $pendingDeletion) { scan in
            onDelete()
            do {
                try library.delete(scan)
            } catch {
                ErrorHandler.shared.log(error, context: "Deleting a scan")
            }
        }
    }

    /// Loads the full-size page, then shows it, so the sheet presents with its
    /// image already in hand.
    private func showPage(_ page: ScanPage, number: Int) {
        Task {
            if let image = await imageStore.retrieveImage(uuid: page.imageID) {
                viewedPage = ViewedPage(number: number, image: image)
            }
        }
    }
}

/// A page shown full screen, keyed so `sheet(item:)` presents with its image
/// already in hand.
private struct ViewedPage: Identifiable {
    let number: Int
    let image: UIImage
    var id: Int { number }
}
