# Step 5: Implement pathUpdate

## Goal

This is where it all comes together. We'll implement the `pathUpdate(deltaTime:)` method that runs every frame to move each fish along its Catmull-Rom spline, smoothly transitioning between segments and generating new waypoints as needed.

## What to change

Replace the empty `pathUpdate` method in `PathManager.swift` with:

```swift
func pathUpdate(deltaTime: Float) {
    for object in pathObjects {
        guard object.waypoints.count >= 4 else { continue }

        // Ease speed toward maxSpeed
        object.speed += (object.pathDescriptor.maxSpeed - object.speed) * 3.0 * deltaTime

        // Estimate segment length to advance t at roughly constant world-space speed
        let segmentLength = simd_length(object.waypoints[2] - object.waypoints[1])
        guard segmentLength > 0.001 else {
            // Degenerate segment — skip forward
            object.waypoints.removeFirst()
            if let newPoint = randomPointInRoom() {
                object.waypoints.append(newPoint)
            }
            object.t = 0
            continue
        }

        object.t += (object.speed * deltaTime) / segmentLength

        // Advance through segments as needed
        while object.t >= 1.0 {
            object.t -= 1.0
            object.waypoints.removeFirst()
            if let newPoint = randomPointInRoom() {
                object.waypoints.append(newPoint)
            }
            if object.waypoints.count < 4 { break }
        }
        guard object.waypoints.count >= 4 else { continue }

        let p0 = object.waypoints[0]
        let p1 = object.waypoints[1]
        let p2 = object.waypoints[2]
        let p3 = object.waypoints[3]

        // Position from spline
        object.renderContent.position = catmullRom(p0: p0, p1: p1, p2: p2, p3: p3, t: object.t)

        // Orientation from spline tangent
        let tangent = catmullRomTangent(p0: p0, p1: p1, p2: p2, p3: p3, t: object.t)
        let tangentLen = simd_length(tangent)
        if tangentLen > 0.001 {
            let dir = tangent / tangentLen
            let targetRotation = simd_quatf(from: [0, 0, 1], to: dir)
            object.renderContent.orientation = simd_slerp(
                object.renderContent.orientation, targetRotation,
                min(8.0 * deltaTime, 1.0))
        }
    }
}
```

## Explanation

### Step-by-step walkthrough

#### 1. Speed easing
```swift
object.speed += (object.pathDescriptor.maxSpeed - object.speed) * 3.0 * deltaTime
```
Instead of jumping to full speed instantly, the fish accelerates smoothly. This formula is exponential easing — the fish gains speed quickly at first, then gradually settles at `maxSpeed`. The `3.0` factor controls how fast it ramps up.

#### 2. Advancing `t` at constant world-space speed
```swift
let segmentLength = simd_length(object.waypoints[2] - object.waypoints[1])
object.t += (object.speed * deltaTime) / segmentLength
```
The parameter `t` goes from 0 to 1 along each spline segment. If we just incremented `t` by a fixed amount, the fish would move faster on long segments and slower on short ones. Dividing by `segmentLength` normalizes the speed so the fish moves at roughly the same real-world velocity regardless of how far apart the waypoints are.

#### 3. Sliding the waypoint window
```swift
while object.t >= 1.0 {
    object.t -= 1.0
    object.waypoints.removeFirst()
    if let newPoint = randomPointInRoom() {
        object.waypoints.append(newPoint)
    }
    if object.waypoints.count < 4 { break }
}
```
When `t` reaches 1.0, the fish has arrived at `waypoints[2]`. We shift the window forward:
- Drop `waypoints[0]` (it's now behind us)
- What was `[1]` becomes `[0]`, `[2]` becomes `[1]`, `[3]` becomes `[2]`
- Append a fresh random point as the new `[3]`
- Subtract 1.0 from `t` so it continues seamlessly into the next segment

This is why the fish **never stops** — it transitions from one segment to the next without any pause or speed reset.

#### 4. Position from spline
```swift
object.renderContent.position = catmullRom(p0: p0, p1: p1, p2: p2, p3: p3, t: object.t)
```
The position is set directly from the spline evaluation. Unlike the old steering approach (where the fish moved in the direction it was facing), here the path defines the position exactly.

#### 5. Orientation from tangent with SLERP
```swift
let tangent = catmullRomTangent(...)
let dir = tangent / tangentLen
let targetRotation = simd_quatf(from: [0, 0, 1], to: dir)
object.renderContent.orientation = simd_slerp(
    object.renderContent.orientation, targetRotation,
    min(8.0 * deltaTime, 1.0))
```
The tangent tells us which direction the spline is going at the current point. We convert that direction into a quaternion rotation and use `simd_slerp` (spherical linear interpolation) to smoothly blend the fish's current orientation toward it.

The `8.0 * deltaTime` factor means the fish doesn't snap to the tangent direction instantly — it lags slightly behind, creating a natural "banking into turns" effect. At 60fps, this gives a blend factor of ~0.13 per frame, so the orientation catches up within a few frames.

### Why this approach is smooth

The magic is that the Catmull-Rom spline guarantees **C1 continuity** — both the position and its first derivative (tangent) are continuous at every waypoint boundary. This means:
- No sudden position jumps
- No sudden direction changes
- No speed resets

The fish flows naturally from one segment to the next because the math ensures the curves connect smoothly.

## Where it goes

**File:** `CoARL/App/PathManager.swift` — Replace the empty `pathUpdate(deltaTime:)` method.
