import {templates} from '../core/template-library.js';
import {esc} from '../core/ui.js';
import {duplicateBlock,moveBlock} from '../core/editor-layout.js';
let selected=null;
export function clearDocumentSelection(){selected?.removeAttribute('data-editor-selected');selected=null;}
export function selectedDocumentBlock(){return selected?.isConnected?selected:null;}
export function selectDocumentBlock(target){if(!target?.closest?.('.sheet-body'))return;const node=target.closest('[data-image-slot]')||target.closest('table')||target.closest('h1,h2,h3,h4,p,ul,ol,blockquote,hr,img');if(!node||!node.closest('.sheet-body'))return;clearDocumentSelection();selected=node;node.dataset.editorSelected='true';const label=document.querySelector('#selected-block-label');if(label)label.textContent=node.hasAttribute('data-image-slot')?'Image box selected':node.tagName.toLowerCase()+' selected';}
export function editorLibrary(plan){return `<details class="template-library"><summary>Document templates <span>${esc(templates.find(t=>t.id===plan?.style?.templateId)?.name||'Choose a layout')}</span></summary><p>Choosing a template creates a new draft version. Your current document stays in plan history.</p><div class="template-grid">${templates.map(t=>`<article class="template-card" style="--template-accent:${t.accent}">${templateThumbnail(t)}<h3>${esc(t.name)}</h3><p>${esc(t.description)}</p><small>${t.pages===1?'1 starting page':t.pages+' starting pages'}</small><button type="button" class="btn secondary" data-action="editor-preview-template" data-template="${t.id}" ${plan?'':'disabled'}>Preview layout</button><button type="button" class="btn secondary" data-action="editor-choose-template" data-template="${t.id}" ${plan?'':'disabled'}>Use template</button></article>`).join('')}</div></details>`;}
export function editorTools(){return `<section class="editor-layout-tools" aria-label="Document layout tools"><span id="selected-block-label">Click a document element to select it</span><div class="editor-layout-buttons"><button type="button" class="btn secondary" draggable="true" data-document-drag-handle title="Select an element, then drag this handle to its new position">Drag selected element</button>${[['editor-add-heading','Add heading'],['editor-add-paragraph','Add text'],['editor-add-list','Add list'],['editor-insert-image','Insert image'],['editor-add-image','Add image box'],['editor-logo-to-document','Move logo into document'],['editor-add-rule','Add divider'],['editor-add-callout','Add callout'],['editor-add-checklist','Add checklist'],['editor-add-signoff','Add sign-off'],['editor-replace-image','Replace selected image'],['editor-element-layout','Size & alignment'],['editor-move-up','Move up'],['editor-move-down','Move down'],['editor-page-previous','Previous page'],['editor-page-next','Next page'],['editor-duplicate','Duplicate'],['editor-delete','Delete element'],['editor-undo','Undo change'],['editor-redo','Redo change']].map(([a,t])=>`<button type="button" class="btn secondary" data-action="${a}">${t}</button>`).join('')}</div><p>Click text to edit it directly. Use the formatting toolbar for fonts, colour, alignment, links and tables.</p></section>`;}
export function editDocumentBlock(action,root=document){const node=selectedDocumentBlock();const bodies=[...root.querySelectorAll('.sheet-body')];if(!bodies.length)throw Error('Open a document first.');
 if(action.startsWith('editor-add-')){let newNode;if(action==='editor-add-image'){newNode=document.createElement('div');newNode.className='template-image-slot';newNode.dataset.imageSlot='image-'+crypto.randomUUID();newNode.style.cssText='min-height:150px;border:1px dashed #8bad58;padding:12px;background-color:#f7faef';newNode.innerHTML='<p>Image</p>';}else if(action==='editor-add-callout'){newNode=document.createElement('blockquote');newNode.textContent='Add an important note.';}else if(action==='editor-add-checklist'){newNode=document.createElement('ul');newNode.innerHTML='<li>☐ Add a checklist item</li>';}else if(action==='editor-add-signoff'){newNode=document.createElement('p');newNode.innerHTML='<strong>Practitioner sign-off</strong><br>Prepared by: ____________________<br>Review date: ____________________';}else if(action==='editor-add-list'){newNode=document.createElement('ul');newNode.innerHTML='<li>Add a list item</li>';}else{newNode=document.createElement(action==='editor-add-heading'?'h2':action==='editor-add-rule'?'hr':'p');if(newNode.tagName!=='HR')newNode.textContent=action==='editor-add-heading'?'New heading':'Write your text here.';}if(node)node.after(newNode);else (document.activeElement?.closest?.('.sheet-body')||bodies.find(b=>{const r=b.getBoundingClientRect();return r.height>0&&r.top<window.innerHeight&&r.bottom>0;})||bodies[0]).append(newNode);selectDocumentBlock(newNode);return newNode;}
 if(!node)throw Error('Click an element in the document first.');
 if(action==='editor-page-previous'||action==='editor-page-next'){const i=bodies.indexOf(node.closest('.sheet-body')),target=bodies[i+(action==='editor-page-next'?1:-1)];if(!target)throw Error(action==='editor-page-next'?'Add another page first.':'This is already the first page.');if(action==='editor-page-next')target.prepend(node);else target.append(node);selectDocumentBlock(node);return node;}
 if(action==='editor-delete'){const body=node.closest('.sheet-body');node.remove();clearDocumentSelection();if(!body.children.length)body.innerHTML='<p><br></p>';return true;}
 if(action==='editor-duplicate'){const copy=duplicateBlock(node);node.after(copy);selectDocumentBlock(copy);return true;}
 if(action==='editor-move-up'||action==='editor-move-down')return moveBlock(node,action==='editor-move-up'?'up':'down');
 return false;
}

