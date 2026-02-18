//
//  MovingPathObject.swift
//  CoARL
//
//  Created by catxjjin on 2/16/26.
//
import Foundation
@preconcurrency import RealityKit
import UIKit
import ARKit

@MainActor
class MovingPathObject: Entity {
    // let modelDescriptor: ModelDescriptor
    var pathDescriptor: PathDescriptor
    let renderContent: Entity
    
    // Origin for any UI that may be added in the future (info popups, buttons, etc.)
    let uiOrigin = Entity()
    
    var speed: Float
    var turnSpeed: Float
    
    // TODO: Reimplement modelDescriptor
    init(pathDescriptor: PathDescriptor, renderContentToClone: Entity) {
        // self.modelDescriptor = modelDescriptor
        self.pathDescriptor = pathDescriptor
        self.renderContent = renderContentToClone.clone(recursive: true)
        self.speed = 0.0
        self.turnSpeed = pathDescriptor.minTurnSpeed
        super.init()
        name = renderContent.name
        
        // Apply the render content’s scale to the parent entity
        scale = renderContent.scale
        renderContent.scale = .one
        
        let physicsMaterial = PhysicsMaterialResource.generate(restitution: 0.0)
        let bounds = renderContent.visualBounds(relativeTo: nil)
//        let physicsBodyComponent = PhysicsBodyComponent(
//            shapes: [ShapeResource.generateBox(size: bounds.extents)],
//            mass: 0.0,
//            material: physicsMaterial,
//            mode: .static
//        )
//        components.set(physicsBodyComponent)
//

        // Optional collision shape for placement queries
        components.set(
            CollisionComponent(
                shapes: [ShapeResource.generateBox(size: bounds.extents)],
                isStatic: true,
                filter: CollisionFilter(group: PlaneAnchor.horizontalCollisionGroup, mask: .all)
            )
        )
        
        // Add render content and UI origin
        addChild(renderContent)
        addChild(uiOrigin)
        
        // Position UI origin above the object (center-top)
         let verticalOffset = -bounds.min.y
         renderContent.position.y = verticalOffset
    }
    
    required init() { fatalError("`init` is unimplemented.") }
}

