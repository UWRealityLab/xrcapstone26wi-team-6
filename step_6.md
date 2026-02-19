# Step 6: Add Debug Cubes for Waypoint Visualization

## Goal

Add 4 small colored cubes that visualize the spline's control points in real time. Each cube is assigned a fixed color by index — so as the waypoint window slides forward, a cube that was green (p1) becomes blue (p0), making it easy to see how the spline evolves.

## What to change

### 1. Add `debugCubes` to `MovingPathObject`

In `MovingPathObject.swift`, add a new property to store the debug cube entities:

```swift
// Debug cubes for visualizing the 4 spline control points
var debugCubes: [ModelEntity] = []
```

### 2. Create the cubes at spawn time

In `PathManager.swift`, add the following after `self.rootEntity.addChild(fish.renderContent)` inside the `case .added:` block:

```swift
// Create debug cubes for the 4 spline control points
let cubeColors: [UIColor] = [.blue, .green, .yellow, .red]
for i in 0..<4 {
    let cube = ModelEntity(
        mesh: .generateBox(size: 0.05),
        materials: [SimpleMaterial(color: cubeColors[i], isMetallic: false)]
    )
    cube.position = waypoints[i]
    self.rootEntity.addChild(cube)
    fish.debugCubes.append(cube)
}
```

### 3. Update cube positions and colors each frame

In `PathManager.swift`, add the following at the end of the `for object in pathObjects` loop in `pathUpdate`, after the orientation SLERP block:

```swift
// Update debug cube positions and colors
let cubeColors: [UIColor] = [.blue, .green, .yellow, .red]
for i in 0..<min(object.debugCubes.count, object.waypoints.count) {
    object.debugCubes[i].position = object.waypoints[i]
    object.debugCubes[i].model?.materials = [SimpleMaterial(color: cubeColors[i], isMetallic: false)]
}
```

## Explanation

### Color scheme

| Index | Color  | Role |
|-------|--------|------|
| 0     | Blue   | Previous guide point (behind the fish) |
| 1     | Green  | Current segment start (where the fish came from) |
| 2     | Yellow | Current segment end (where the fish is heading) |
| 3     | Red    | Next guide point (shapes the upcoming curve) |

### Why reassign materials every frame?

When the waypoint window slides forward (Step 5), the same `ModelEntity` cube that was at index 1 (green) is now at index 0 (blue). We reassign the material each frame so the color always reflects the current role in the spline, not which waypoint the cube was originally created for.

### Why 4 separate cubes instead of moving one?

Each cube represents a different control point. Having all 4 visible at once lets you see the full spline context — you can observe how `p0` and `p3` influence the curve shape even though the fish only travels between `p1` and `p2`.

## Where it goes

**File:** `CoARL/App/MovingPathObject.swift` — Add the `debugCubes` property.

**File:** `CoARL/App/PathManager.swift` — Add cube creation in `handleRoomUpdate` and cube updates in `pathUpdate`.
