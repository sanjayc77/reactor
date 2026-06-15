import fs from 'fs';
import path from 'path';
import Module from 'module';

// 1. Setup Module Interception Mocks before importing TSX files
import mockReact from '../lib/mock-react';
import mockJsx from '../lib/mock-jsx';
import mockMotion, { activeAnimations } from '../lib/mock-motion';

const originalRequire = (Module.prototype as any).require;
(Module.prototype as any).require = function (id: string) {
  if (id === 'react') return mockReact;
  if (id === 'react/jsx-runtime') return mockJsx;
  if (id === 'motion/react') return mockMotion;
  return originalRequire.apply(this, arguments);
};

// Define React globally for classic React.createElement compilation
(global as any).React = mockReact;

// 2. Setup Asynchronous Fake Timers
const timers: { cb: () => void; delay: number }[] = [];
const originalSetTimeout = global.setTimeout;
const originalMathRandom = Math.random;

(global as any).setTimeout = (cb: () => void, delay: number) => {
  timers.push({ cb, delay });
  return {} as any;
};

// Force deterministic behavior
Math.random = () => 1.0;

async function captureAsyncAnimations(startFn: () => any) {
  timers.length = 0;
  activeAnimations.length = 0;

  try {
    startFn();
  } catch (err) {
    console.error('Error executing startAnimation synchronously:', err);
  }

  // Yield to allow microtasks/promises to process initial sync animations
  await new Promise((resolve) => setImmediate(resolve));

  let elapsed = 0;
  const maxTime = 3000; // Cap at 3 seconds of virtual time
  const stepLimit = 30; // Limit steps to prevent infinite loops
  let steps = 0;

  while (timers.length > 0 && elapsed < maxTime && steps < stepLimit) {
    timers.sort((a, b) => a.delay - b.delay);
    const next = timers.shift()!;

    elapsed += next.delay;
    for (const t of timers) {
      t.delay -= next.delay;
    }

    try {
      next.cb();
    } catch (err) {
      console.error('Error running virtual timer callback:', err);
    }

    // Yield to let asynchronous promise chain resolve
    await new Promise((resolve) => setImmediate(resolve));
    steps++;
  }
}

// 3. Helper to locate the <svg> node in the returned JSX tree
function findSvgNode(node: any): any {
  if (!node) return null;
  if (node.type === 'svg') return node;
  if (node.children) {
    for (const child of node.children) {
      const found = findSvgNode(child);
      if (found) return found;
    }
  }
  return null;
}

// 4. Helper to find elements by selector (class name, prefix class, or tags)
function findElementsBySelector(node: any, selector: string): any[] {
  const results: any[] = [];

  function walk(n: any) {
    if (!n) return;

    let isMatch = false;
    if (selector.startsWith('.')) {
      const className = selector.slice(1);
      if (n.className && n.className.split(/\s+/).includes(className)) {
        isMatch = true;
      }
    } else if (selector === 'svg' || selector === 'root') {
      if (n.type === 'svg') isMatch = true;
    } else if (selector.startsWith("[class^='") && selector.endsWith("']")) {
      const prefix = selector.slice(9, -2);
      if (n.className && n.className.startsWith(prefix)) {
        isMatch = true;
      }
    } else {
      if (n.type === selector) isMatch = true;
    }

    if (isMatch) {
      results.push(n);
    }

    if (n.children) {
      n.children.forEach(walk);
    }
  }

  walk(node);
  return results;
}

// Helper to assign stable, unique IDs to every vector element in order
function assignUniqueIds(node: any) {
  const counts: Record<string, number> = {};

  function walk(n: any) {
    if (!n) return;
    // We only assign IDs to visual vector elements, skipping utility nodes
    if (n.type !== 'div' && n.type !== 'title' && n.type !== 'svg') {
      const type = n.type;
      counts[type] = (counts[type] || 0) + 1;
      n.id = `${type}_${counts[type] - 1}`;
    }

    if (n.children) {
      n.children.forEach(walk);
    }
  }

  walk(node);
}

