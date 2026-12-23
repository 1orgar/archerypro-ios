import SwiftUI
import UIKit
import Photos
import ArcheryCore

public struct WorkoutShareSheet: View {
    @Environment(\.dismiss) private var dismiss
    public let session: TrainingSession
    
    @State private var selectedFormat: ShareCardAspectRatio = .post
    @State private var selectedVariantIndex: Int = 0
    @State private var renderedImage: UIImage? = nil
    @State private var saveAlertMessage: String? = nil
    
    public init(session: TrainingSession) {
        self.session = session
    }
    
    private var photos: [UIImage] {
        session.photos.compactMap { UIImage(data: $0) }
    }
    
    private var totalVariants: Int {
        1 + photos.count
    }
    
    public var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Picker(L10n.format, selection: $selectedFormat) {
                    ForEach(ShareCardAspectRatio.allCases) { format in
                        Text(format.displayName).tag(format)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.top, 6)
                .onChange(of: selectedFormat) { _, _ in
                    generateImage()
                }
                
                if !photos.isEmpty {
                    HStack(spacing: 8) {
                        Button(action: {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                selectedVariantIndex = 0
                            }
                        }) {
                            HStack(spacing: 4) {
                                Image(systemName: "target")
                                Text(L10n.targetCard)
                            }
                            .font(.caption.bold())
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(selectedVariantIndex == 0 ? Color.accentColor : Color(uiColor: .secondarySystemFill))
                            .foregroundColor(selectedVariantIndex == 0 ? .white : .primary)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        
                        ForEach(Array(photos.enumerated()), id: \.offset) { idx, _ in
                            Button(action: {
                                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                    selectedVariantIndex = idx + 1
                                }
                            }) {
                                HStack(spacing: 4) {
                                    Image(systemName: "photo.fill")
                                    Text("\(L10n.photoCard) \(idx + 1)")
                                }
                                .font(.caption.bold())
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(selectedVariantIndex == idx + 1 ? Color.accentColor : Color(uiColor: .secondarySystemFill))
                                .foregroundColor(selectedVariantIndex == idx + 1 ? .white : .primary)
                                .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.top, 2)
                }
                
                Spacer()
                
                let previewSize = selectedFormat.previewDimensions
                TabView(selection: $selectedVariantIndex) {
                    WorkoutShareCardView(session: session, format: selectedFormat, backgroundPhoto: nil)
                        .shadow(color: .black.opacity(0.35), radius: 14, y: 6)
                        .tag(0)
                    
                    ForEach(Array(photos.enumerated()), id: \.offset) { idx, photo in
                        WorkoutShareCardView(session: session, format: selectedFormat, backgroundPhoto: photo)
                            .shadow(color: .black.opacity(0.35), radius: 14, y: 6)
                            .tag(idx + 1)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: photos.isEmpty ? .never : .automatic))
                .frame(width: previewSize.width, height: previewSize.height + (photos.isEmpty ? 0 : 28))
                .onChange(of: selectedVariantIndex) { _, _ in
                    generateImage()
                }
                
                Spacer()
                
                VStack(spacing: 8) {
                    if let image = renderedImage {
                        ShareLink(
                            item: Image(uiImage: image),
                            preview: SharePreview(
                                "\(session.title) - \(session.totalScore) \(L10n.points)",
                                image: Image(uiImage: image)
                            )
                        ) {
                            Label(L10n.share, systemImage: "square.and.arrow.up.fill")
                                .font(.headline)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity, minHeight: 46)
                                .background(Color.accentColor)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        
                        Button(action: saveImageToPhotos) {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.down.to.line.circle")
                                Text(L10n.saveImage)
                            }
                            .font(.subheadline.bold())
                            .foregroundColor(.primary)
                            .frame(maxWidth: .infinity, minHeight: 38)
                            .background(Color(uiColor: .secondarySystemFill))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                    } else {
                        ProgressView()
                            .frame(height: 46)
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 10)
            }
            .navigationTitle(L10n.shareWorkout)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.cancel) {
                        dismiss()
                    }
                }
            }
            .onAppear {
                generateImage()
            }
            .alert(
                saveAlertMessage ?? "",
                isPresented: Binding(
                    get: { saveAlertMessage != nil },
                    set: { if !$0 { saveAlertMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) { saveAlertMessage = nil }
            }
        }
    }
    
    @MainActor
    private func generateImage() {
        let photo = selectedVariantIndex > 0 && photos.indices.contains(selectedVariantIndex - 1) ? photos[selectedVariantIndex - 1] : nil
        let cardView = WorkoutShareCardView(session: session, format: selectedFormat, backgroundPhoto: photo)
        let renderer = ImageRenderer(content: cardView)
        renderer.scale = 3.0 // Crisp 3x Retina export without excessive RAM spikes
        if let uiImage = renderer.uiImage {
            self.renderedImage = uiImage
        }
    }
    
    private func saveImageToPhotos() {
        guard let img = renderedImage else { return }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async {
                    self.saveAlertMessage = L10n.photoAccessDenied
                }
                return
            }
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAsset(from: img)
            }) { success, error in
                DispatchQueue.main.async {
                    if success {
                        self.saveAlertMessage = L10n.imageSaved
                    } else {
                        self.saveAlertMessage = error?.localizedDescription ?? L10n.photoAccessDenied
                    }
                }
            }
        }
    }
}
