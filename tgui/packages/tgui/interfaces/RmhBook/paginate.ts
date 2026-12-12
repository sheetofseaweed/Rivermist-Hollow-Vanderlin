// RMH: splits the long text of an older book into book pages. Text is laid
// out in a hidden page built like BookPage, and every page takes as much as
// fits: whole blocks first, then words of a block that does not fit.
import {
  PAGE_FONT_SIZE,
  PAGE_LINE_HEIGHT,
  PAGE_SAFETY,
  PAGE_SIZES,
} from './BookPage';

/** Upper bound of pages, against runaway layouts. */
const MAX_PAGES = 400;

type Measure = {
  text: HTMLDivElement;
  fits: () => boolean;
  dispose: () => void;
};

/** A hidden sheet page with the reader's classes and sizes. */
function makeMeasure(): Measure {
  const size = PAGE_SIZES.sheet;
  const page = document.createElement('div');
  page.className = 'RmhPage RmhPage--sheet';
  page.setAttribute('aria-hidden', 'true');
  Object.assign(page.style, {
    position: 'fixed',
    left: '-10000px',
    top: '0',
    visibility: 'hidden',
    width: `${size.width}px`,
    height: `${size.height}px`,
  });
  const body = document.createElement('div');
  body.className = 'RmhPage__body';
  body.style.fontSize = `${PAGE_FONT_SIZE}px`;
  body.style.lineHeight = String(PAGE_LINE_HEIGHT);
  const text = document.createElement('div');
  text.className = 'RmhPage__text';
  body.appendChild(text);
  page.appendChild(body);
  document.body.appendChild(page);
  return {
    text,
    fits: () =>
      text.scrollHeight <= body.clientHeight - PAGE_SAFETY + 0.5 &&
      text.scrollWidth <= body.clientWidth + 0.5,
    dispose: () => page.remove(),
  };
}

/**
 * Puts into `parent` as much of `node` as fits and returns the rest, or null
 * if all of it fitted. `parent` is in the measured page.
 */
function fill(parent: Node, node: Node, measure: Measure): Node | null {
  parent.appendChild(node);
  if (measure.fits()) {
    return null;
  }
  parent.removeChild(node);
  if (node.nodeType === Node.TEXT_NODE) {
    const words = (node.textContent || '').split(/(\s+)/);
    // The most words that still fit, by halving.
    let low = 0;
    let high = words.length;
    const probe = document.createTextNode('');
    parent.appendChild(probe);
    while (low < high) {
      const middle = Math.ceil((low + high) / 2);
      probe.textContent = words.slice(0, middle).join('');
      if (measure.fits()) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    probe.textContent = words.slice(0, low).join('');
    if (!low) {
      parent.removeChild(probe);
    }
    const rest = words.slice(low).join('').replace(/^\s+/, '');
    return rest ? document.createTextNode(rest) : null;
  }
  if (node.nodeType !== Node.ELEMENT_NODE || !node.childNodes.length) {
    return node; // An image, a rule or a break: it goes whole to the next page.
  }
  // Split the element: the head keeps what fits, the tail the rest.
  const head = node.cloneNode(false);
  const tail = node.cloneNode(false);
  parent.appendChild(head);
  const children = Array.from(node.childNodes);
  let index = 0;
  // A child that was cut in two: part of it is on this page already.
  let cut = false;
  for (; index < children.length; index++) {
    const rest = fill(head, children[index], measure);
    if (rest) {
      cut = rest !== children[index];
      tail.appendChild(rest);
      index++;
      break;
    }
  }
  for (; index < children.length; index++) {
    tail.appendChild(children[index]);
  }
  if (!head.childNodes.length) {
    // Nothing of it fits here; the tail holds all of its children now.
    parent.removeChild(head);
    return tail;
  }
  // The rest of a cut list item goes on without a marker of its own, and a
  // numbered list goes on counting on the next page.
  const first = tail.firstChild;
  if (cut && first instanceof HTMLLIElement) {
    first.style.listStyleType = 'none';
  }
  if (tail instanceof HTMLOListElement && head instanceof HTMLOListElement) {
    const items = head.querySelectorAll(':scope > li').length;
    tail.start = (head.start || 1) + items - (cut ? 1 : 0);
  }
  return tail.childNodes.length ? tail : null;
}

/** Page HTML of a long text, each part fitting one sheet. */
export function paginate(html: string): string[] {
  if (!html) {
    return [''];
  }
  const source = new DOMParser().parseFromString(html, 'text/html').body;
  const queue: Node[] = Array.from(source.childNodes);
  const measure = makeMeasure();
  const pages: string[] = [];
  try {
    while (queue.length && pages.length < MAX_PAGES) {
      const node = queue.shift() as Node;
      const rest = fill(measure.text, node, measure);
      if (!rest) {
        continue;
      }
      if (!measure.text.childNodes.length) {
        // Even a part of it does not fit an empty page: show it as it is.
        measure.text.appendChild(rest);
        pages.push(measure.text.innerHTML);
        measure.text.innerHTML = '';
        continue;
      }
      pages.push(measure.text.innerHTML);
      measure.text.innerHTML = '';
      queue.unshift(rest);
    }
    if (measure.text.childNodes.length || !pages.length) {
      pages.push(measure.text.innerHTML);
    }
  } finally {
    measure.dispose();
  }
  return pages;
}
