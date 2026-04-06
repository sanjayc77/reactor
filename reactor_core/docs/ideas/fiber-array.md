# Conceptualizing a Fiber Array Reconciler

*Date: April 2026*

This document captures the initial exploration of moving Reactor's reconciler from a Tree-based pointer structure to a Dual-Buffered Array (Bump Allocator) structure.

## The Premise
The current `Fiber` structure uses a traditional React-like linked tree: references to `parent`, `child`, `sibling`, and an `alternate` fiber.

**The intuition:** Replacing the tree with an array would vastly improve CPU cache locality (performance) but could suffer from frequent reallocations and `O(N)` shifts during mutations (insertions/deletions).

## The Double-Buffered Array Solution
Instead of mutating a single array in-place, the reconciler can use a "Double Buffered" (or Bump Allocator) approach:

1. **WIP Array:** An array for the current Work-In-Progress.
2. **Current Array:** The array representing the previous tree (Alternate).

**How it works:**
* We traverse the UI tree depth-first.
* Instead of inserting, we strictly **append** (bump allocate) nodes to the end of the WIP Array.
* We look up alternate/previous nodes from the Current Array.
* Structural links (`parent`, `child`, `sibling`) are replaced with integer indices (e.g., `parentIndex = 5`).
* Reordering keyed lists works naturally: we find the children out of order in the Current Array, but append them in their new correct order to the WIP Array.
* Unmounting is implicit: if a node is skipped/deleted, we simply do not append it to the WIP Array.
* At the end of the frame, `Current = WIP`.

## The Key Advantages
* **O(1) Mutations:** No shifting elements. Strict O(1) appends.
* **Cache Locality:** Contiguous memory reads and writes.
* **Minimal GC Pressure:** The arrays can be re-used frame over frame, avoiding thousands of tiny `Fiber` allocations.

## The Technical Challenges

### 1. Fixing Tree Indices
Because we allocate parents before we reconcile their children, the `childIndex` is unknown when the parent is appended. We must "back-patch" the indices. Once children are built, we update `wipArray[parentIndex].childIndex = firstChildIndex`.

### 2. Bailouts (Subtree Memoization)
When `isBailedOut = true`, the current tree avoids traversing children. With a pointer tree, we just keep the pointer. 
In a flat array, we must perform a continuous "block copy" of the subtree from the Current Array to the WIP Array. This requires knowing the `subtreeSize` of the bailed-out node. We can also use *relative* indices (e.g., `child is +1 from me`) so the block copy keeps internal links intact.

### 3. Dart Memory Layout
Dart does not have true C-style `struct` arrays. `List<Fiber>` is an array of pointers. To achieve maximum performance, we can decompose the nodes using Data-Oriented Design (DoD):
* `Int32List parentIndices`
* `Int32List siblingIndices`
* `List<Component> components`
*(A phased approach starting with a pooled `List<Fiber>` is likely step 1).*

---

## Post-Benchmark Analysis (April 2026)

After fully implementing and benchmarking the Fiber Array reconciler against the original Linked Fiber tree, the experiment was **concluded as a performance regression**. The linked-reference model remains the superior architecture for Reactor.

### Why the Array Model Failed to Outperform

1. **O(N) vs O(1) Bailouts**: This was the primary bottleneck. In a linked tree, a "Full Bailout" (memoized subtree) is an O(1) operation—the reconciler simply keeps the reference to the existing `child` fiber. In a flat array, even a bailed-out subtree must be "linearized" into the Work-In-Progress array. This requires a **block-copy** of the subtree nodes, turning an O(1) skip into an **O(N)** copy loop.

2. **The "Cache Locality" Paradox in Dart**: While contiguous arrays offer cache locality in C/C++, `List<Fiber>` in Dart is an array of **pointers** to objects scattered in the GC heap. Following an array index then dereferencing the pointer is no faster (and sometimes slower) than following a direct `fiber.child` reference.

3. **Allocation Pressure**: While pre-allocating the `_wipTree` array reduced initial growth costs, the process still requires recreating a "Current" array snapshot on every commit. The linked model is more "sparse"—it only creates new Fiber objects for the specific paths that changed, whereas the array model must fill a complete list for the entire tree every frame.

4. **Compute Overhead of "Flattening"**: Managing relative offsets, back-patching indices, and manual `_ensureCapacity` checks added significant compute cycles to every render pass. In contrast, the linked model's recursion maps naturally to the tree structure with minimal bookkeeping.

### Conclusion

The experiment proved that for a declarative UI library where partial updates and deep structural reuse are common, **Structural Stability (Links)** is more valuable than **Linearization (Arrays)**. The project has been reverted to the Linked Fiber architecture.
