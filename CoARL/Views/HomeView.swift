/*
See the LICENSE.txt file for this sample’s licensing information.

Abstract:
The main user interface.
*/

import SwiftUI
import ARKit
import RealityKit
import RealityKitContent

struct HomeView: View {
    let appState: AppState
    let modelLoader: ModelLoader
    let immersiveSpaceIdentifier: String
    
    @Environment(\.openImmersiveSpace) private var openImmersiveSpace
    @Environment(\.dismissImmersiveSpace) private var dismissImmersiveSpace
    @Environment(\.scenePhase) private var scenePhase
    
    var body: some View {
        VStack(spacing: 30) {
            Text("Welcome to CoARL!")
                .font(.extraLargeTitle)

            // 1. The Fish Section
            Model3D(named: "Shiny_Fish", bundle: realityKitContentBundle) { model in
                model.resizable()
                    .scaledToFit()
                    .frame(width: 300, height: 300)
                    .offset(z: -80)
            } placeholder: {
                ProgressView()
                    .frame(width: 300, height: 300)
            }
            
            // 2. Play opening chime sound on startup and whenever opening app for the first time
            .task {
                // runs when the view first appears
                if scenePhase == .active {
                    AudioManager.shared.playSound(name: "opening", type: "wav", volume: 0.05, loop: false)
                }
            }
            // runs whenever we reopen the app
            .onChange(of: scenePhase) { oldPhase, newPhase in
                if newPhase == .active {
                    AudioManager.shared.playSound(name: "opening", type: "wav", volume: 0.05, loop: false)
                }
            }

            // 3. The Button Section
            if !appState.immersiveSpaceOpened {
                Button("Enter Immersive Space") {
                    Task {
                        AudioManager.shared.playSound(name: "reefAmbience", type: "wav", volume: 0.05, loop: true)
                        let result = await openImmersiveSpace(id: immersiveSpaceIdentifier)
                        if result == .error {
                            print("Check if the ID in CoARLApp matches this ID: \(immersiveSpaceIdentifier)")
                        }
                    }
                }
                .controlSize(.large)
                // If this is still greyed out, appState.canEnterImmersiveSpace logic is failing
                .disabled(!appState.canEnterImmersiveSpace)
            } else {
                // Show exit button when immersive space is open
                Button("Exit Immersive Space", role: .destructive) {
                    Task {
                        AudioManager.shared.stopSound()
                        await dismissImmersiveSpace()
                        appState.didLeaveImmersiveSpace()
                    }
                }
                .controlSize(.large)
                .keyboardShortcut(.cancelAction)
            }
        }
        .padding(60)
        .glassBackgroundEffect()
        // 4. The "Wake Up" Task
        .task {
            // This forces the permission prompt to appear
            await appState.requestWorldSensingAuthorization()
        }
    }
}

#Preview {
    let sampleDescriptor = ModelDescriptor(
        fileName: "Fish_Animated",
        displayName: "Animated Fish",
        minScale: 0.25,
        maxScale: 0.5,
        density: 1
    )
    
    HomeView(
        appState: AppState.previewAppState(),
        modelLoader: ModelLoader(descriptors: [sampleDescriptor]),
        immersiveSpaceIdentifier: "Coral Reef"
    )
}
