const fields=['documentPages','documentHtml','documentManualBreaks','style','name','instructions','meals','calories'];
export function layoutSnapshot(plan){return structuredClone(Object.fromEntries(fields.filter(k=>plan[k]!==undefined).map(k=>[k,plan[k]])));}
export class LayoutHistory{
 constructor(){this.past=[];this.future=[];}
 record(state){if(JSON.stringify(this.past.at(-1))===JSON.stringify(state))return;this.past.push(structuredClone(state));this.future=[];while(this.past.length>24||this.past.reduce((n,s)=>n+JSON.stringify(s).length,0)>8000000)this.past.shift();}
 undo(current){if(!this.past.length)return null;this.future.push(structuredClone(current));return this.past.pop();}
 redo(current){if(!this.future.length)return null;this.past.push(structuredClone(current));return this.future.pop();}
}
export function duplicateBlock(node){const copy=node.cloneNode(true);for(const tool of copy.querySelectorAll('[data-template-controls]'))tool.remove();for(const slot of [copy,...copy.querySelectorAll('[data-image-slot]')])if(slot.hasAttribute('data-image-slot'))slot.dataset.imageSlot='image-'+crypto.randomUUID();copy.removeAttribute('data-editor-selected');return copy;}
export function moveBlock(node,direction){const sibling=direction==='up'?node.previousElementSibling:node.nextElementSibling;if(!sibling)return false;if(direction==='up')sibling.before(node);else sibling.after(node);return true;}
