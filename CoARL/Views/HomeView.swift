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
    
    var body: some View {
        VStack(spacing: 30) {
            Text("Welcome to CoARL!")
                .font(.extraLargeTitle)

            // 1. The Fish Section
            Model3D(named: "Shiny_Fish", bundle: realityKitContentBundle) { model in
                model.resizable()
                    .scaledToFit()
                    .frame(width: 300, height: 300)
                    .offset(z: -120)
            } placeholder: {
                ProgressView()
                    .frame(width: 300, height: 300)
            }

            // 2. The Button Section
            if !appState.immersiveSpaceOpened {
                Button("Enter Immersive Space") {
                    Task {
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
        // 3. The "Wake Up" Task
        .task {
            // This forces the permission prompt to appear
            await appState.requestWorldSensingAuthorization()
        }
    }
}

//struct HomeView: View {
//    let appState: AppState
//    let modelLoader: ModelLoader
//    let immersiveSpaceIdentifier: String
//
//    @Environment(\.openImmersiveSpace) private var openImmersiveSpace
//    @Environment(\.dismissImmersiveSpace) private var dismissImmersiveSpace
//    @Environment(\.scenePhase) private var scenePhase
//
//    @State private var isRequestingImmersiveSpace = false
//
////    var body: some View {
////        VStack(spacing: 24) {
////            // --- HEADER ---
////            VStack(spacing: 8) {
////                Text("Welcome to CoARL")
////                    .font(.largeTitle)
////                    .accessibilityAddTraits(.isHeader)
////                .font(.caption2)
////
////                Model3D(named: "Shiny_Fish", bundle: realityKitContentBundle) { model in
////                                        model.resizable()
////                                            .scaledToFit()
////                                            .scaleEffect(0.75)
////                                            .offset(z: -120) // for "Shiny_Fish"
//////                                            .offset(z: -750) // for "Fish_Animated"
////                                    } placeholder: {
////                                        ProgressView()
////                                            .offset(z: -30)
////                                    }
////
////                // If you don't have an InfoLabel view, use this simple text:
////                Text(appState.allRequiredAuthorizationsAreGranted ? "Ready to explore." : "Permissions required to view the reef.")
////                    .font(.caption)
////                    .foregroundStyle(.secondary)
////            }
////            .padding()
////            .glassBackgroundEffect()
////
////            // --- LOADING OR ENTER BUTTON ---
////            Group {
////                if !modelLoader.didFinishLoading {
////                    VStack(spacing: 12) {
////                        Text("Loading Coral Reef...")
////                        ProgressView(value: modelLoader.progress)
////                            .frame(maxWidth: 200)
////                    }
////                }
////                // Show entry button only when immersive space is not opened
////                else if !appState.immersiveSpaceOpened {
////                    Button {
////                        Task {
////                            // Prevent multiple concurrent open requests
////                            guard !appState.immersiveSpaceOpened, !isRequestingImmersiveSpace else { return }
////                            isRequestingImmersiveSpace = true
////                            defer { isRequestingImmersiveSpace = false }
////
////                            let result = await openImmersiveSpace(id: immersiveSpaceIdentifier)
////                            switch result {
////                            case .opened:
////                                break
////                            case .userCancelled:
////                                print("User cancelled opening immersive space")
////                            case .error:
////                                print("Error opening space")
////                            @unknown default:
////                                break
////                            }
////                        }
////                    } label: {
////                        Text("Enter Immersive Space")
////                            .font(.title2)
////                            .padding()
////                            .background(.thinMaterial)
////                            .clipShape(.capsule)
////                    }
////                    .disabled(!appState.canEnterImmersiveSpace || isRequestingImmersiveSpace) // This is what was greyed out!
////                } else {
////                    // This shows once you are INSIDE the space
////                    Button("Exit Immersive Space", role: .destructive) {
////                        Task {
////                            await dismissImmersiveSpace()
////                            appState.didLeaveImmersiveSpace()
////                            isRequestingImmersiveSpace = false
////                        }
////                    }
////                    .keyboardShortcut(.cancelAction)
////                }
////            }
////            .padding(30)
////            .glassBackgroundEffect()
////        }
////        // --- ARKIT LIFECYCLE MANAGEMENT ---
////        .onChange(of: scenePhase) { _, newPhase in
////            if newPhase == .active {
////                Task {
////                    await appState.queryWorldSensingAuthorization()
////                    isRequestingImmersiveSpace = false
////                }
////            } else if appState.immersiveSpaceOpened {
////                // Leave the immersive space when the user dismisses the app.
////                Task {
////                    await dismissImmersiveSpace()
////                    appState.didLeaveImmersiveSpace()
////                    isRequestingImmersiveSpace = false
////                }
////            }
////        }
////        .onChange(of: appState.providersStoppedWithError) { _, errorOccurred in
////            if errorOccurred && appState.immersiveSpaceOpened {
////                Task {
////                    await dismissImmersiveSpace()
////                    appState.didLeaveImmersiveSpace()
////                    isRequestingImmersiveSpace = false
////                }
////            }
////        }
////        .task {
////            // 1. Start monitoring first (runs in background)
////            let _ = Task {
////                await appState.monitorSessionEvents()
////            }
////
////            // 2. Check support and request
////            if WorldTrackingProvider.isSupported && PlaneDetectionProvider.isSupported {
////                print("ARKit Providers supported, requesting auth...")
////                await appState.requestWorldSensingAuthorization()
////            } else {
////                print("ARKit Providers NOT supported on this device/version")
////            }
////        }
////    }
//    var body: some View {
//        ZStack {
//            // 1. The 3D Model Layer (Background)
//            Model3D(named: "Shiny_Fish", bundle: realityKitContentBundle) { model in
//                model.resizable()
//                    .scaledToFit()
//                    .frame(depth: 300)
//                    .frame(width: 400, height: 300)
//                    .offset(z: 50) // Bring it forward slightly into the room
//            } placeholder: {
//                ProgressView()
//            }
//
//
//            // 2. The UI Layer (Foreground)
//            VStack(spacing: 40) {
//                VStack(spacing: 8) {
//                    Text("Welcome to CoARL")
//                        .font(.largeTitle)
//                        .bold()
//
//                    Text(appState.allRequiredAuthorizationsAreGranted ? "Ready to explore." : "Permissions required to view the reef.")
//                        .font(.caption)
//                        .foregroundStyle(.secondary)
//                }
//                .padding()
//                .glassBackgroundEffect()
//
//                if !modelLoader.didFinishLoading {
//                    VStack {
//                        Text("Loading Coral Reef...")
//                        ProgressView(value: modelLoader.progress)
//                            .frame(maxWidth: 200)
//                    }
//                    .padding()
//                    .glassBackgroundEffect()
//                } else {
//                    Button {
//                        handleImmersiveButton()
//                    } label: {
//                        Text(appState.immersiveSpaceOpened ? "Exit Immersive Space" : "Enter Immersive Space")
//                            .font(.title2)
//                            .padding()
//                    }
//                    .disabled(isRequestingImmersiveSpace)
//                    .glassBackgroundEffect() // Apply effect to the button specifically or a container
//                }
//            }
//        }
//        .task {
//            // Ensure we check/request auth when the view appears
//            await appState.requestWorldSensingAuthorization()
//
//            let _ = Task {
//                await appState.monitorSessionEvents()
//            }
//        }
//    }
//
//    // Helper to clean up the Task logic in the View
//    private func handleImmersiveButton() {
//        Task {
//            if appState.immersiveSpaceOpened {
//                await dismissImmersiveSpace()
//                appState.didLeaveImmersiveSpace()
//            } else {
//                isRequestingImmersiveSpace = true
//                let result = await openImmersiveSpace(id: immersiveSpaceIdentifier)
//                if result == .opened {
//                    // appState.didEnterImmersiveSpace() // Make sure you call this!
//                }
//                isRequestingImmersiveSpace = false
//            }
//        }
//    }
//}
//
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




//struct HomeView: View {
//    let appState: AppState
//    let modelLoader: ModelLoader
//    let immersiveSpaceIdentifier: String
//
//    @Environment(\.openImmersiveSpace) private var openImmersiveSpace
//    @Environment(\.dismissImmersiveSpace) private var dismissImmersiveSpace
//    @Environment(\.scenePhase) private var scenePhase
//
//    var body: some View {
//        VStack(spacing: 20) {
//            Text("Welcome to CoARL!")
//                .font(.title)
//
//            // Simple 3D model preview
//            Model3D(named: "Shiny_Fish", bundle: realityKitContentBundle) { model in
//                model.resizable()
//                     .scaledToFit()
////                     .scaleEffect(0.5)
//                     .offset(z: -90)
//            } placeholder: {
//                ProgressView()
//                    .offset(z: -30)
//            }
//            .frame(width: 500, height: 300)
//
//            // Button to enter immersive space
//            if !appState.immersiveSpaceOpened {
//                Button("Enter Immersive Space") {
//                    Task {
//                        switch await openImmersiveSpace(id: immersiveSpaceIdentifier) {
//                        case .opened: break
//                        case .error: print("Error opening immersive space")
//                        case .userCancelled:
//                        print("User cancelled")
//                        @unknown default: break
//                        }
//                    }
//                }
//                .disabled(!appState.canEnterImmersiveSpace)
//            }
//        }
//        .padding()
//        .glassBackgroundEffect()
//
//    }
//}
//
//#Preview {
//    let sampleDescriptor = ModelDescriptor(
//        fileName: "Fish_Animated",
//        displayName: "Animated Fish",
//        percentage: 0.5,
//        minScale: 0.25,
//        maxScale: 0.5,
//        density: 1
//    )
//
//    HomeView(
//        appState: AppState.previewAppState(),
//        modelLoader: ModelLoader(descriptors: [sampleDescriptor]),
//        immersiveSpaceIdentifier: "Coral Reef"
//    )
//}
