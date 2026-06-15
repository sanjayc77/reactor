export interface ElementNode {
  type: string;
  className?: string;
  style?: any;
  props: Record<string, any>;
  children: ElementNode[];
}

function createNode(type: any, props: any): ElementNode {
  const resolvedType = typeof type === 'string' ? type : (type?.name || 'unknown');
  const { children, className, style, ...otherProps } = props || {};

  const childList: ElementNode[] = [];
  if (children) {
    const flatten = (item: any) => {
      if (Array.isArray(item)) {
        item.forEach(flatten);
      } else if (item && typeof item === 'object' && item.type) {
        childList.push(item);
      }
    };
    flatten(children);
  }

  return {
    type: resolvedType,
    className,
    style,
    props: otherProps,
    children: childList,
  };
}

const mockJsx = {
  jsx: createNode,
  jsxs: createNode,
  jsxDEV: createNode,
};

export default mockJsx;
