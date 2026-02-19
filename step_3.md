# Step 3: Implement Catmull-Rom Spline Helpers

## Goal

Add two math helper functions to `PathManager` that evaluate a Catmull-Rom spline. One returns the **position** on the curve, and the other returns the **tangent** (direction) — which we'll use for the fish's orientation.

## Background: What is a Catmull-Rom spline?

A Catmull-Rom spline is a type of curve that passes smoothly **through** a set of control points. Given 4 points — `p0`, `p1`, `p2`, `p3` — the spline defines a smooth curve between `p1` and `p2`, using `p0` and `p3` to influence the curvature.

A parameter `t` from 0.0 to 1.0 controls the position along the segment:
- `t = 0.0` → position is at `p1`
- `t = 1.0` → position is at `p2`
- Values in between give smooth interpolated positions along the curve

The key advantage over straight-line interpolation is **C1 continuity**: the curve and its first derivative (tangent/velocity) are continuous at each waypoint, so the fish doesn't jerk or change direction abruptly when crossing from one segment to the next.

## What to do

Add these two functions inside the `PathManager` class:

```swift
// MARK: - Catmull-Rom Spline Helpers

/// Evaluate a Catmull-Rom spline at parameter t (0...1) between p1 and p2.
private func catmullRom(p0: SIMD3<Float>, p1: SIMD3<Float>, p2: SIMD3<Float>, p3: SIMD3<Float>, t: Float) -> SIMD3<Float> {
    let t2 = t * t
    let t3 = t2 * t
    let a = 2.0 * p1
    let b = (p2 - p0) * t
    let c0 = 2.0 * p0
    let c1 = 5.0 * p1
    let c2 = 4.0 * p2
    let c = (c0 - c1 + c2 - p3) * t2
    let d0 = 3.0 * p1
    let d1 = 3.0 * p2
    let d = (p3 - p0 + d0 - d1) * t3
    return 0.5 * (a + b + c + d)
}

/// Tangent (derivative) of the Catmull-Rom spline at parameter t.
private func catmullRomTangent(p0: SIMD3<Float>, p1: SIMD3<Float>, p2: SIMD3<Float>, p3: SIMD3<Float>, t: Float) -> SIMD3<Float> {
    let t2 = t * t
    let a = p2 - p0
    let b0 = 4.0 * p0
    let b1 = 10.0 * p1
    let b2 = 8.0 * p2
    let b3 = 2.0 * p3
    let b = (b0 - b1 + b2 - b3) * t
    let c0 = 3.0 * p0
    let c1 = 9.0 * p1
    let c2 = 9.0 * p2
    let c3 = 3.0 * p3
    let c = (c1 - c0 - c2 + c3) * t2
    return 0.5 * (a + b + c)
}
```

## Explanation

### The position formula

The Catmull-Rom spline formula is:

```
q(t) = 0.5 * ( 2*P1
              + (-P0 + P2) * t
              + (2*P0 - 5*P1 + 4*P2 - P3) * t²
              + (-P0 + 3*P1 - 3*P2 + P3) * t³ )
```

### The tangent formula

The tangent is the derivative of the position formula with respect to `t`:

```
q'(t) = 0.5 * ( (-P0 + P2)
               + (4*P0 - 10*P1 + 8*P2 - 2*P3) * t
               + (-3*P0 + 9*P1 - 9*P2 + 3*P3) * t² )
```

We use the tangent to orient the fish — it tells us which direction the fish should be facing at any point on the curve.

### Why the expressions are broken up

Swift's type checker struggles with complex `SIMD3<Float>` arithmetic in a single expression. If you write the formula as one big return statement, you'll get a compiler error: *"the compiler is unable to type-check this expression in reasonable time"*. Breaking it into intermediate `let` bindings solves this.

## Where it goes

**File:** `CoARL/App/PathManager.swift` — Add both functions inside the `PathManager` class, before `pathUpdate(deltaTime:)`.
