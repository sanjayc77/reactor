import fs from 'fs';
import path from 'path';
import Module from 'module';

// 1. Setup Module Interception Mocks before importing TSX files
import mockReact from '../lib/mock-react';
import mockJsx from '../lib/mock-jsx';
import mockMotion, { activeAnimations, resetVirtualTime, advanceVirtualTime } from '../lib/mock-motion';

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
  resetVirtualTime();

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
    advanceVirtualTime(next.delay);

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

const originalIdToStableId = new Map<string, string>();

// Helper to assign stable, unique IDs to every vector element in order
function assignUniqueIds(node: any) {
  const counts: Record<string, number> = {};

  function walk(n: any) {
    if (!n) return;
    // We only assign IDs to visual vector elements, skipping utility nodes
    if (n.type !== 'div' && n.type !== 'title' && n.type !== 'svg') {
      const type = n.type;
      counts[type] = (counts[type] || 0) + 1;
      const stableId = `${type}_${counts[type] - 1}`;
      
      const originalId = n.props?.id || n.id;
      if (originalId) {
        originalIdToStableId.set(originalId, stableId);
      }
      
      n.id = stableId;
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

  if (node.props?.stroke) {
    serialized.stroke = node.props.stroke;
  }
  if (node.props?.fill) {
    serialized.fill = node.props.fill;
  }
  if (node.props?.strokeWidth !== undefined) {
    serialized.strokeWidth = Number(node.props.strokeWidth);
  } else if (node.props?.style?.strokeWidth !== undefined) {
    serialized.strokeWidth = Number(node.props.style.strokeWidth);
  }


  if (node.props?.clipPath) {
    const match = node.props.clipPath.match(/url\(#([^)]+)\)/);
    if (match) {
      const origId = match[1];
      const stableId = originalIdToStableId.get(origId);
      if (stableId) {
        serialized.clipPath = stableId;
      }
    }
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
        const launchTimeMs = options?._launchTimeMs || 0;
        const delayMs = launchTimeMs + (typeof delay === 'number' ? Math.round(delay * 1000) : 0);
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

// 7. Math & Timeline Solver for Parity Baselines
const defaultProps: Record<string, number> = {
  x: 0,
  y: 0,
  z: 0,
  scale: 1,
  scaleX: 1,
  scaleY: 1,
  rotate: 0,
  rotateX: 0,
  rotateY: 0,
  rotateZ: 0,
  opacity: 1,
  width: 0,
  height: 0,
  pathLength: 1
};

function solveEasing(ease: any, t: number): number {
  if (t <= 0) return 0;
  if (t >= 1) return 1;

  if (typeof ease === 'string') {
    if (ease === 'linear') return t;
    if (ease === 'easeIn') return t * t * t;
    if (ease === 'easeOut') {
      const t1 = t - 1;
      return t1 * t1 * t1 + 1;
    }
    if (ease === 'easeInOut') {
      let tVal = t * 2;
      if (tVal < 1) return 0.5 * tVal * tVal * tVal;
      tVal -= 2;
      return 0.5 * (tVal * tVal * tVal + 2);
    }
    if (ease === 'circIn') return 1.0 - Math.cos(t * Math.PI / 2.0);
    if (ease === 'circOut') return Math.sin(t * Math.PI / 2.0);
    if (ease === 'circInOut') return -0.5 * (Math.cos(Math.PI * t) - 1.0);
    if (ease === 'backIn' || ease === 'backOut' || ease === 'backInOut' || ease === 'anticipate') {
      const s = 1.70158;
      const t1 = t - 1.0;
      return t1 * t1 * ((s + 1.0) * t1 + s) + 1.0;
    }
  }

  if (Array.isArray(ease) && ease.length === 4) {
    const [x1, y1, x2, y2] = ease.map(Number);
    const evaluateCubic = (a: number, b: number, m: number) => {
      return 3 * a * (1 - m) * (1 - m) * m + 3 * b * (1 - m) * m * m + m * m * m;
    };
    let start = 0;
    let end = 1;
    for (let i = 0; i < 30; i++) {
      const midpoint = (start + end) / 2;
      const x = evaluateCubic(x1, x2, midpoint);
      if (Math.abs(t - x) < 1e-4) {
        return evaluateCubic(y1, y2, midpoint);
      }
      if (x < t) {
        start = midpoint;
      } else {
        end = midpoint;
      }
    }
    return evaluateCubic(y1, y2, (start + end) / 2);
  }

  const t1 = t - 1;
  return t1 * t1 * t1 + 1;
}

function solveSpring(
  dt: number,
  current: number,
  target: number,
  stiffness?: number,
  damping?: number,
  mass = 1
): number {
  if (dt <= 0) return current;

  const x = current - target;
  const v = 0;

  const k = typeof stiffness === 'number' ? stiffness : 100;
  const c = typeof damping === 'number' ? damping : 15;

  const omega0 = Math.sqrt(k / mass);
  const zeta = c / (2 * Math.sqrt(k * mass));

  if (zeta < 1.0) {
    const omegaD = omega0 * Math.sqrt(1.0 - zeta * zeta);
    const envelope = Math.exp(-zeta * omega0 * dt);

    const a = x;
    const b = (v + zeta * omega0 * x) / omegaD;

    const cosTerm = Math.cos(omegaD * dt);
    const sinTerm = Math.sin(omegaD * dt);

    const nextX = envelope * (a * cosTerm + b * sinTerm);
    return nextX + target;
  } else if (Math.abs(zeta - 1.0) < 1e-5) {
    const envelope = Math.exp(-omega0 * dt);

    const a = x;
    const b = v + omega0 * x;

    const nextX = envelope * (a + b * dt);
    return nextX + target;
  } else {
    const r1 = -omega0 * (zeta - Math.sqrt(zeta * zeta - 1.0));
    const r2 = -omega0 * (zeta + Math.sqrt(zeta * zeta - 1.0));

    const c1 = (v - r2 * x) / (r1 - r2);
    const c2 = x - c1;

    const exp1 = Math.exp(r1 * dt);
    const exp2 = Math.exp(r2 * dt);

    const nextX = c1 * exp1 + c2 * exp2;
    return nextX + target;
  }
}

function getTimelineDuration(steps: any[]): number {
  let maxDuration = 0;
  for (const step of steps) {
    const transition = step.transition || {};
    const delay = transition.delay || 0;
    const isSpring = transition.type === 'spring';
    const duration = isSpring ? 1000 : (typeof transition.duration === 'number' ? transition.duration : 300);

    const props = step.properties || {};
    let hasKeyframes = false;
    for (const [propName, propVal] of Object.entries(props)) {
      if (Array.isArray(propVal)) {
        hasKeyframes = true;
        const keyframes = propVal;
        const numKeyframes = keyframes.length;
        if (numKeyframes >= 2) {
          const times = transition.times;
          for (let k = 0; k < numKeyframes - 1; k++) {
            const startPct = times ? Number(times[k]) : k / (numKeyframes - 1);
            const endPct = times ? Number(times[k + 1]) : (k + 1) / (numKeyframes - 1);

            const stepDelay = delay + Math.round(startPct * duration);
            const stepDuration = Math.round((endPct - startPct) * duration);
            const endTime = stepDelay + stepDuration;
            if (endTime > maxDuration) {
              maxDuration = endTime;
            }
          }
        }
      }
    }
    if (!hasKeyframes) {
      const endTime = delay + duration;
      if (endTime > maxDuration) {
        maxDuration = endTime;
      }
    }
  }
  return maxDuration;
}

function evaluateTimeline(steps: any[], timeMs: number): Record<string, Record<string, number>> {
  interface ScheduledAnim {
    startVal: number | null;
    targetVal: number;
    startTimeMs: number;
    endTimeMs: number;
    transition: any;
  }

  const keyAnimations: Record<string, Record<string, ScheduledAnim[]>> = {};

  for (const step of steps) {
    const target = step.target || 'root';
    const props = step.properties || {};
    const transition = step.transition || {};
    const delay = transition.delay || 0;
    const isSpring = transition.type === 'spring';
    const duration = isSpring ? 1000 : (typeof transition.duration === 'number' ? transition.duration : 300);

    for (const [propName, propVal] of Object.entries(props)) {
      if (!defaultProps.hasOwnProperty(propName)) continue;

      if (Array.isArray(propVal)) {
        const keyframes = propVal;
        const numKeyframes = keyframes.length;
        if (numKeyframes >= 2) {
          const times = transition.times;
          const easeVal = transition.ease;

          for (let k = 0; k < numKeyframes - 1; k++) {
            const startPct = times ? Number(times[k]) : k / (numKeyframes - 1);
            const endPct = times ? Number(times[k + 1]) : (k + 1) / (numKeyframes - 1);

            const stepDelay = delay + Math.round(startPct * duration);
            const stepDuration = Math.round((endPct - startPct) * duration);

            let stepEase = easeVal;
            if (Array.isArray(easeVal)) {
              if (Array.isArray(easeVal[0])) {
                stepEase = easeVal[k];
              } else {
                stepEase = easeVal;
              }
            }

            if (!keyAnimations[target]) keyAnimations[target] = {};
            if (!keyAnimations[target][propName]) keyAnimations[target][propName] = [];

            keyAnimations[target][propName].push({
              startVal: Number(keyframes[k]),
              targetVal: Number(keyframes[k + 1]),
              startTimeMs: stepDelay,
              endTimeMs: stepDelay + stepDuration,
              transition: { ...transition, ease: stepEase }
            });
          }
        }
      } else {
        if (typeof propVal !== 'number') continue;

        if (!keyAnimations[target]) keyAnimations[target] = {};
        if (!keyAnimations[target][propName]) keyAnimations[target][propName] = [];

        keyAnimations[target][propName].push({
          startVal: null,
          targetVal: propVal,
          startTimeMs: delay,
          endTimeMs: delay + duration,
          transition: transition
        });
      }
    }
  }

  const result: Record<string, Record<string, number>> = {};

  for (const [target, propAnims] of Object.entries(keyAnimations)) {
    result[target] = {};
    for (const [propName, anims] of Object.entries(propAnims)) {
      anims.sort((a, b) => a.startTimeMs - b.startTimeMs);

      let lastVal = defaultProps[propName] !== undefined ? defaultProps[propName] : 0;
      for (const anim of anims) {
        if (anim.startVal === null) {
          anim.startVal = lastVal;
        }
        lastVal = anim.targetVal;
      }

      let activeAnim: ScheduledAnim | null = null;
      for (const anim of anims) {
        if (timeMs >= anim.startTimeMs) {
          activeAnim = anim;
        }
      }

      let solvedVal = defaultProps[propName] !== undefined ? defaultProps[propName] : 0;
      if (activeAnim) {
        if (timeMs >= activeAnim.endTimeMs) {
          solvedVal = activeAnim.targetVal;
        } else {
          const startVal = activeAnim.startVal!;
          const targetVal = activeAnim.targetVal;
          const startTimeMs = activeAnim.startTimeMs;
          const endTimeMs = activeAnim.endTimeMs;
          const isSpring = activeAnim.transition?.type === 'spring';

          if (isSpring) {
            const dtSec = (timeMs - startTimeMs) / 1000;
            solvedVal = solveSpring(
              dtSec,
              startVal,
              targetVal,
              activeAnim.transition?.stiffness,
              activeAnim.transition?.damping
            );
          } else {
            const progress = (timeMs - startTimeMs) / (endTimeMs - startTimeMs);
            const solvedT = solveEasing(activeAnim.transition?.ease, progress);
            solvedVal = startVal + (targetVal - startVal) * solvedT;
          }
        }
      } else if (anims.length > 0) {
        solvedVal = anims[0].startVal !== null ? anims[0].startVal : solvedVal;
      }
      result[target][propName] = solvedVal;
    }
  }

  return result;
}

// 8. CLI Entry point
async function main() {
  originalIdToStableId.clear();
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

  const ref = { current: null as any };
  const rawTree = renderFn({ size: 24, color: 'currentColor', strokeWidth: 2 }, ref);
  const svgNode = findSvgNode(rawTree);

  if (!svgNode) {
    console.error(`No <svg> node found in element tree of ${absoluteInput}`);
    process.exit(1);
  }

  assignUniqueIds(svgNode);

  const name = path.basename(inputPath, '.tsx').replace(/-icon$/, '');
  const viewBox = svgNode.props?.viewBox || '0 0 24 24';

  const elements = svgNode.children.map(serializeElement).filter(Boolean);

  let startSteps: any[] = [];
  let stopSteps: any[] = [];

  if (ref.current) {
    const handle = ref.current;
    
    const startAction = handle.startAnimation || handle.start;
    if (typeof startAction === 'function') {
      await captureAsyncAnimations(() => startAction());
      startSteps = resolveAnimationRecords(svgNode, activeAnimations);
    }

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

  const { steps: finalStartSteps } = deduplicateSteps(startSteps);
  const { steps: finalStopSteps } = deduplicateSteps(stopSteps);

  const startDuration = getTimelineDuration(finalStartSteps);
  const stopDuration = getTimelineDuration(finalStopSteps);

  const baselines = {
    start: {
      "0.0": evaluateTimeline(finalStartSteps, 0),
      "0.5": evaluateTimeline(finalStartSteps, Math.round(startDuration * 0.5)),
      "1.0": evaluateTimeline(finalStartSteps, startDuration),
    },
    stop: {
      "0.0": evaluateTimeline(finalStopSteps, 0),
      "0.5": evaluateTimeline(finalStopSteps, Math.round(stopDuration * 0.5)),
      "1.0": evaluateTimeline(finalStopSteps, stopDuration),
    }
  };

  const specJSON = {
    name,
    viewBox,
    elements,
    animations: {
      start: finalStartSteps,
      stop: finalStopSteps,
    },
    baselines
  };

  fs.mkdirSync(path.dirname(absoluteOutput), { recursive: true });
  fs.writeFileSync(absoluteOutput, JSON.stringify(specJSON, null, 2), 'utf-8');
  console.log(`Successfully compiled: ${inputPath} -> ${outputPath}`);
}

main().catch((err) => {
  console.error('Fatal compilation error:', err);
  process.exit(1);
});
