/*
See the LICENSE.txt file for this sample’s licensing information.

Abstract:
The app’s entry point.
*/

import SwiftUI
import RealityKit

private enum UIIdentifier {
    static let immersiveSpace = "Coral Reef"
}

let modelDescriptors = [
    ModelDescriptor(
        fileName: "Low_Poly_Coral",
        displayName: "Red Coral",
        minScale: 0.1,
        maxScale: 0.7,
        density: 4
    ),
    ModelDescriptor(
        fileName: "Low_Poly_Coral_2",
        displayName: "Tubular Coral",
        minScale: 0.05,
        maxScale: 0.2,
        density: 3
    ),
    ModelDescriptor(
        fileName: "Brain_Coral",
        displayName: "Squished Coral",
        minScale: 0.2,
        maxScale: 0.5,
        density: 3
    ),
    ModelDescriptor(
        fileName: "Blue_Coral",
        displayName: "Blue Coral",
        minScale: 0.2,
        maxScale: 1,
        density: 1
    ),
]

let motionDescriptors: [String: MotionDescriptor] = [
    "Angelfish": MotionDescriptor(
        assetName: "Angelfish_Animated",
        displayName: "Angelfish",
        count: 10,
        scale: 0.015,
        motion: MotionStyle.moving,
        minStepSpeed: 0.1,
        maxStepSpeed: 0.2,
        animSpeedScale: 5.0
    ),
    "Spotted_Jellyfish": MotionDescriptor(
        assetName: "Spotted_Jellyfish_Animated",
        count: 2,
        scale: 0.001,
        motion: MotionStyle.moving,
        minStepSpeed: 0.00001,
        maxStepSpeed: 0.00002,
        animSpeedScale: 1.0
    ),
    "Moon_Jellyfish": MotionDescriptor(
        assetName: "Moon_Jellyfish_Animated",
        displayName: "Moon Jellyfish",
        count: 5,
        scale: 0.001,
        motion: MotionStyle.stationary,
        minStepSpeed: 0.5,
        maxStepSpeed: 3,
        animSpeedScale: 5.0
    ),
    "Clownfish": MotionDescriptor(
        assetName: "Clownfish_Animated",
        displayName: "Clownfish",
        count: 10,
        scale: 0.0003,
        motion: MotionStyle.ptp
    ),
    "Manta_Ray": MotionDescriptor(
        assetName: "Manta_Ray_Animated",
        count: 1,
        scale: 0.01,
        motion: MotionStyle.ptp,
        animSpeedScale: 1.0
    )
]

@main
@MainActor
struct CoARLApp: App {
    @State private var appState = AppState()
    @State private var modelLoader = ModelLoader(descriptors: modelDescriptors)
    
    @Environment(\.dismissImmersiveSpace) private var dismissImmersiveSpace
    @Environment(\.scenePhase) private var scenePhase
    
    init() {
        /// Register the system so RealityKit knows about it.
        SwimmingSystem.registerSystem()
        SwimmingComponent.registerComponent()
        StationaryComponent.registerComponent()
    }

    var body: some SwiftUI.Scene {
        WindowGroup {
            HomeView(
                appState: appState,
                modelLoader: modelLoader,
                immersiveSpaceIdentifier: UIIdentifier.immersiveSpace
            )
            // Keep the loading task here - it's specific to the main window
            .task {
                if !modelLoader.didStartLoading {
                    await modelLoader.loadObjects()
                    appState.models = modelLoader.models
                }
            }
        }
        .windowResizability(.contentSize)
        .windowStyle(.plain)

        // Keep the ImmersiveSpace simple.
        // Logic for dismissing it is already inside HomeView's onChange.
        ImmersiveSpace(id: UIIdentifier.immersiveSpace) {
            ImmersiveView(appState: appState)
        }
    }
}
