////
////  StaticAnchorManager.swift
////  CoARL
////
////  Created by anayap on 1/29/26.
////
//
//import Foundation
//import ARKit
//import RealityKit
//import QuartzCore
//import SwiftUI
//
//class StaticAnchorManager {
//    private var worldTracking: WorldTrackingProvider
//    private var anchoredObjects: [UUID: Entity] = [:]
//    private var rootEntity: Entity
//
//    init(worldTracking: WorldTrackingProvider, rootEntity: Entity) {
//        self.worldTracking = worldTracking
//        self.rootEntity = rootEntity
//    }
//
//    @MainActor
//    func attachStaticObject(_ object: Entity) async {
//        let anchor = WorldAnchor(originFromAnchorTransform: object.transformMatrix(relativeTo: nil))
//
//        do {
//            try await worldTracking.addAnchor(anchor)
//            anchoredObjects[anchor.id] = object
//            rootEntity.addChild(object)
//        } catch {
//            print("Failed to add anchor: \(error)")
//        }
//    }
//
//    @MainActor
//    func process(_ anchorUpdate: AnchorUpdate<WorldAnchor>) {
//        let anchor = anchorUpdate.anchor
//
//        switch anchorUpdate.event {
//        case .added, .updated:
//            if let object = anchoredObjects[anchor.id] {
//                let anchorTransform = Transform(matrix: anchor.originFromAnchorTransform)
//                object.position = anchorTransform.translation
//                object.orientation = anchorTransform.rotation
//                object.isEnabled = anchor.isTracked
//            }
//        case .removed:
//            anchoredObjects[anchor.id]?.removeFromParent()
//            anchoredObjects.removeValue(forKey: anchor.id)
//        }
//    }
//}
