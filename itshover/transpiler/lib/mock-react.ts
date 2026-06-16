import mockJsx from './mock-jsx';

let idCounter = 0;

const mockReact = {
  createElement(type: any, props: any, ...children: any[]) {
    const normalizedProps = {
      ...props,
      children: children.length > 1 ? children : children[0],
    };
    return mockJsx.jsx(type, normalizedProps);
  },
  forwardRef(render: any) {
    return {
      $$typeof: Symbol.for('react.forward_ref'),
      render,
    };
  },
  useCallback(fn: any) {
    return fn;
  },
  useRef(initialValue: any) {
    return { current: initialValue };
  },
  useMemo(fn: any) {
    return fn();
  },
  useState(initialState: any) {
    const val = typeof initialState === 'function' ? (initialState as any)() : initialState;
    return [val, () => {}];
  },
  useEffect() {},
  useLayoutEffect() {},
  useImperativeHandle(ref: any, init: any) {
    if (ref) {
      ref.current = init();
    }
  },
  createContext() {
    return {
      Provider: ({ children }: any) => children,
    };
  },
  useContext() {
    return {};
  },
  useId() {
    return `use-id-${idCounter++}`;
  },
  Component: class {},
};

export default mockReact;
