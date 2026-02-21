//
//  ImmersiveView.swift
//  CoARL
//
//  Created by anayap on 1/29/26.
//

import SwiftUI
import ARKit
import RealityKit
import RealityKitContent

struct ImmersiveView: View {
    @State private var placementManager: PlacementManager?
    @State private var sceneReconstruction: SceneReconstructionProvider?
    @State private var pathManager: PathManager?
    var appState: AppState

    // Add the environment dismiss handler so we can close the immersive space
    @Environment(\.dismissImmersiveSpace) private var dismissImmersiveSpace

    var body: some View {
        RealityView { content in
            SwimmingComponent.registerComponent()
            StationaryComponent.registerComponent()
            PointToPointComponent.registerComponent()
            SwimmingSystem.registerSystem()

            print("Registered components")

            // 1. Initialize the manager(s)
            let placementManager = PlacementManager(appState: appState, debug: false)
            self.placementManager = placementManager

            print("Init placement manager")

            let pathManager = PathManager(appState: appState)
            self.pathManager = pathManager

            print("Init path manager")

            // 2. Add the root entity where all fish will be placed
            // Note: You need to make 'rootEntity' internal or public in PlacementManager
            content.add(placementManager.rootEntity)
            content.add(pathManager.rootEntity)
            
            print("Added root entities")
                     
            // 3. Add the underwater blue filter
            content.add(createUnderwaterFilter())
            
            print("Created underwater filter")
            
            // Tell AppState we are live
            appState.immersiveSpaceOpened(with: placementManager, and: pathManager)
        }
        .overlay(alignment: .topTrailing) {
            // Provide an in-content exit button so the user can always exit the space
            Button {
                Task {
                    // Ask the system to dismiss the immersive space and update app state
                    await dismissImmersiveSpace()
                    appState.didLeaveImmersiveSpace()
                }
            } label: {
                // Keep the label simple and visible in immersive contexts
                Image(systemName: "xmark.circle.fill")
                    .font(.title)
                    .foregroundStyle(.white)
                    .shadow(radius: 2)
                    .padding(20)
            }
            .accessibilityLabel("Exit Immersive Space")
        }
        .onDisappear {
            // Ensure app state is cleaned up if the immersive space is dismissed by other means
            appState.didLeaveImmersiveSpace()
        }
        .task {
            // Start the ARKit Session with Plane Detection + Scene Reconstruction
            let planeData = PlaneDetectionProvider(alignments: [.horizontal])
            let worldTracking = WorldTrackingProvider()
            let roomTracking = RoomTrackingProvider()
            let sceneReconstruction = SceneReconstructionProvider(modes: [.classification])
            self.sceneReconstruction = sceneReconstruction

            do {
                try await appState.arkitSession.run([
                    planeData,
                    worldTracking,
                    roomTracking,
                    sceneReconstruction
                ])

                Task {
                    for await update in planeData.anchorUpdates {
                        if ![.floor, .table, .seat].contains(update.anchor.surfaceClassification) {
                            continue
                        }
                        await placementManager?.handlePlaneUpdate(update)
                    }
                }
                
                Task {
                    for await update in worldTracking.anchorUpdates {
                        // This is where you'd update your collision meshes
                        await pathManager?.handleWorldUpdate(update)
                    }
                }
                
                Task {
                    for await update in roomTracking.anchorUpdates {
                        // Update your "confines" logic
                        try await pathManager?.handleRoomUpdate(update)
                    }
                }

                Task {
                    for await update in sceneReconstruction.anchorUpdates {
                        // This is where you'd update your collision meshes
                        await pathManager?.handleSceneMeshUpdate(update)
                    }
                }

            } catch {
                print("ARKit Session failed: \(error)")
            }
        }
        .task {
            // Wait for scene reconstruction provider to be ready
            while sceneReconstruction == nil {
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
            guard let meshData = sceneReconstruction else { return }

            // Stream mesh updates to PlacementManager
            for await update in meshData.anchorUpdates {
                await placementManager?.handleMeshUpdate(update)
            }
        }
    }
}
