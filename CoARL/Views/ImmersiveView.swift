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

private func controlRoot(for entity: Entity) -> Entity {
    var current: Entity? = entity
    while let e = current {
        if e.components.has(SwimmingComponent.self)
            || e.components.has(PointToPointComponent.self)
            || e.components.has(StationaryComponent.self)
            || e.components.has(GlidingComponent.self) {
            return e
        }
        current = e.parent
    }
    return entity
}

struct ImmersiveView: View {
    @State private var placementManager: PlacementManager?
    @State private var pathManager: PathManager?
    @State private var grabbedEntity: Entity? = nil
    @State private var showFishPanel: Bool = false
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
        .overlay(alignment: .bottom) {
            if showFishPanel {
                FishInfoPanel(isShowing: $showFishPanel)
            }
        }
        .onDisappear {
            // Ensure app state is cleaned up if the immersive space is dismissed by other means
            appState.didLeaveImmersiveSpace()
        }
        .gesture(
            DragGesture()
                .targetedToAnyEntity()
                .onChanged { value in
                    // Resolve the real fish root that has the motion component
                    let root = controlRoot(for: value.entity)

                    if grabbedEntity == nil {
                        grabbedEntity = root
                        root.components.set(GrabbedComponent())
                        showFishPanel = true
                        
                        // Optional: pause animation while grabbed
                        if var swim = root.components[SwimmingComponent.self] {
                            swim.animationController?.speed = 0
                            root.components[SwimmingComponent.self] = swim
                        }
                        if var ptp = root.components[PointToPointComponent.self] {
                            ptp.animationController?.speed = 0
                            root.components[PointToPointComponent.self] = ptp
                        }
                        if var stationary = root.components[StationaryComponent.self] {
                            stationary.animationController?.speed = 0
                            root.components[StationaryComponent.self] = stationary
                        }
                    }

                    guard grabbedEntity == root else { return }

                    // Move the root, not the child
                    if let parent = root.parent {
                        root.position = value.convert(value.location3D, from: .local, to: parent)
                    } /*else {
                        // Fallback to world-space move if needed
                        root.position = value.location3D
                    }*/
                }
                .onEnded { value in
                    let root = controlRoot(for: value.entity)
                    let dropPos = root.position

                    // Update motion from the new drop position (component still exists)
                    if var swim = root.components[SwimmingComponent.self] {
                        swim.p0 = dropPos
                        swim.t = 0.0
                        // Optionally resume animation
                        swim.animationController?.speed = swim.currentStepSpeed * 5.0
                        root.components[SwimmingComponent.self] = swim
                    }
                    if var ptp = root.components[PointToPointComponent.self] {
                        ptp.targetPoint = dropPos // or compute a new target in-room
                        ptp.speed = 0
                        ptp.turnSpeed = ptp.minTurnSpeed
                        ptp.animationController?.speed = 1.0
                        root.components[PointToPointComponent.self] = ptp
                    }
                    if var stationary = root.components[StationaryComponent.self] {
                        stationary.animationController?.speed = stationary.currentAnimationSpeed
                        root.components[StationaryComponent.self] = stationary
                    }

                    root.components.remove(GrabbedComponent.self)
                    grabbedEntity = nil
                }
        )
        .task {
            // 3. Start the ARKit Session for Plane Detection
            let planeData = PlaneDetectionProvider(alignments: [.horizontal])
            let worldTracking = WorldTrackingProvider()
            let roomTracking = RoomTrackingProvider()
            let sceneReconstruction = SceneReconstructionProvider()
            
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
    }
}
private struct FishInfoPanel: View {
    @Binding var isShowing: Bool

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Fish Controls")
                    .font(.title2).bold()
                Spacer()
                Button {
                    isShowing = false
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
                    Text("While you’re dragging, the fish’s AI is paused. Drop it anywhere to resume.")
                    Text("Tips")
                        .font(.headline)
                    Text("• Drag to reposition\n• Release to set a new path\n• Avoid colliding with coral")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
            }
            .frame(maxHeight: 240)

            HStack {
                Spacer()
                Button("Dismiss") {
                    isShowing = false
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

