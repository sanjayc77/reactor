export interface AnimationRecord {
  selector: any;
  values: Record<string, any>;
  options?: Record<string, any>;
}

export const activeAnimations: AnimationRecord[] = [];
export let currentVirtualTime = 0;

export function resetVirtualTime() {
  currentVirtualTime = 0;
}

export function advanceVirtualTime(amount: number) {
  currentVirtualTime += amount;
}

export function useAnimate() {
  const scope = {
    current: {
      querySelectorAll: () => [],
    },
  };

  const animate = (selector: any, values: Record<string, any>, options?: Record<string, any>) => {
    const resolvedSelector = selector === scope.current ? 'svg' : selector;

    activeAnimations.push({
      selector: resolvedSelector,
      values,
      options: {
        ...options,
        _launchTimeMs: currentVirtualTime,
      },
    });

    const duration = options?.duration ?? 0.3;
    const delay = options?.delay ?? 0.0;
    const totalTimeMs = Math.round((duration + delay) * 1000);

    return new Promise<any>((resolve) => {
      global.setTimeout(() => {
        resolve({ stop: () => {} });
      }, totalTimeMs || 1); // Minimum 1ms to yield event loop
    });
  };

  return [scope, animate];
}

export const motion = new Proxy(() => {}, {
  get(target, prop) {
    if (typeof prop === 'string') return prop;
    return undefined;
  },
  apply(target, thisArg, argumentsList) {
    return argumentsList[0];
  },
}) as any;

export const AnimatePresence = ({ children }: any) => children;

const mockMotion = {
  motion,
  useAnimate,
  AnimatePresence,
};

export default mockMotion;
