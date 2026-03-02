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
    @State private var pathManager: PathManager?
    var appState: AppState

    // Add the environment dismiss handler so we can close the immersive space
    @Environment(\.dismissImmersiveSpace) private var dismissImmersiveSpace

    var body: some View {
        RealityView { content, attachments in
            SwimmingComponent.registerComponent()
            StationaryComponent.registerComponent()
            PointToPointComponent.registerComponent()
            GrabbedComponent.registerComponent()
            FishLabelComponent.registerComponent()
            SwimmingSystem.registerSystem()

            print("Registered components")

            // 1. Initialize the manager(s)
            let placementManager = PlacementManager(appState: appState)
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
        } update: { content, attachments in
            guard let placementManager else { return }
            for panel in placementManager.activeInfoPanels {
                if let attachmentEntity = attachments.entity(for: panel.id) {
                    if attachmentEntity.parent == nil,
                       let coral = placementManager.coralEntityMap[panel.id] {
                        // Add to content (world space) so it isn't scaled by the coral
                        content.add(attachmentEntity)
                        // Always face the user
                        attachmentEntity.components.set(BillboardComponent())
                        // Position directly above the coral in world space
                        let coralWorldPos = coral.position(relativeTo: nil)
                        let bounds = coral.visualBounds(relativeTo: nil)
                        let topY = bounds.max.y
                        attachmentEntity.position = SIMD3<Float>(coralWorldPos.x, topY, coralWorldPos.z)
                        print("[CoralInfo] Placed panel '\(panel.modelFileName)' at world pos \(attachmentEntity.position)")
                    }
                }
            }
            print("[CoralInfo] update: activeInfoPanels count = \(placementManager.activeInfoPanels.count)")
        } attachments: {
            if let placementManager {
                ForEach(placementManager.activeInfoPanels) { panel in
                    Attachment(id: panel.id) {
                        CoralInfoView(modelName: panel.modelFileName)
                    }
                }
            }
        }
        .gesture(
            SpatialTapGesture()
                .targetedToAnyEntity()
                .onEnded { value in
                    placementManager?.handleCoralTap(value.entity)
                }
        )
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
            // 3. Start the ARKit Session for Plane Detection
            let planeData = PlaneDetectionProvider(alignments: [.horizontal])
            let worldTracking = WorldTrackingProvider()
            let roomTracking = RoomTrackingProvider()
            let sceneReconstruction = SceneReconstructionProvider()
            let handTracking = HandTrackingProvider()

//            do {
//                try await appState.arkitSession.run([planeData])
//                // 4. Feed the updates to your PlacementManager
//                for await update in planeData.anchorUpdates {
//                    if ![.floor, .table, .seat].contains(update.anchor.surfaceClassification) {
//                        continue
//                    }
//                    await placementManager?.handlePlaneUpdate(update)
//                }
            
            do {
                try await appState.arkitSession.run([
                    planeData,
                    worldTracking,
                    roomTracking,
                    sceneReconstruction,
                    handTracking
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

                // Head gaze dwell detection (opens panel after 1s dwell)
                placementManager?.worldTracking = worldTracking
                Task {
                    await placementManager?.run(function: {
                        placementManager?.checkGaze()
                    }, withFrequency: 15)
                }

                // Fish gaze label
                pathManager?.worldTracking = worldTracking
                Task {
                    await pathManager?.run(function: {
                        pathManager?.checkFishGaze()
                    }, withFrequency: 15)
                }

                // Fish grab detection
                pathManager?.handTracking = handTracking
                Task {
                    await pathManager?.run(function: {
                        pathManager?.checkFishGrab()
                    }, withFrequency: 30)
                }

            } catch {
                print("ARKit Session failed: \(error)")
            }
        }
    }
}