let dragged=null;
export function beginDocumentDrag(event){
 const logo=event.target.closest?.('.sheet-logo-button');
 if(logo){dragged=logo;}
 else if(event.target.closest?.('[data-document-drag-handle]')){dragged=selectedDocumentBlock();}
 else return false;
 if(!dragged){event.preventDefault();return false;}
 event.dataTransfer.setData('application/x-dietograms-element','move');event.dataTransfer.effectAllowed='move';return true;
}
export function finishDocumentDrag(){dragged=null;document.querySelectorAll('[data-document-drop-target]').forEach(n=>n.removeAttribute('data-document-drop-target'));}
export function moveHeaderLogo(root=document,target=null){
 const logo=root.querySelector('.sheet-logo-button img');if(!logo)throw Error('No header logo is available.');
 const body=target?.closest?.('.sheet-body')||root.querySelector('.sheet-body');if(!body)throw Error('Open a document first.');
 const wrapper=document.createElement('p');const image=logo.cloneNode(true);image.style.maxWidth='100%';wrapper.append(image);
 if(target&&target!==body)target.before(wrapper);else body.prepend(wrapper);
 selectDocumentBlock(wrapper);return wrapper;
}
export function dropDocumentBlock(event){
 const body=event.target.closest?.('.sheet-body');if(!body||!dragged)return null;
 let target=event.target.closest('[data-image-slot],table,h1,h2,h3,h4,p,ul,ol,blockquote,hr,img');if(target?.matches('img'))target=target.closest('[data-image-slot],p')||target;
 if(target&&(target===dragged||dragged.contains(target)))return null;
 const logo=dragged.matches('.sheet-logo-button');
 let moved;
 if(logo)moved=moveHeaderLogo(document,target||body);
 else {moved=dragged;if(target&&body.contains(target)){const below=event.clientY>target.getBoundingClientRect().top+target.getBoundingClientRect().height/2;if(below)target.after(moved);else target.before(moved);}else body.append(moved);selectDocumentBlock(moved);}
 finishDocumentDrag();return {node:moved,logo};
}
export function enhanceMovableLogos(root,plan){for(const logo of root.querySelectorAll('.sheet-logo-button')){logo.draggable=true;logo.title='Drag logo into the document, or click to change it';logo.hidden=plan?.style?.hideLogo===true;}}
export function applyElementLayout(node,{width=100,height=0,align='left',fit='contain',alt=''}={}){
 width=Number(width);height=Number(height);
 if(!Number.isFinite(width)||width<5||width>100||!Number.isFinite(height)||height<0||height>600||!['left','center','right'].includes(align)||!['contain','cover'].includes(fit))throw Error('Use a width from 5–100% and height from 0–600 pixels.');
 node.style.width=width+'%';node.style.maxWidth='100%';node.style.marginLeft=align==='left'?'0':'auto';node.style.marginRight=align==='right'?'0':'auto';node.style.textAlign=align;
 const images=node.matches('img')?[node]:[...node.querySelectorAll('img')];
 for(const image of images){image.style.width=image===node?width+'%':'100%';image.style.height=height?(node.hasAttribute('data-image-slot')?Math.max(24,height-60):height)+'px':'auto';image.style.maxHeight='600px';image.style.objectFit=fit;image.alt=alt||image.alt||'Document image';}
 if(node.hasAttribute('data-image-slot')){node.style.minHeight=height?height+'px':'150px';node.style.height=height?height+'px':'auto';}
 return node;
}

export function templateThumbnail(t){
 const inner=t.kind==='weekly'?'<b>WEEKLY PLAN</b><div class="mini-grid">'+Array.from({length:35},()=>'<i></i>').join('')+'</div>':t.kind==='clinical'?'<b>CLINICAL REPORT</b><div class="mini-meta"><i></i><i></i><i></i></div><i></i><i></i><hr><i></i><i></i>':t.kind==='wellness'?'<b>WELLNESS JOURNAL</b><em class="mini-photo"></em><i></i><i></i>':t.kind==='performance'?'<b>FUEL. TRAIN.<br>RECOVER.</b><div class="mini-metrics"><i></i><i></i><i></i></div><i></i><i></i>':t.kind==='custom'?'<span>Blank<br>+ Your content</span>':'<b>YOUR CUSTOMISED<br>DIET PLAN</b><em class="mini-photo"></em><i></i>';
 return `<div class="template-thumbnail mini-${t.kind}" aria-hidden="true">${inner}</div>`;
}