// 5. Serialize elements to clean JSON structure
function serializeElement(node: any): any {
  if (!node) return null;

  // Skip visual-only utility wrapper tags that don't produce vector shapes
  if (node.type === 'div' || node.type === 'title') return null;

  const serialized: any = {
    id: node.id,
    type: node.type,
  };

  if (node.className) {
    serialized.className = node.className;
  }

  // Extract transform origins
  const origin = node.style?.transformOrigin || node.props?.style?.transformOrigin || node.props?.transformOrigin;
  if (origin) {
    serialized.transformOrigin = origin;
  }

  const originX = node.props?.originX || node.props?.style?.originX;
  const originY = node.props?.originY || node.props?.style?.originY;
  if (originX !== undefined || originY !== undefined) {
    serialized.originX = originX;
    serialized.originY = originY;
  }

  // Normalize shape geometries to standard SVG properties or paths
  if (node.type === 'path') {
    serialized.d = node.props?.d;
  } else if (node.type === 'circle') {
    serialized.cx = node.props?.cx;
    serialized.cy = node.props?.cy;
    serialized.r = node.props?.r;
  } else if (node.type === 'rect') {
    serialized.x = node.props?.x;
    serialized.y = node.props?.y;
    serialized.width = node.props?.width;
    serialized.height = node.props?.height;
    if (node.props?.rx) serialized.rx = node.props?.rx;
    if (node.props?.ry) serialized.ry = node.props?.ry;
  } else if (node.type === 'line') {
    serialized.type = 'path';
    serialized.d = `M ${node.props?.x1 ?? 0} ${node.props?.y1 ?? 0} L ${node.props?.x2 ?? 0} ${node.props?.y2 ?? 0}`;
  } else if (node.type === 'polyline' || node.type === 'polygon') {
    const pointsStr = node.props?.points || '';
    const coords = pointsStr.trim().split(/\s+|,+/).map(Number).filter((n: any) => !isNaN(n));
    if (coords.length >= 2) {
      let d = `M ${coords[0]} ${coords[1]}`;
      for (let k = 2; k < coords.length; k += 2) {
        d += ` L ${coords[k]} ${coords[k + 1]}`;
      }
      if (node.type === 'polygon') {
        d += ' Z';
      }
      serialized.type = 'path';
      serialized.d = d;
    }
  }

  if (node.children && node.children.length > 0) {
    serialized.children = node.children.map(serializeElement).filter(Boolean);
  }

  return serialized;
}

// 6. Resolve captured animation records to clean target steps
function resolveAnimationRecords(svgNode: any, records: any[]): any[] {
  const resolvedAnims: any[] = [];

  for (const record of records) {
    const { selector, values, options } = record;
    const selectors = typeof selector === 'string' ? selector.split(/\s*,\s*/) : [selector];

    for (const sel of selectors) {
      const matchedElements = findElementsBySelector(svgNode, sel);

      matchedElements.forEach((el, index) => {
        let delay = options?.delay;
        if (typeof delay === 'function') {
          delay = delay(index);
        }
        const delayMs = typeof delay === 'number' ? Math.round(delay * 1000) : undefined;
        const durationMs = typeof options?.duration === 'number'
          ? Math.round(options.duration * 1000)
          : undefined;

        const repeat = options?.repeat === Infinity ? 'Infinity' : options?.repeat;
        const repeatDelayMs = typeof options?.repeatDelay === 'number'
          ? Math.round(options.repeatDelay * 1000)
          : undefined;

        const ease = options?.ease;
        const type = options?.type;
        const stiffness = options?.stiffness;
        const damping = options?.damping;

        resolvedAnims.push({
          target: el.id,
          properties: values,
          transition: {
            duration: durationMs,
            delay: delayMs,
            repeat,
            repeatDelay: repeatDelayMs,
            ease,
            type,
            stiffness,
            damping,
          },
        });
      });
    }
  }

  return resolvedAnims;
}

