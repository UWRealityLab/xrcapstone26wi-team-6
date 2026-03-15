//
//  InfoPanelView.swift
//  CoARL
//

import SwiftUI

// MARK: - Shared Data Model

struct InfoPanelData: Identifiable {
    let id: UUID
    let title: String
    let body: String
    let type: PanelType
    let imagePaths: [String]

    enum PanelType {
        case fish, coral
    }

    init(id: UUID = UUID(), title: String, body: String, type: PanelType, imagePaths: [String] = []) {
        self.id = id
        self.title = title
        self.body = body
        self.type = type
        self.imagePaths = imagePaths
    }
}

// MARK: - Unified Panel View

struct InfoPanelView: View {
    @Binding var isShowing: Bool
    let data: InfoPanelData?

    var body: some View {
        VStack(spacing: 12) {

            // Header
            HStack(alignment: .center) {
                HStack(spacing: 8) {
                    Image(systemName: iconName)
                        .font(.title3)
                        .foregroundStyle(.white.opacity(0.8))
                    Text(data?.title ?? "Unknown")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundStyle(.white)
                }
                Spacer()
                Button {
                    isShowing = false
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.white.opacity(0.7))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)

            Divider()
                .overlay(.white.opacity(0.2))
                .padding(.horizontal, 20)

            // Image Slideshow
            if let paths = data?.imagePaths, !paths.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(paths, id: \.self) { path in
                            if let uiImage = UIImage(contentsOfFile: path) {
                                Image(uiImage: uiImage)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 200, height: 140)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            } else {
                                // Fallback if image fails to load
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(.white.opacity(0.1))
                                    .frame(width: 200, height: 140)
                                    .overlay {
                                        Image(systemName: "photo")
                                            .foregroundStyle(.white.opacity(0.4))
                                            .font(.largeTitle)
                                    }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                }
                .frame(height: 140)
            }

            // Body
            ScrollView {
                Text(data?.body ?? "No information available.")
                    .font(.system(size: 18))
                    .foregroundStyle(.white.opacity(0.9))
                    .multilineTextAlignment(.leading)
                    .lineLimit(nil)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)
            }
            .frame(maxHeight: 220)

            // Footer
            HStack {
                Spacer()
                Button("Dismiss") {
                    isShowing = false
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
        }
        .frame(width: 500)
        .background(.ultraThinMaterial)
        .glassBackgroundEffect()
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var iconName: String {
        switch data?.type {
        case .fish:  return "fish.fill"
        case .coral: return "leaf.fill"
        case .none:  return "info.circle"
        }
    }
}
