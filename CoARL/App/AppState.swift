/*
See the LICENSE.txt file for this sample’s licensing information.

Abstract:
The app’s overall state.
*/

import Foundation
import ARKit
import RealityKit

@Observable
@MainActor
class AppState {
    // var models: [String: StaticPlacedObject] = [:]
    var immersiveSpaceOpened: Bool { pathManager != nil }
    // private(set) weak var placementManager: PlacementManager? = nil
    private(set) weak var pathManager: PathManager? = nil

    func immersiveSpaceOpened(with pathManager: PathManager) {
        // self.placementManager = placementManager
        self.pathManager = pathManager
    }

    func didLeaveImmersiveSpace() {
        if pathManager != nil {
            arkitSession.stop()
        }
        // placementManager = nil
        pathManager = nil
    }

    // MARK: - ARKit state

    var arkitSession = ARKitSession()
    var providersStoppedWithError = false
    var worldSensingAuthorizationStatus = ARKitSession.AuthorizationStatus.notDetermined
    
    var allRequiredAuthorizationsAreGranted: Bool {
        worldSensingAuthorizationStatus == .allowed
    }

    var allRequiredProvidersAreSupported: Bool {
        WorldTrackingProvider.isSupported && PlaneDetectionProvider.isSupported // stricter for real-world
        // WorldTrackingProvider.isSupported // debugging
    }

    var canEnterImmersiveSpace: Bool {
//        allRequiredAuthorizationsAreGranted && allRequiredProvidersAreSupported
        #if targetEnvironment(simulator)
        return worldSensingAuthorizationStatus == .allowed
        #else
        return allRequiredAuthorizationsAreGranted && allRequiredProvidersAreSupported
        #endif
    }

    func requestWorldSensingAuthorization() async {
        // let authorizationResult = await arkitSession.requestAuthorization(for: [.worldSensing])
        // worldSensingAuthorizationStatus = authorizationResult[.worldSensing]!
        #if targetEnvironment(simulator)
            print("Running in Simulator - Bypassing real auth request")
            worldSensingAuthorizationStatus = .allowed
        #else
            let authorizationResult = await arkitSession.requestAuthorization(for: [.worldSensing])
            worldSensingAuthorizationStatus = authorizationResult[.worldSensing] ?? .denied
        #endif
    }
    
    func queryWorldSensingAuthorization() async {
        let authorizationResult = await arkitSession.queryAuthorization(for: [.worldSensing])
        worldSensingAuthorizationStatus = authorizationResult[.worldSensing]!
    }

    func monitorSessionEvents() async {
        for await event in arkitSession.events {
            switch event {
            case .dataProviderStateChanged(_, let newState, let error):
                switch newState {
                case .initialized:
                    break
                case .running:
                    break
                case .paused:
                    break
                case .stopped:
                    if let error {
                        print("An error occurred: \(error)")
                        providersStoppedWithError = true
                    }
                @unknown default:
                    break
                }
            case .authorizationChanged(let type, let status):
                print("Authorization type \(type) changed to \(status)")
                if type == .worldSensing {
                    worldSensingAuthorizationStatus = status
                }
            default:
                print("An unknown event occured \(event)")
            }
        }
    }

    // MARK: - Xcode Previews

    // fileprivate var previewPlacementManager: PlacementManager? = nil
    
    @MainActor
    static func previewAppState() -> AppState {
        let state = AppState()
        
        // If you need modelDescriptors for previews, you can stub one
        
        return state
    }

}
