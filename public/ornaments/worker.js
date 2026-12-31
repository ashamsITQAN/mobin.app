// Lays a page's border at the size asked for, away from the page's own thread: it takes up to a second on a phone.
import { markup } from "./frame.js";
onmessage = (e) => { const { id, slices, pieces, w, h } = e.data; try { postMessage({ id, svg: markup(slices, pieces, { width: w, height: h }) }); } catch (x) { postMessage({ id, error: String(x) }); } };
