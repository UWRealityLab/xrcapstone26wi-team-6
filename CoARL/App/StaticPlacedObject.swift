/*
See the LICENSE.txt file for this sample’s licensing information.

Abstract:
The objects a user can place in the immersive space.
*/

import Foundation
@preconcurrency import RealityKit
import UIKit
import ARKit

private enum PreviewMaterials {
    static let active = UnlitMaterial(color: .gray.withAlphaComponent(0.5))
    static let inactive = UnlitMaterial(color: .gray.withAlphaComponent(0.1))
}

@MainActor
class StaticPlacedObject: Entity {
    let descriptor: ModelDescriptor
    let renderContent: Entity
    
    /// Origin for any UI that may be added in the future (info popups, buttons, etc.)
    let uiOrigin = Entity()

    init(descriptor: ModelDescriptor, renderContentToClone: Entity) {
        self.descriptor = descriptor
        self.renderContent = renderContentToClone.clone(recursive: true)
        super.init()
        name = renderContent.name
        
        // Apply the render content’s scale to the parent entity
        scale = renderContent.scale
        renderContent.scale = .one
        
        // Static physics body (completely immovable)
        let physicsMaterial = PhysicsMaterialResource.generate(restitution: 0.0)
        let bounds = renderContent.visualBounds(relativeTo: nil)
        let physicsBodyComponent = PhysicsBodyComponent(
            shapes: [ShapeResource.generateBox(size: bounds.extents)],
            mass: 0.0,
            material: physicsMaterial,
            mode: .static
        )
        components.set(physicsBodyComponent)
        
        // Optional collision shape for placement queries
        components.set(
            CollisionComponent(
                shapes: [ShapeResource.generateBox(size: bounds.extents)],
                isStatic: true,
                filter: CollisionFilter(group: PlaneAnchor.horizontalCollisionGroup, mask: .all)
            )
        )
        
        // Enable system eye-tracking hover highlight
        components.set(InputTargetComponent())
        components.set(HoverEffectComponent())
        components.set(CoralComponent())
        
        if (!renderContent.availableAnimations.isEmpty) {
            let swim_anim = renderContent.playAnimation(renderContent.availableAnimations[0].repeat())
            swim_anim.speed = 1.0 // play around with this!
        }

        // Add render content and UI origin
        addChild(renderContent)
        addChild(uiOrigin)
        
        // Position UI origin above the object (center-top)
        let verticalOffset = -bounds.min.y
        renderContent.position.y = verticalOffset
    }
    
    required init() { fatalError("`init` is unimplemented.") }
}
