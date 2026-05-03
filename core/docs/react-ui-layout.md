# Functional React UI Layout

This document describes how to implement a high-performance, single-pass layout engine (like Flutter or Yoga) using **Functional Data Flow** in a React-like environment (`use.gpu`), without maintaining a parallel mutable "Render Object" tree.

## Overview

Traditional layout engines (Flutter, Browser) maintain a heavy, mutable tree of Layout Objects. Updates involve:
1.  **Commit**: Update properties on objects.
2.  **Mark Dirty**: Propagate flags up the tree.
3.  **Layout Pass**: Traverse down (constraints) and up (geometry).

In `use.gpu`, we achieve the same **O(n)** single-pass Layout/Paint using functional primitives:
*   **Context**: Passes Constraints **Down**.
*   **Yeet**: Passes Capabilities/Requests **Up**.
*   **Gather**: Resolves Geometry and constructs the Scene.

## Core Primitives

### 1. Context (Constraints Down)
The parent provides layout constraints (e.g., Min/Max Width) to its subtree. This is standard React Context.

```typescript
const LayoutContext = createContext<BoxConstraints>();
```

### 2. Yeet (Data Up)
Instead of returning a Visual Element directly, a child **Yeets** a "Layout Packet" up to its aggregator. This packet contains:
*   **Intrinsics**: Size, Flex Factor, etc.
*   **Visuals**: Either a static element (if size is known) or a **Lambda** (if size is negotiated).

### 3. Gather (The Aggregator)
The parent uses `gather` (Map-Reduce) to collect all Yeeted packets from its children. The `then` block of the gather function acts as the **Layout Phase**.

## The Algorithm: "The Three-Way Handshake"

### Step 1: Constraints Down (Recursion)
The parent renders its children, providing loose constraints via Context (e.g., "You can be 0 to 1000px wide").

### Step 2: Negotiation Up (Thunks)
The children execute. They look at the constraints:
*   **Case A (Independent)**: If they can determine their size immediately (e.g., fixed size), they yeet their **Size** and **Visual**.
*   **Case B (Dependent)**: If they need a specific size from the parent (e.g., `flex: 1`), they yeet a **Layout Request** containing a **Render Thunk** (`width => Element`).

### Step 3: Resolution (Construction)
The parent's `gather` function runs. It now has a list of all children's requests.
1.  **Solve**: Run the layout math (e.g., distribute free space among flex items).
2.  **Execute**: Call the Render Thunks with the final calculated sizes.
3.  **Compose**: Wrap the resulting visuals in Transform nodes (x, y) and return the final Scene.

## Examples

### 1. Simple Measure (Fixed Size)
A child that knows its own size immediately.

```typescript
// THE CHILD
const FixedBox = ({ width, height, color }) => {
  // 1. Measure self
  const size = { width, height };

  // 2. Yeet result immediately
  yeet({
    size,
    // Visual is already baked
    visual: <rect size={size} color={color} />
  });

  // 3. Render nothing in-place
  return null;
};
```

### 2. Deferred Layout (Flexbox)
A child that negotiates its size.

```typescript
// THE PROTOCOL
type LayoutRequest = {
  flexGrow: number;
  render: (size: Size) => Element; // The Thunk
};

// THE CHILD
const FlexChild = ({ grow }) => {
  return yeet({
    flexGrow: grow,
    // Defer rendering until width is assigned
    render: (assignedSize) => (
      <div size={assignedSize}>Content</div>
    )
  });
};

// THE PARENT (Layout Engine)
const FlexRow = ({ children, width }) => {
  // Pass constraints down (optional, if children need it for min-content)
  
  return gather(children, (requests: LayoutRequest[]) => {
    // --- LAYOUT PHASE ---
    
    // 1. The Math
    const totalGrow = requests.reduce((sum, r) => sum + r.flexGrow, 0);
    
    // 2. The Execution & Composition
    let x = 0;
    const scene = requests.map(req => {
      // Calculate share
      const childWidth = (req.flexGrow / totalGrow) * width;
      const childSize = { width: childWidth, height: 100 };
      
      // CALL THUNK
      const visual = req.reconcile(childSize);
      
      // Position
      const placed = <transform position={[x, 0, 0]}>{visual}</transform>;
      x += childWidth;
      
      return placed;
    });
    
    // 3. Report own size up
    yeet({
      size: { width, height: 100 },
      visual: scene
    });
    
    return null;
  });
};
```

## Summary
By using **Closures (Thunks)** as the data payload in `yeet`, we effectively embed the "Second Pass" of the layout engine inside the final construction phase of the first pass. This allows for complex, negotiated layouts like Flexbox in a purely functional, single-pass system.
