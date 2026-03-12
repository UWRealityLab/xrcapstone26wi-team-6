//
//  FishInfoView.swift
//  CoARL
//
//  Created by anayap on 3/9/26.
//

import SwiftUI
import ARKit
import RealityKit
import RealityKitContent

struct FishInfoPanel: View {
    var onDismiss: (() -> Void)? = nil
    let data: FishData?

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text("What am I??")
                    .font(.title2).bold()
                Spacer()
                Button {
                    onDismiss?()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)

            Divider().opacity(0.3)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
//                    Text("While you’re dragging, the fish’s AI is paused. Drop it anywhere to resume.")
//                    Text("Tips")
//                        .font(.headline)
//                    Text("• Drag to reposition\n• Release to set a new path\n• Avoid colliding with coral")
                    Text(data?.text ?? "No fish data lolll")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
            }
            .frame(maxHeight: 240)

            HStack {
                Spacer()
                Button("Dismiss") {
                    onDismiss?()
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(16)
        }
        .frame(width: 500)
        .background(.ultraThinMaterial)
        .glassBackgroundEffect()
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .padding(.bottom, 24)
    }
}

struct FishInfoPanelWindow: View {

    var appState: AppState
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {

        VStack {
            FishInfoPanel(
                onDismiss: {
                    appState.isFishInfoShowing = false
                    dismissWindow(id: "fishInfo")
                },
                data: appState.activeFishData
            )

            Button("Close") {
                appState.isFishInfoShowing = false
                dismissWindow(id: "fishInfo")
            }
        }
        .onDisappear { appState.isFishInfoShowing = false }
        .padding()
    }
}