// Helper to identify and collapse repeating animation step sequences (e.g. from while loops)
function deduplicateSteps(steps: any[]): { steps: any[]; loop: boolean } {
  if (steps.length <= 1) return { steps, loop: false };

  const first = JSON.stringify(steps[0]);
  let allIdentical = true;
  for (let i = 1; i < steps.length; i++) {
    if (JSON.stringify(steps[i]) !== first) {
      allIdentical = false;
      break;
    }
  }

  if (allIdentical) {
    const collapsed = {
      ...steps[0],
      transition: {
        ...steps[0].transition,
        repeat: 'Infinity',
      },
    };
    return { steps: [collapsed], loop: true };
  }

  // Detect repeating pattern loops (e.g. [A, B, A, B, A, B])
  for (let len = 1; len <= Math.floor(steps.length / 2); len++) {
    if (steps.length % len !== 0) continue;

    let isPattern = true;
    for (let i = len; i < steps.length; i++) {
      if (JSON.stringify(steps[i]) !== JSON.stringify(steps[i % len])) {
        isPattern = false;
        break;
      }
    }

    if (isPattern) {
      const pattern = steps.slice(0, len).map((step) => ({
        ...step,
        transition: {
          ...step.transition,
          repeat: 'Infinity',
        },
      }));
      return { steps: pattern, loop: true };
    }
  }

  return { steps, loop: false };
}

// 7. CLI Entry point
async function main() {
  const args = process.argv.slice(2);
  let inputPath = '';
  let outputPath = '';

  for (let i = 0; i < args.length; i++) {
    if (args[i] === '--input' || args[i] === '-i') {
      inputPath = args[++i];
    } else if (args[i] === '--output' || args[i] === '-o') {
      outputPath = args[++i];
    }
  }

  if (!inputPath || !outputPath) {
    console.error('Usage: npx tsx bin/transpile.ts --input <file.tsx> --output <file.json>');
    process.exit(1);
  }

  const absoluteInput = path.resolve(inputPath);
  const absoluteOutput = path.resolve(outputPath);

  if (!fs.existsSync(absoluteInput)) {
    console.error(`Input file not found: ${absoluteInput}`);
    process.exit(1);
  }

  // Load the TSX component
  const mod = require(absoluteInput);
  const Component = mod.default || mod;

  let renderFn = Component;
  if (Component && Component.$$typeof === Symbol.for('react.forward_ref')) {
    renderFn = Component.render;
  }

  if (typeof renderFn !== 'function') {
    console.error(`Invalid export in ${absoluteInput}: Expected a React functional component.`);
    process.exit(1);
  }

  // Render element tree
  const ref = { current: null as any };
  const rawTree = renderFn({ size: 24, color: 'currentColor', strokeWidth: 2 }, ref);
  const svgNode = findSvgNode(rawTree);

  if (!svgNode) {
    console.error(`No <svg> node found in element tree of ${absoluteInput}`);
    process.exit(1);
  }

  // Assign stable unique IDs to the elements before serialization or animation mapping
  assignUniqueIds(svgNode);

  const name = path.basename(inputPath, '.tsx').replace(/-icon$/, '');
  const viewBox = svgNode.props?.viewBox || '0 0 24 24';

  // Map elements
  const elements = svgNode.children.map(serializeElement).filter(Boolean);

  // Capture animations if ref handle is set
  let startSteps: any[] = [];
  let stopSteps: any[] = [];

  if (ref.current) {
    const handle = ref.current;
    
    // 1. Capture hover start
    const startAction = handle.startAnimation || handle.start;
    if (typeof startAction === 'function') {
      await captureAsyncAnimations(() => startAction());
      startSteps = resolveAnimationRecords(svgNode, activeAnimations);
    }

    // 2. Capture hover stop
    const stopAction = handle.stopAnimation || handle.stop;
    if (typeof stopAction === 'function') {
      activeAnimations.length = 0;
      try {
        stopAction();
      } catch (err) {
        console.error('Error running stopAnimation:', err);
      }
      stopSteps = resolveAnimationRecords(svgNode, activeAnimations);
    }
  }

  // Deduplicate steps from loops (e.g. while loops)
  const { steps: finalStartSteps } = deduplicateSteps(startSteps);
  const { steps: finalStopSteps } = deduplicateSteps(stopSteps);

  const specJSON = {
    name,
    viewBox,
    elements,
    animations: {
      start: finalStartSteps,
      stop: finalStopSteps,
    },
  };

  // Ensure output directory exists
  fs.mkdirSync(path.dirname(absoluteOutput), { recursive: true });
  fs.writeFileSync(absoluteOutput, JSON.stringify(specJSON, null, 2), 'utf-8');
  console.log(`Successfully compiled: ${inputPath} -> ${outputPath}`);
}

main().catch((err) => {
  console.error('Fatal compilation error:', err);
  process.exit(1);
});
