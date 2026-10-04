//
//  ReceiptField.swift
//  motlo
//
//  A receipt for an expense: photographed or picked from Photos, shrunk to
//  what is worth keeping (see `ReceiptImage`), shown as a thumbnail that opens
//  full screen. An image that can't be read is quietly not added.
//

import PhotosUI
import SwiftUI

struct ReceiptField: View {
    @Binding var data: Data?
    /// True from the moment a photo is chosen until it is ready; the editor
    /// holds Save until then, so a receipt still loading is never dropped.
    @Binding var isPreparing: Bool

    @State private var photo: PhotosPickerItem?
    @State private var choosingPhoto = false
    @State private var usingCamera = false
    @State private var viewing = false

    var body: some View {
        Group {
            if let data, let image = UIImage(data: data) {
                HStack(spacing: 12) {
                    Button { viewing = true } label: {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 56, height: 56)
                            .clipShape(.rect(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Receipt"))
                    Text("Receipt")
                    Spacer()
                    Button("Remove", role: .destructive) { self.data = nil }
                        .buttonStyle(.borderless)
                }
            } else if isPreparing {
                HStack {
                    Text("Adding receipt…").foregroundStyle(.secondary)
                    Spacer()
                    ProgressView()
                }
            } else {
                Menu {
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button("Take Photo", systemImage: "camera") { usingCamera = true }
                    }
                    Button("Choose from Photos", systemImage: "photo.on.rectangle") { choosingPhoto = true }
                } label: {
                    Label("Add Receipt", systemImage: "doc.text.viewfinder")
                }
            }
        }
        .photosPicker(isPresented: $choosingPhoto, selection: $photo, matching: .images)
        .fullScreenCover(isPresented: $usingCamera) {
            CameraPicker { image in
                isPreparing = true
                Task { await use(await Task.detached { image.jpegData(compressionQuality: 1) }.value) }
            }
            .ignoresSafeArea()
        }
        .sheet(isPresented: $viewing) { ReceiptViewer(data: data) }
        .onChange(of: photo) { _, item in
            guard let item else { return }
            photo = nil
            isPreparing = true
            Task { await use(try? await item.loadTransferable(type: Data.self)) }
        }
    }

    private func use(_ raw: Data?) async {
        defer { isPreparing = false }
        guard let raw else { return }
        let prepared = await Task.detached(priority: .userInitiated) { ReceiptImage.prepare(raw) }.value
        if let prepared { data = prepared }
    }
}

private struct ReceiptViewer: View {
    let data: Data?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if let data, let image = UIImage(data: data) {
                    Image(uiImage: image).resizable().scaledToFit()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.black)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
