import {addTableTitles} from './core/table-titles.js';
import {isInteractiveDemo} from './core/client-demo.js';
import {createDemoWebsite} from './modules/demo-website.js';
import {templates,selectedTemplate,applySelectedTemplate} from './core/template-library.js';
import {LayoutHistory,layoutSnapshot} from './core/editor-layout.js';
import {selectDocumentBlock,clearDocumentSelection,editDocumentBlock} from './modules/editor-toolkit.js';
import {beginDocumentDrag,finishDocumentDrag,dropDocumentBlock,moveHeaderLogo,enhanceMovableLogos,selectedDocumentBlock,applyElementLayout} from './modules/editor-toolkit.js';
import {createPlanPdf,downloadPlanPdf} from './modules/pdf-output.js';
import './styles/diet-plan-template.css';
import {formatTemplatePlan,enhanceTemplateImages} from './modules/template-controls.js';
import {outputDelivery,readyOutputPlan} from './core/output-delivery.js';
import {applyGoogleSignIn} from './modules/google-auth-view.js';
import {creditsView,creditSummary} from './modules/credit-view.js';
import {personalSettings,generatorNotifications,generatorAnalysis,editorPicker} from './modules/generator-tools.js';
import {generatorMonitor,generatorDashboard,assignmentForm} from './modules/generator-view.js';
import {assignGenerator} from './core/generator-monitor.js';
import {usageView,billingView,subscriptionsView} from './modules/business-view.js';
import {createBusinessController} from './modules/business-controller.js';
import {previewWorkspace} from './core/preview-data.js';
import {bounded} from './services/firestore-workspace.js';
import {initializeWorkspaceAccess} from './services/workspace-access.js';
import {canOpenRoute,canUseAction,canSubmitForm} from './core/access-policy.js';
import {workspaceChooser,teamAccess,applyAccessUI} from './modules/access-view.js';
import {initializeFirestoreWorkspace} from './services/firestore-workspace.js';
import {createWorkspaceSync} from './core/workspace-sync.js';
import {initializeFirebaseAuthentication} from './services/firebase-auth.js';
import {applyAccountSession} from './core/account-session.js';
import {validateClientRecord,validateGenerationRequest} from './core/validation.js';
import {services,connectServices,connectionStatus,canWriteWorkspace,publicError} from './services/index.js';
import {recordChange,syncClientDraft,saveCheckin,moveToTrash,restoreFromTrash,nextClientId} from './core/workspace-actions.js';
import {readLogoFile} from './core/logo-upload.js';
import {paginateDocument,addDocumentPage,capturePages} from './core/paged-editor.js';
import {newTable,activeTable,selectTableFromNode,tableProperties,applyTableProperties,syncTableHeaders} from './core/table-editor.js';
import {analysis,searchResults,certificateSummary,questionnaireForPlan} from './modules/practice-view.js';
import {createRevision} from './core/workflows.js';
import {rememberDocumentSelection,restoreDocumentSelection,applyDocumentCommand,saveDocumentToPlan,printableDocument,setDocumentTitle} from './core/document-editor.js';

import {clientIntake,validateIntake,completion,questionnaireSnapshot,updateClientFromIntake,intakeSections} from './core/intake.js';
import {intakeContext} from './modules/intake-view.js';
import {enhanceSelects,closeDropdowns} from './core/dropdowns.js';
import {cleanRichText} from './core/rich-text.js';
import {state,save,uid,now,getClient,getPlan,models} from './core/store.js';
import {esc,fruit,button,toast,download,money,logoUrl} from './core/ui.js';
import * as views from './modules/views.js';
const app=document.querySelector('#app'),overlay=document.querySelector('#overlay');
const ui={route:'dashboard',clientTab:'Overview',createStep:undefined,createDraft:{},editorTab:'Design',authChecking:true};
let modalName='',tourIndex=0,previousFocus;
let searchIndex=-1,certificateRead,tableTarget,tableColumn=0,pageTimer;
let authService,repositoryPromise,sync,accountEpoch=0,currentAccount,saveTimer;
const editorHistories=new Map();let lastTypingSnapshot=0;
function editorHistory(plan){const key=(state.userId||state.previewActorId||'preview')+':'+plan.id;let h=editorHistories.get(key);if(!h){h=new LayoutHistory();editorHistories.set(key,h);}return h;}
function resetEditorHistory(){editorHistories.clear();clearDocumentSelection();lastTypingSnapshot=0;}
async function handleEditorTool(action,el){
 if(!action.startsWith('editor-'))return false;
 const plan=getPlan(ui.planId);if(!plan){toast('Select a plan first.');return true;}
 if(!state.preview&&!requireWorkspace())return true;
 try{
  if(action==='editor-preview-template'){
   const t=selectedTemplate(el.dataset.template),preview=applySelectedTemplate(plan,getClient(plan.clientId)||{},t.id);
   showModal(esc(t.name)+' — layout preview',`<p>${esc(t.description)} · ${t.pages} starting pages. Long content continues onto additional pages.</p><div class="template-layout-preview" style="--report-colour:${t.accent}">${preview.documentPages[0]}</div><button class="btn primary" data-action="editor-choose-template" data-template="${t.id}">Use this template</button>`);return true;
  }
  if(action==='editor-choose-template'){const t=selectedTemplate(el.dataset.template);showModal('Create a draft with '+esc(t.name),`<p>Your current version stays unchanged in plan history. The new draft keeps the client and generated meal data, and uses the selected layout.</p>${t.kind==='custom'?'<p>The custom document starts with a blank editable page.</p>':''}<p>No generation credit is used.</p><button class="btn primary" data-action="editor-confirm-template" data-template="${t.id}">Create new draft</button>`);return true;}
  if(action==='editor-confirm-template'){
   if(plan.status==='Draft')capturePages(plan);
   const revision=createRevision(state.plans,plan,uid('PLAN'),now());
   const copy=applySelectedTemplate(revision,getClient(plan.clientId)||{},el.dataset.template);
   state.plans.push(copy);ui.planId=copy.id;sessionStorage.setItem('dia-selected-plan',copy.id);clearDocumentSelection();closeModal();
   const saved=state.preview||await persist();render();toast(saved?'New template draft ready. The original version is preserved.':'The new draft is unsaved. Retry saving before leaving.');return true;
  }
  if(action==='editor-replace-image'){
   if(plan.status!=='Draft'){toast('Create a draft version first.');return true;}
   const node=selectedDocumentBlock(),image=node?.matches('img')?node:node?.querySelector('img');if(!image){toast('Select an image or logo in the document first.');return true;}
   const input=document.createElement('input');input.type='file';input.accept='image/png,image/jpeg';input.onchange=async()=>{
    const file=input.files?.[0];if(!file)return;if(!['image/png','image/jpeg'].includes(file.type)||file.size>150000){toast('Choose a PNG or JPEG under 150 KB.');return;}
    try{const data=await new Promise((resolve,reject)=>{const r=new FileReader();r.onload=()=>resolve(r.result);r.onerror=reject;r.readAsDataURL(file);});if(!image.isConnected||getPlan(ui.planId)!==plan)return;capturePages(plan);const before=layoutSnapshot(plan),src=image.src,alt=image.alt;image.src=data;image.alt=file.name;capturePages(plan);if(new TextEncoder().encode(JSON.stringify(plan)).length>650000){image.src=src;image.alt=alt;capturePages(plan);toast('Document image storage is full. Choose a smaller image.');return;}editorHistory(plan).record(before);if(!state.preview)await persist();render();toast('Image replaced.');}catch{toast('Could not read this image.');}
   };input.click();return true;
  }
  if(action==='editor-element-layout'){
   const node=selectedDocumentBlock();if(!node){toast('Select an element first.');return true;}
   if(plan.status!=='Draft'){toast('Create a draft version before editing.');return true;}
   const img=node.matches('img')?node:node.querySelector('img');
   showModal('Element size & alignment',`<form id="element-layout-form" class="form-grid"><label class="field"><span>Width (% of page)</span><input name="width" type="number" min="5" max="100" value="${parseFloat(node.style.width)||100}" required></label><label class="field"><span>Image height (px, 0 = automatic)</span><input name="height" type="number" min="0" max="600" value="${parseFloat(img?.style.height)||0}" required></label><label class="field"><span>Alignment</span><select name="align"><option>left</option><option>center</option><option>right</option></select></label><label class="field"><span>Image fit</span><select name="fit"><option value="contain">Fit whole image</option><option value="cover">Fill frame / crop</option></select></label><label class="field full"><span>Image description</span><input name="alt" value="${esc(img?.alt||'')}"></label><p class="full">Images keep their proportions. Use automatic height to avoid cropping. Width stays inside the printable page.</p><button class="btn primary">Apply layout</button></form>`);return true;
  }
  if(plan.status!=='Draft'){toast('Create a draft version before editing the document.');return true;}
  capturePages(plan);const h=editorHistory(plan),before=layoutSnapshot(plan);
  if(action==='editor-undo'||action==='editor-redo'){const prior=action==='editor-undo'?h.undo(before):h.redo(before);if(!prior){toast('No document change to '+(action==='editor-undo'?'undo.':'redo.'));return true;}Object.assign(plan,prior);clearDocumentSelection();if(!state.preview)await persist();render();return true;}
  if(action==='editor-page-next'&&selectedDocumentBlock()?.closest('.sheet-body')===[...document.querySelectorAll('.sheet-body')].at(-1))addDocumentPage(plan);
  const insertImage=action==='editor-insert-image';
  const changed=action==='editor-logo-to-document'?moveHeaderLogo(app):editDocumentBlock(insertImage?'editor-add-image':action);
  if(changed){h.record(before);lastTypingSnapshot=0;plan.style.freeLayout=true;if(action==='editor-logo-to-document')plan.style.hideLogo=true;enhanceMovableLogos(app,plan);enhanceTemplateImages(app);saveCurrentDocument();const node=selectedDocumentBlock();node?.scrollIntoView({behavior:'smooth',block:'center'});if(insertImage)node?.querySelector('[data-action=template-image-insert]')?.click();else if(action==='editor-add-image')toast('Image box added here. Click Insert image in the box.');}
 }catch(e){toast(e.message||'Could not change the document.');}
 return true;
}

let activeRepository,accessPromise,authTimer;
const team={members:[],loading:false,error:''};
const demoWebsite=createDemoWebsite({state,ui,render,go,openPlan,captureIntake,toast});
const business=createBusinessController({state,ui,render,showModal,closeModal,persist,requireWorkspace,refreshTeam,team});
function persist(){
 clearTimeout(saveTimer);ui.pendingDraft=false;
 if(isInteractiveDemo(state,ui)){syncStatus('saved');return Promise.resolve(true);}
 if(!save())toast('Your appearance preference could not be saved.');
 if(ui.readOnlyPreview||!sync||!canWriteWorkspace(state,connectionStatus))return Promise.resolve(true);
 return sync.save(state).then(()=>true,()=>false);
}
function schedulePersist(){clearTimeout(saveTimer);ui.pendingDraft=true;syncStatus('saving');saveTimer=setTimeout(()=>void persist(),650)}
function syncStatus(status,error){
 ui.saveState=status;if(error)ui.saveError=publicError(error);else if(status!=='error')ui.saveError='';
 const messages={saving:isInteractiveDemo(state,ui)?'Saving in demo…':'Saving…',saved:isInteractiveDemo(state,ui)?'Saved in demo tab':'Saved to workspace',error:'Unsaved changes'};
 document.querySelectorAll('[data-save-state],#save-status,#intake-save-label').forEach(node=>node.textContent=messages[status]);
 const banner=document.querySelector('#workspace-save-error');
 if(banner){banner.hidden=status!=='error';banner.querySelector('p').textContent=ui.saveError}
 if(error)toast(ui.saveError);
}
window.addEventListener('beforeunload',event=>{if(sync?.dirty||ui.pendingDraft){event.preventDefault();event.returnValue=''}});
function requireWorkspace(){if(isInteractiveDemo(state,ui))return true;if(canWriteWorkspace(state,connectionStatus)&&!ui.readOnlyPreview)return true;toast(state.session?'Your account is signed in. Finish the workspace database connection before adding or saving records.':'Sign in before adding or saving records.');return false;}
function renderBase(){if(ui.demoMode&&!ui.demoSignedIn){app.innerHTML=demoWebsite.loginView();return;}if(ui.accessChoosing&&currentAccount&&!ui.readOnlyPreview){app.innerHTML=workspaceChooser(currentAccount,{entries:ui.accessEntries,loading:ui.accessLoading,error:ui.accessNotice||ui.accessError});return}if((ui.authChecking||ui.workspaceLoading)&&!ui.readOnlyPreview){app.innerHTML=views.accountLoading(ui.workspaceLoading?'Opening your workspace…':'Checking your session…',Boolean(state.session));return}if(!state.session&&!ui.readOnlyPreview){app.innerHTML=views.login(ui.authError);return}if(state.session&&!state.verified&&!ui.readOnlyPreview){app.innerHTML=views.accountConnection(ui.workspaceError);return}if(!state.onboarded&&!ui.readOnlyPreview){app.innerHTML=views.setup();return}let requested=location.hash.slice(1).split('?')[0]||'dashboard';if(requested==='generation-history')requested='analysis';if(['sales','generators','usage'].includes(requested))requested='credits';if(!canOpenRoute(state.role||'owner',requested))requested='dashboard';ui.route=views.navigation.some(n=>n[0]===requested)||requested==='report-editor'||['team-access','credits'].includes(requested)?requested:'dashboard';if(ui.route==='report-editor'&&!ui.planId)ui.planId=sessionStorage.getItem('dia-selected-plan')||state.plans.at(-1)?.id;const content={'team-access':()=>ui.demoMode?demoWebsite.teamView():teamAccess({...team,members:state.preview?state.teamMembers.filter(m=>m.role!=='owner'):team.members,preview:state.preview}),credits:()=>creditsView(state),dashboard:()=>views.dashboard()+creditSummary(state),clients:()=>views.clients(ui),'diet-plans':()=>views.planList(ui),create:()=>ui.demoMode&&ui.demoRun?.status==='Running'?demoWebsite.progressView():views.create(ui),'report-editor':()=>{const plan=getPlan(ui.planId);if(plan&&(plan.status==='Draft'||state.preview)&&addTableTitles(plan)&&!state.preview)schedulePersist();return editorPicker(views.editor(ui),ui.planId)},progress:()=>views.progress(ui),subscriptions:()=>subscriptionsView(state),billing:()=>billingView(state),analysis:()=>state.role==='owner'?analysis(ui):generatorAnalysis(analysis(ui)),notifications:()=>state.role==='owner'?views.notifications():generatorNotifications(),settings:()=>state.role==='owner'?views.settings():personalSettings()}[ui.route]();app.innerHTML=views.shell(ui.route,content)}
function applyTheme(){document.documentElement.dataset.theme=state.theme||'light';document.querySelector('meta[name=theme-color]')?.setAttribute('content',state.theme==='dark'?'#212121':'#ffffff')}
function syncThemeControls(){const next=state.theme==='dark'?'light':'dark';document.querySelectorAll('[data-action="toggle-theme"]').forEach(button=>{if(button.classList.contains('theme-toggle')){button.setAttribute('aria-label','Switch to '+next+' theme');button.innerHTML='<span class="theme-symbol"></span><span>'+(next==='light'?'Light':'Dark')+'</span>'}else button.textContent='Use '+next+' theme'})}
function updatePrint(p){let sheet=document.querySelector('#report-print-settings');if(!sheet){sheet=document.createElement('style');sheet.id='report-print-settings';document.head.append(sheet)}const size=['A4','Letter','Legal'].includes(p?.style.pageSize)?p.style.pageSize:'A4';const orientation=p?.style.orientation==='Landscape'?'landscape':'portrait';const margin=Math.max(5,Math.min(35,Number(p?.style.margin||15)));sheet.textContent='@media print{@page{size:'+size+' '+orientation+';margin:0mm}}'}
function render(){if(ui.pendingOutputJob&&ui.openedOutputJob!==ui.pendingOutputJob){const job=state.jobs.find(j=>j.id===ui.pendingOutputJob),plan=readyOutputPlan(job,state.plans);if(plan){if(!plan.documentPages?.length){Object.assign(plan,formatTemplatePlan(plan,getClient(plan.clientId)||{}));schedulePersist();}ui.openedOutputJob=ui.pendingOutputJob;ui.pendingPdfPlan=plan.id;ui.planId=plan.id;sessionStorage.setItem('dia-selected-plan',plan.id);location.hash='#report-editor';}}clearTimeout(pageTimer);applyTheme();closeDropdowns();renderBase();if(state.session&&!state.verified&&!ui.workspaceLoading&&!ui.accessChoosing&&!ui.readOnlyPreview){app.querySelector('.account-status-card')?.insertAdjacentHTML('beforeend',button('Choose another workspace','switch-workspace','secondary wide'));}if(!ui.readOnlyPreview&&(!state.session||!state.onboarded))app.insertAdjacentHTML('beforeend','<button class="theme-toggle auth-theme-switch" data-action="toggle-theme" aria-label="Switch to '+(state.theme==='dark'?'light':'dark')+' theme"><span class="theme-symbol"></span>'+(state.theme==='dark'?'Light':'Dark')+'</button>');applyAccessUI(app,state);if(ui.demoMode&&ui.demoSignedIn){app.querySelector('[data-action=preview-role]')?.remove();app.querySelector('.workspace-connection-banner')?.remove();app.querySelector('#main-content')?.insertAdjacentHTML('afterbegin',demoWebsite.banner());const connection=app.querySelector('.connection-grid');if(connection){const section=connection.closest('section');section.querySelector('h2').textContent='Demo workspace services';section.querySelector('p').textContent='All actions below use local demonstration data. Nothing is sent to live services.';connection.querySelectorAll('.badge').forEach(b=>b.textContent='Simulated locally');}app.querySelectorAll('[data-save-state]').forEach(n=>n.textContent='Temporary demo workspace');app.querySelectorAll('input[type=file][disabled]').forEach(input=>{input.disabled=false;const hint=input.closest('label')?.querySelector('small');if(hint)hint.textContent='Demo upload: stored only in this tab.';});const caption=app.querySelector('.intake-credit')?.nextElementSibling;if(caption)caption.textContent='1 sample credit per completed output.';}applyGoogleSignIn(app,connectionStatus.auth);enhanceTemplateImages(app);enhanceMovableLogos(app,getPlan(ui.planId));enhanceSelects(app);const oldImageInput=app.querySelector('#document-image-upload');if(oldImageInput){const label=oldImageInput.closest('label');if(label){const b=document.createElement('button');b.type='button';b.className='format-button';b.dataset.action='editor-insert-image';b.textContent='Insert image';label.replaceWith(b);}}if(state.preview&&ui.route==='report-editor'){const banner=app.querySelector('.workspace-connection-banner');if(banner){banner.querySelector('strong').textContent='Sample document editor';banner.querySelector('p').textContent='Try templates and editing here. Sample changes stay in this tab; live records and credits are untouched.';}}if(ui.saveState)syncStatus(ui.saveState);if(ui.readOnlyPreview&&!ui.demoMode){app.querySelectorAll('form:not(#global-search):not(.business-form) input,form:not(#global-search):not(.business-form) textarea,form:not(#global-search):not(.business-form) select,form:not(#global-search):not(.business-form) button').forEach(control=>{if(ui.route==='report-editor'&&control.closest('#design-form,#document-link-form,#document-table-form,#table-properties-form'))return;control.disabled=true;})}if(ui.route==='report-editor'&&getPlan(ui.planId)){updatePrint(getPlan(ui.planId));paginateDocument(getPlan(ui.planId));if(ui.pendingPdfPlan===ui.planId){const id=ui.pendingPdfPlan;ui.pendingPdfPlan=null;void createPlanPdf().then(()=>{if(ui.planId===id)toast('PDF prepared. The editable output is ready for review.');}).catch(e=>toast(e.message||'Could not prepare the PDF.'));}}}
function go(route){if(!canOpenRoute(state.role||'owner',route)){toast('This page is available to the practice owner.');return}closeModal();if(location.hash==='#'+route)render();else location.hash=route}
function showModal(title,content,name='',wide=false){previousFocus=document.activeElement;modalName=name;overlay.innerHTML=`<div class="modal-backdrop"><section class="modal ${wide?'wide-modal':''}" role="dialog" aria-modal="true" aria-labelledby="modal-title" tabindex="-1"><div class="modal-heading"><h2 id="modal-title">${title}</h2>${button('×','close-modal','icon-button','aria-label="Close dialog"')}</div>${content}</section></div>`;document.body.classList.add('modal-open');applyAccessUI(overlay,state);enhanceSelects(overlay);overlay.querySelector('input,button,select')?.focus()}
function closeModal(){overlay.innerHTML='';document.body.classList.remove('modal-open');modalName='';previousFocus?.focus?.();if(document.querySelector('.job-view'))refreshJob()}
function confirmation(title,text,action,attrs=''){showModal(title,`<p>${text}</p><div class="form-footer">${button('Cancel','close-modal','secondary')}${button('Confirm','confirm-'+action,'primary',attrs)}</div>`)}
function onboardingPrompt(){showModal('Complete your profile',`<div class="welcome-fruit">${fruit('apple')}</div><p>Before you enter your workspace, complete your general profile, company details, and professional credibility.</p><div class="notice">All steps are required. Progress is saved as you go. </div>${button('Let’s get started →','close-modal','primary wide')}`,'onboarding')}
const tourSteps=[['Welcome to DIA','This is your practice overview: clients, drafts, published plans, and your available credits.','dashboard'],['Every client has a home','Find client details, diet plans, check-ins, and practitioner notes together.','clients'],['Create with context','Select a client, review their details, and set the plan requirements. Generation stages stay visible.','create'],['Your report, your style','Open a plan to edit meals, colours, type, notes, and your logo. Export a PDF or editable document.','diet-plans'],['Keep the journey visible','Record check-ins and follow weight, adherence, and energy over time.','progress'],['Room to grow','Manage Standard, Pro, or Plus and buy additional credits without upgrading.','subscriptions']];
function availableTour(){return tourSteps.filter(step=>canOpenRoute(state.role||'owner',step[2]));}
function showTour(){const steps=availableTour();tourIndex=Math.min(tourIndex,steps.length-1);const [title,text,route]=steps[tourIndex];if(location.hash!=='#'+route){location.hash=route;render()}showModal(title,`<div class="tour-count">WORKSPACE TOUR · ${tourIndex+1} / ${steps.length}</div><p>${text}</p><div class="tour-dots">${steps.map((_,i)=>`<i class="${i===tourIndex?'active':''}"></i>`).join('')}</div><div class="form-footer">${button('Skip tour','skip-tour','text-btn')}<div>${tourIndex?button('Back','tour-back','secondary'):''}${button(tourIndex===steps.length-1?'Finish tour':'Next →','tour-next')}</div></div>`,'tour')}
function refreshJob(){
 if(!state.session||!state.onboarded||overlay.innerHTML)return;
 if(ui.route==='create'){
  const view=document.querySelector('.job-view');
  const job=state.jobs.find(j=>j.id===view?.dataset.job);
  if(view&&job){const action=view.contains(document.activeElement)?document.activeElement.dataset.action:null;const focusedDisclosure=document.activeElement?.closest('[data-disclosure]')?.dataset.disclosure;const disclosure=ui.generationDisclosures?.[job.id]||{};view.outerHTML=views.jobView(job);for(const [key,open] of Object.entries(disclosure)){const details=document.querySelector(`.job-view [data-disclosure="${key}"]`);if(details)details.open=open}if(action)document.querySelector(`.job-view [data-action="${action}"]`)?.focus({preventScroll:true});else if(focusedDisclosure)document.querySelector(`.job-view [data-disclosure="${focusedDisclosure}"] summary`)?.focus({preventScroll:true})}
  return;
 }
 if(['analysis','dashboard'].includes(ui.route)&&!document.activeElement?.matches('input,textarea,[role="combobox"]'))render();
}
function captureIntake(){const form=document.querySelector('#intake-form,#requirements-form');if(!form)return intakeContext(ui).answers;const client=getClient(form.dataset.clientId);if(!client)return {};const saved=state.intakeDrafts[client.id]||{};const answers={...clientIntake(client),...saved.answers,...ui.createDraft};const values=Object.fromEntries(new FormData(form));delete values.clientId;for(const key of ['privacyConsent','review','updateClient']){if(form.querySelector(`[name="${key}"]`))values[key]=form.querySelector(`[name="${key}"]`).checked}Object.assign(answers,values);if(answers.privacyConsent&&!answers.consentRecordedAt)answers.consentRecordedAt=new Date().toISOString();if(!answers.privacyConsent)delete answers.consentRecordedAt;ui.createClientId=client.id;ui.createDraft=answers;state.lastIntakeClientId=client.id;state.intakeDrafts[client.id]={...saved,answers:structuredClone(answers),step:Number(form.dataset.step),updatedAt:Date.now()};schedulePersist();return answers}
function saveIntakeStep(step){const c=intakeContext(ui).client;ui.createStep=step;if(c){const record=state.intakeDrafts[c.id]||{answers:structuredClone(intakeContext(ui).answers)};record.step=step;record.updatedAt=Date.now();state.intakeDrafts[c.id]=record;state.lastIntakeClientId=c.id;persist()}}
function updateIntakeProgress(){const answers=intakeContext(ui).answers;const progress=completion(answers);const label=document.querySelector('#intake-completion');if(label)label.innerHTML=progress.percent+'<small>%</small>';const count=document.querySelector('#intake-count');if(count)count.textContent=progress.done+' of '+progress.total+' required answers';const fill=document.querySelector('#intake-progress-fill');if(fill)fill.style.width=progress.percent+'%';document.querySelectorAll('[data-section-status]').forEach(el=>{const i=Number(el.dataset.sectionStatus);const done=Object.keys(validateIntake(answers,i,false)).length===0;el.classList.toggle('complete',done);el.textContent=done?'✓':String(i+1).padStart(2,'0')});document.querySelectorAll('[data-mobile-completion]').forEach(el=>el.textContent=progress.percent+'% · '+progress.done+' of '+progress.total+' required answers');document.querySelectorAll('[data-mobile-progress]').forEach(el=>el.style.width=progress.percent+'%');const saveLabel=document.querySelector('#intake-save-label');if(saveLabel)saveLabel.textContent=ui.saveState==='error'?'Unsaved changes':ui.saveState==='saved'?'Saved to workspace':'Saving…'}
function openIntake(clientId){if(clientId&&getClient(clientId)?.status==='Archived'){toast('Reactivate this archived client before creating a plan.');return}ui.clientGroup=null;if(clientId)ui.createClientId=clientId;ui.createDraft={};ui.createStep=undefined;ui.currentJob=undefined;ui.intakeErrors={};ui.generationError='';const {client,saved}=intakeContext(ui);if(saved?.step===5){const job=state.jobs.find(j=>j.id===saved.jobId);if(job?.status==='Running'){ui.currentJob=job.id;ui.createStep=5}else{saved.step=0;delete saved.jobId;saved.answers={...saved.answers,...clientIntake(client),model:state.tier};delete saved.answers.revisionOf;delete saved.answers.revisionReason;saved.answers.privacyConsent=false;saved.answers.review=false;delete saved.answers.consentRecordedAt;persist()}}if(client)state.lastIntakeClientId=client.id;go('create')}
async function startJob(input,clientId){
 if(ui.demoMode&&state.preview){demoWebsite.start(input,clientId);return;}
 if(!requireWorkspace())return;
 const errors=validateGenerationRequest(input);
 if(Object.keys(errors).length||input.review!==true){toast('Complete and review the client assessment first.');return}
 try {const result=await services.generation.start({clientId,input,requestId:uid('REQUEST'),output:outputDelivery()});if(result?.jobId){ui.pendingOutputJob=result.jobId;ui.openedOutputJob=null;}const ready=readyOutputPlan(result,state.plans);if(ready)openPlan(ready.id);}
 catch(error){toast(publicError(error));}
}
// Generation progress, credit settlement and completion come from backend events.
// Live generation is never timer-driven. The explicitly labelled preview demo has its own isolated controller.
window.addEventListener('hashchange',()=>{render();window.scrollTo({top:0})});
function openPlan(id){ui.planId=id;sessionStorage.setItem('dia-selected-plan',id);ui.editorTab='Design';go('report-editor')}
function updatePreview(){const p=getPlan(ui.planId);if(p){syncCustomLogo(p);updatePrint(p);const label=document.querySelector('#page-format-label');if(label)label.textContent=(p.style.pageSize||'A4')+' · '+(p.style.orientation||'Portrait');document.querySelector('#report-preview').innerHTML=views.reportDocument(p);paginateDocument(p);capturePages(p);const status=document.querySelector('#save-status');if(status)status.textContent='Saving…';persist()}}
function csvCell(v){let s=String(v??'');if(/^[=+@-]/.test(s))s="'"+s;return '"'+s.replaceAll('"','""')+'"'}
async function exportReport(format){const current=getPlan(ui.planId);if(!current)return;paginateDocument(current);const p=structuredClone(current);capturePages(p);if(format==='json'){download(p.name+'.json',JSON.stringify(p,null,2),'application/json');toast('Structured plan exported as JSON.');return}if(format==='doc'){const logoResponse=await fetch(logoUrl);const logoBlob=await logoResponse.blob();const logoData=await new Promise(resolve=>{const reader=new FileReader();reader.onload=()=>resolve(reader.result);reader.readAsDataURL(logoBlob)});const documentHTML=printableDocument(views.reportDocument(p)).replaceAll(logoUrl,logoData);const pageCSS=(await (await fetch(new URL('./styles/paged-editor.css',import.meta.url))).text())+'\n'+(await (await fetch(new URL('./styles/diet-plan-template.css',import.meta.url))).text());const firstSheet=document.querySelector('.report-sheet');const variables={'sheet-width':firstSheet?getComputedStyle(firstSheet).width:'794px','sheet-height':firstSheet?getComputedStyle(firstSheet).height:'1123px','sheet-margin':Number(p.style.margin||15)*3.78+'px','logo-height':Number(p.style.logoHeight||70)+'px'};const wordCSS=pageCSS.replace(/var\(--([a-z-]+)\)/g,(match,key)=>variables[key]||match);download(p.name+'.doc',`<!doctype html><html><head><meta charset="utf-8"><style>${wordCSS}body{font-family:${p.style.font};font-size:${p.style.size}px}h1,h2{color:${p.style.colour}}table{border-collapse:collapse;width:100%}td,th{border:1px solid #ccc;padding:10px}small{display:block}img{max-width:100%;object-fit:contain}.sheet-header img{max-width:150px}.report-meta{margin:20px 0}</style></head><body>${documentHTML}</body></html>`,'application/msword');toast('Editable Word-compatible document exported.');return}if(format==='pdf'){closeModal();toast('Preparing PDF…');try{await downloadPlanPdf(p.name);toast('PDF downloaded. Your editable plan remains in the editor.');}catch(e){toast(e.message||'Could not prepare the PDF.');}return}}
document.addEventListener('click',async e=>{const summary=e.target.closest('.job-view details > summary');if(summary){const details=summary.parentElement,jobId=summary.closest('.job-view').dataset.job;ui.generationDisclosures ||= {};ui.generationDisclosures[jobId] ||= {};ui.generationDisclosures[jobId][details.dataset.disclosure]=!details.open}const el=e.target.closest('[data-action]');if(!el)return;const action=el.dataset.action,id=el.dataset.id;
if(demoWebsite.action(action,el))return;
if(ui.demoMode&&action==='preview-role'){toast('Use Demo sign out to test another account.');return;}
if(await handleEditorTool(action,el))return;
if(await business.action(action,el,id))return;
 if(await handleAccessAction(action,el,id))return;
if(!canUseAction(state.role||'owner',action)){toast('This action is available to the practice owner.');return;}
const browsing=new Set(['close-modal','template-image-insert','template-image-delete','google-signin','forgot','logout','preview-workspace','retry-workspace','retry-save','go-create','select-client','open-client','client-tab','plan-filter','client-history','analysis-clients','clear-client-group','intake-step','open-job','job-background','job-assessment','edit-plan','plan-questionnaire','export-menu','export-pdf','export-doc','export-json','view-invoice','download-invoice','billing-csv','profile-menu','go-settings','help','start-tour','tour-next','tour-back','skip-tour','mobile-menu']);const sampleEditorAction=(state.preview&&ui.route==='report-editor'&&(action.startsWith('doc-')||action==='save-draft'))||(ui.demoMode&&['create-back','intake-edit'].includes(action));if(!browsing.has(action)&&!sampleEditorAction&&!requireWorkspace())return;
switch(action){case 'template-image-insert':case 'template-image-delete':{const plan=getPlan(ui.planId);if(!plan)break;if(!state.preview&&!requireWorkspace())break;if(plan.status!=='Draft'){toast('Create a draft revision before changing images.');break}const slot=[...document.querySelectorAll('[data-image-slot]')].find(n=>n.dataset.imageSlot===el.dataset.slot);if(!slot)break;if(action==='template-image-delete'){capturePages(plan);editorHistory(plan).record(layoutSnapshot(plan));slot.remove();capturePages(plan);if(!state.preview)await persist();render();break}const input=document.createElement('input');input.type='file';input.accept='image/png,image/jpeg';input.onchange=async()=>{const file=input.files?.[0];if(!file)return;if(!['image/png','image/jpeg'].includes(file.type)||file.size>150000){toast('Choose a PNG or JPEG under 150 KB for this document.');return}const data=await new Promise((resolve,reject)=>{const reader=new FileReader();reader.onload=()=>resolve(reader.result);reader.onerror=reject;reader.readAsDataURL(file)});if(!slot.isConnected||getPlan(ui.planId)!==plan)return;capturePages(plan);const imageBefore=layoutSnapshot(plan);const old=slot.innerHTML;slot.replaceChildren();const img=document.createElement('img');img.src=data;img.alt=file.name;slot.append(img);capturePages(plan);if(new TextEncoder().encode(JSON.stringify(plan)).length>650000){slot.innerHTML=old;capturePages(plan);toast('Document image storage is full. Choose smaller images or remove an image.');return}editorHistory(plan).record(imageBefore);if(!state.preview)await persist();render();};input.click();break}case 'google-signin':{if(!authService?.signInGoogle){toast('Account sign-in is not connected.');break}el.disabled=true;const error=document.querySelector('#login-error');if(error)error.textContent='';try{await authService.signInGoogle({remember:document.querySelector('[name=remember]')?.checked===true})}catch(e){if(error?.isConnected)error.textContent=publicError(e);else toast(publicError(e))}finally{if(el.isConnected)el.disabled=false}break}case 'close-modal':closeModal();break;
case 'toggle-theme':state.theme=state.theme==='dark'?'light':'dark';save();applyTheme();syncThemeControls();break;
case 'preview-workspace':showPreviewPlans('dashboard');break;
case 'retry-workspace':ui.readOnlyPreview=false;if(currentAccount)void loadAccountWorkspace(currentAccount,accountEpoch,ui.selectedWorkspace||{id:currentAccount.uid});break;
case 'retry-save':await persist();break;
case 'forgot':showModal('Reset your password',`<p>Enter your account email. If an account exists, a password-reset link will be sent.</p><form id="reset-password-form"><label class="field"><span>Email address</span><input name="email" type="email" autocomplete="email" required></label><p class="error" id="reset-error" role="alert"></p><button class="btn primary">Send reset link</button></form>`);break;
case 'logout':void signOutAccount(el);break;
case 'setup-back':state.setupStep=Math.max(0,state.setupStep-1);if(!await persist())break;render();break;
case 'go-create':openIntake();break;
case 'client-create':openIntake(id);break;
case 'add-client':showModal('Add a new client',views.clientForm(),'client',true);break;
case 'edit-client':showModal('Edit client details',views.clientForm(getClient(id)),'client',true);break;
case 'select-client':ui.clientId=id;render();break;
case 'trash-record':{const type=el.dataset.type;const record=type==='client'?getClient(id):type==='plan'?getPlan(id):state.progress.find(r=>r.id===id);if(!record)break;confirmation('Move to trash?',`Move <strong>${esc(record.name||record.date+' check-in')}</strong> to trash? ${type==='client'?'Their plans, check-ins, questionnaire and generation history will move with them. ':''}You can restore this from Settings.`,'trash-record',`data-type="${type}" data-id="${id}"`);break}
case 'confirm-trash-record':{try{moveToTrash(state,el.dataset.type,id);if(el.dataset.type==='client'){ui.clientId=null;ui.createClientId=null;ui.createDraft={};ui.createStep=undefined;ui.progressClientId=null}if(el.dataset.type==='plan'&&ui.planId===id){ui.planId=null;sessionStorage.removeItem('dia-selected-plan')}if(!await persist())break;closeModal();render();toast('Moved to trash. Restore it in Settings.')}catch(error){closeModal();toast(error.message)}break}
case 'restore-record':{try{restoreFromTrash(state,id);if(!await persist())break;render();toast('Record restored.')}catch(error){toast(error.message)}break}
case 'job-background':go('dashboard');toast('Generation continues. Return through Recent generations or client history.');break;
case 'job-assessment':{const j=state.jobs.find(j=>j.id===id);if(j)showModal('Assessment used for this generation',views.generationAssessment(j),'job-assessment',true);break}
case 'open-client':ui.clientId=id;ui.clientQuery='';ui.clientStatus='All';ui.clientGroup=null;ui.clientTab='Overview';go('clients');break;
case 'edit-draft-copy':{const source=getPlan(id);const copy=createRevision(state.plans,source,uid('PLAN'),now());state.plans.push(copy);if(!await persist())break;openPlan(copy.id);toast('New draft copy created. The published plan is unchanged.');break}
case 'revise-plan':{const p=getPlan(id);if(!p)break;closeModal();ui.createClientId=p.clientId;ui.createDraft={...clientIntake(getClient(p.clientId)),...p.context,...p.context?.intake,revisionOf:p.id,revisionReason:'',name:p.name,model:state.tier,privacyConsent:false,consentRecordedAt:undefined,review:false,updateClient:false};delete ui.createDraft.intake;ui.createStep=0;ui.currentJob=undefined;ui.intakeErrors={};saveIntakeStep(0);delete state.intakeDrafts[p.clientId].jobId;state.intakeDrafts[p.clientId].answers=structuredClone(ui.createDraft);if(!await persist())break;go('create');window.scrollTo({top:0});break}
case 'client-history':ui.clientId=id;ui.clientQuery='';ui.clientGroup=null;ui.clientStatus='All';ui.clientTab='Plan history';go('clients');break;
case 'plan-questionnaire':showModal('Questionnaire for this plan version',questionnaireForPlan(getPlan(id)),'plan-questionnaire',true);break;
case 'analysis-clients':ui.clientGroup=el.dataset.group;ui.clientGroupValue=el.dataset.value;ui.clientQuery='';ui.clientStatus='All';ui.clientId=null;ui.clientTab='Overview';go('clients');break;
case 'clear-client-group':ui.clientGroup=null;render();break;
case 'intake-step':{const target=Number(el.dataset.step);captureIntake();if(target===5){const job=state.jobs.find(j=>j.id===(ui.currentJob||state.intakeDrafts[intakeContext(ui).client.id]?.jobId));if(!job)break;ui.currentJob=job.id}saveIntakeStep(target);ui.intakeErrors={};render();window.scrollTo({top:0});break}
case 'download-certificate':{const file=state.setupStep===2&&!state.onboarded?state.setup.certification:state.profile.certification;if(!file)break;const a=document.createElement('a');a.href=file.data;a.download=file.name;a.click();break}
case 'retry-trigger':toast('Scheduling is not connected yet.');break;
case 'doc-table-row':case 'doc-table-column':{restoreDocumentSelection();const node=window.getSelection()?.anchorNode;const cell=(node?.nodeType===1?node:node?.parentElement)?.closest('td,th');if(!cell){toast('Place the cursor in a table cell first.');break}ensureRevision(getPlan(ui.planId));const table=cell.closest('table');if(action==='doc-table-row'){const row=table.insertRow(cell.parentElement.rowIndex+1);row.style.height=cell.parentElement.style.height;for(let i=0;i<cell.parentElement.cells.length;i++){const added=row.insertCell();added.style.cssText=cell.parentElement.cells[i].style.cssText;added.innerHTML='<br>'}}else{const index=cell.cellIndex+1;for(const row of table.rows){const added=row.insertCell(Math.min(index,row.cells.length));added.style.cssText=cell.style.cssText;added.innerHTML='<br>'}}saveCurrentDocument();break}
case 'toggle-properties':{const properties=document.querySelector('.document-properties');properties.hidden=!properties.hidden;document.querySelector('.document-editor-layout').classList.toggle('properties-open',!properties.hidden);paginateDocument(getPlan(ui.planId));break}
case 'doc-command':{ensureRevision(getPlan(ui.planId));if(applyDocumentCommand(el.dataset.command))saveCurrentDocument();break}
case 'doc-link':showModal('Insert a document link',`<form id="document-link-form"><label class="field"><span>Link URL</span><input name="url" type="url" placeholder="https://example.com" required></label><div class="form-footer"><button class="btn primary">Insert link</button></div></form>`,'doc-link');break;
case 'doc-table':showModal('Insert a table',`<form id="document-table-form" class="form-grid"><label class="field"><span>Rows</span><input name="rows" type="number" min="1" max="20" value="3" required></label><label class="field"><span>Columns</span><input name="cols" type="number" min="1" max="8" value="3" required></label><label class="check full"><input type="checkbox" name="header" checked> Include a header row</label><p class="small muted full">Visible borders are included. Click inside the table, then open Table properties to customise dimensions, borders and cell margins.</p><div class="form-footer full"><button class="btn primary">Insert table</button></div></form>`,'doc-table');break;
case 'doc-add-page':{ensureRevision(getPlan(ui.planId));if(getPlan(ui.planId).style.layout==='Pageless'){getPlan(ui.planId).style.layout='Pages';render()}const body=addDocumentPage(getPlan(ui.planId));body?.focus();saveCurrentDocument();body?.scrollIntoView({behavior:'smooth',block:'center'});break}
case 'doc-remove-page':{const pages=[...document.querySelectorAll('.report-sheet')],page=pages[Number(el.dataset.index)],body=page?.querySelector('.sheet-body');if(pages.length<2||!body||body.textContent.trim()||body.querySelector('img,table')){toast('Only an empty page can be removed.');break}ensureRevision(getPlan(ui.planId));page.remove();paginateDocument(getPlan(ui.planId));saveCurrentDocument();break}
case 'doc-page-break':ensureRevision(getPlan(ui.planId));applyDocumentCommand('insertHTML','<div class="document-page-break"><br></div>');paginateDocument(getPlan(ui.planId));saveCurrentDocument();break;
case 'customise-logo':{document.querySelector('.document-properties').hidden=false;document.querySelector('.document-editor-layout').classList.add('properties-open');paginateDocument(getPlan(ui.planId));const input=document.querySelector('#logo-upload');input.value='';input.click();break}
case 'doc-table-properties':{rememberDocumentSelection();const target=activeTable();if(!target.table){toast('Click inside a table first.');break}tableTarget=target.table;tableColumn=target.cell?.cellIndex||0;showModal('Table properties',tableProperties(tableTarget),'table-properties',true);break}
case 'doc-delete-row':case 'doc-delete-column':case 'doc-delete-table':case 'doc-merge-cell':case 'doc-split-cell':{restoreDocumentSelection();const {table,cell}=activeTable();if(!table){toast('Click inside a table first.');break}ensureRevision(getPlan(ui.planId));if(action==='doc-delete-table')table.remove();else if(!cell){toast('Place the cursor in a cell first.');break}else if(action==='doc-delete-row'){cell.parentElement.remove();if(!table.rows.length)table.remove()}else if(action==='doc-delete-column'){if([...table.rows].some(row=>[...row.cells].some(c=>c.colSpan>1))){toast('Split merged cells before deleting a column.');break}const index=cell.cellIndex;for(const row of [...table.rows])row.cells[index]?.remove();if(!table.rows[0]?.cells.length)table.remove()}else if(action==='doc-merge-cell'){const next=cell.nextElementSibling;if(!next){toast('Select a cell with a neighbouring cell to the right.');break}cell.colSpan+=next.colSpan;cell.insertAdjacentHTML('beforeend','<br>'+next.innerHTML);next.remove()}else{const count=cell.colSpan;if(count<2){toast('This cell is not merged.');break}cell.colSpan=1;for(let i=1;i<count;i++){const next=document.createElement(cell.tagName.toLowerCase());next.style.cssText=cell.style.cssText;next.innerHTML='<br>';cell.after(next)}}saveCurrentDocument();paginateDocument(getPlan(ui.planId));break}

case 'client-tab':ui.clientTab=el.dataset.tab;render();break;
case 'plan-filter':ui.planStatus=el.dataset.status;render();break;
case 'edit-plan':openPlan(id);break;
case 'duplicate-plan':{const p=createRevision(state.plans,getPlan(id),uid('PLAN'),now());p.name+=' · copy';state.plans.push(p);if(!await persist())break;render();toast('Plan duplicated as a draft.');break}
case 'create-back':{captureIntake();saveIntakeStep(Math.max(0,intakeContext(ui).step-1));ui.intakeErrors={};ui.generationError='';render();window.scrollTo({top:0});break}
case 'intake-save-exit':captureIntake();ui.intakeErrors={};ui.generationError='';go('dashboard');toast('Assessment draft saved. Return to Create diet plan to resume.');break;
case 'intake-edit':captureIntake();saveIntakeStep(Number(el.dataset.step));ui.intakeErrors={};render();window.scrollTo({top:0});break;
case 'cancel-job':services.generation.cancel(id).catch(error=>toast(publicError(error)));break;
case 'retry-job':{const j=state.jobs.find(j=>j.id===id);if(j)startJob(j.input,j.clientId);break}
case 'open-job':{const job=state.jobs.find(j=>j.id===id);if(!job)break;ui.currentJob=id;ui.createClientId=job.clientId;ui.createDraft={...clientIntake(getClient(job.clientId)),...job.input,...job.input.intake};ui.createStep=5;ui.intakeErrors={};go('create');break}
case 'editor-tab':ui.editorTab=el.dataset.tab;render();break;
case 'save-draft':if(state.preview){ensureRevision(getPlan(ui.planId));saveCurrentDocument();toast('Sample changes stay in this preview tab. No live records were saved.');break}ensureRevision(getPlan(ui.planId));saveCurrentDocument();recordChange(state,'Saved','Diet plan',getPlan(ui.planId)?.name,'Draft document');if(!await persist())break;toast('Draft saved. All document edits are stored.');break;
case 'publish-plan':{const p=getPlan(ui.planId);if(!p.meals.length&&!p.documentHtml?.trim()){toast('Add plan content before publishing.');break}confirmation('Publish this diet plan?',`This will save a published version of <strong>${esc(p.name)}</strong> to ${esc(getClient(p.clientId)?.name)}’s Diet Plans tab. Confirm you have reviewed the plan content.`,'publish');break}
case 'confirm-publish':{const p=getPlan(ui.planId);p.status='Published';p.published=now();recordChange(state,'Published','Diet plan',p.name,'Version '+p.version);if(p.documentHtml){const doc=new DOMParser().parseFromString(p.documentHtml,'text/html');const label=doc.querySelector('.report-footer span');if(label)label.textContent='Published · Version '+p.version+'';p.documentHtml=cleanRichText(doc.body.innerHTML)}if(!await persist())break;closeModal();render();toast('Published. The plan is available in the client record.');break}
case 'remove-logo':ensureRevision(getPlan(ui.planId));delete getPlan(ui.planId).style.logo;delete getPlan(ui.planId).style.logoName;syncCustomLogo(getPlan(ui.planId));if(!await persist())break;render();break;
case 'add-meal':getPlan(ui.planId).meals.push({name:'New meal',time:'',food:'',portion:'',calories:0});if(!await persist())break;render();break;
case 'remove-meal':getPlan(ui.planId).meals.splice(Number(el.dataset.index),1);if(!await persist())break;render();break;
case 'export-menu':showModal('Export your report',`<p>Choose an export format for the current report.</p><div class="export-options">${button('Editable PDF · text & tables','export-pdf','secondary')}${button('Editable Word-compatible .doc','export-doc','secondary')}${button('Structured plan · JSON','export-json','secondary')}</div><p class="small muted">The PDF contains selectable text and editable fields; images and decorations are omitted. The .doc export is HTML-based and opens in Word; it is not native DOCX.</p>`);break;
case 'export-pdf':exportReport('pdf');break;case 'export-doc':exportReport('doc');break;case 'export-json':exportReport('json');break;
case 'add-checkin':if(!state.clients.length){toast('Add a client before recording a check-in.');break}showModal('Record a check-in',views.checkinForm(getClient(id)||getClient(ui.progressClientId)||state.clients[0]),'checkin');break;
case 'edit-checkin':{const r=state.progress.find(r=>r.id===id);showModal('Edit check-in',views.checkinForm(getClient(r.clientId),r),'checkin');break}
case 'choose-tier':case 'buy-credits':toast('Billing is not connected yet. Your plan and credits have not changed.');break;
case 'view-invoice':{const invoice=state.invoices.find(x=>x.id===id);showModal('Invoice '+esc(invoice.id),`<div class="invoice-preview"><div class="eyebrow">INVOICE</div><h3>${esc(state.profile.company)}</h3><dl class="detail-grid"><div><dt>Date</dt><dd>${invoice.date}</dd></div><div><dt>Status</dt><dd>${invoice.status}</dd></div></dl><p>${esc(invoice.description)}</p><h2>${money(invoice.amount)}</h2>${button('Download invoice','download-invoice','primary',`data-id="${id}"`)}</div>`);break}
case 'download-invoice':{const i=state.invoices.find(x=>x.id===id);download(i.id+'.txt',`DIETOGRAMS INVOICE\n${i.id}\n${state.profile.company}\nDate: ${i.date}\n${i.description}\nAmount: ${money(i.amount)}\nStatus: ${i.status}\n`);break}
case 'billing-csv':download('dia-billing-history.csv',[['Invoice','Date','Description','Amount INR','Status'],...state.invoices.map(i=>[i.id,i.date,i.description,i.amount,i.status])].map(r=>r.map(csvCell).join(',')).join('\r\n'),'text/csv');break;
case 'read-notification':state.notifications.find(n=>n.id===id).read=true;if(!await persist())break;render();break;
case 'read-all':state.notifications.forEach(n=>n.read=true);if(!await persist())break;render();break;
case 'profile-menu':showModal('Your workspace',`<p>${esc(state.profile.name)} · ${esc(state.profile.title)}</p><div class="export-options">${button(state.role==='owner'?'Edit practice settings':'Personal settings','go-settings','secondary')}${button('Switch workspace','switch-workspace','secondary')}${button('Sign out','logout','secondary')}</div>`);break;
case 'go-settings':go('settings');break;
case 'help':showModal('A little guidance',`<p>Start with Clients, create a plan, review it in Report studio, then publish it to the client record. Client & business analysis shows your practice activity; each generation still displays its phases.</p>${button('Start workspace tour','start-tour')}`);break;
case 'start-tour':tourIndex=0;showTour();break;
case 'tour-next':if(tourIndex===availableTour().length-1){state.tourDone=true;if(!await persist())break;go('dashboard')}else{tourIndex++;showTour()}break;
case 'tour-back':tourIndex=Math.max(0,tourIndex-1);showTour();break;
case 'skip-tour':state.tourDone=true;if(!await persist())break;closeModal();break;
case 'mobile-menu':document.querySelector('.sidebar').classList.toggle('mobile-open');break;
}});
document.addEventListener('submit',async e=>{e.preventDefault();const form=e.target;if(demoWebsite.submit(form))return;
 if(form.id==='element-layout-form'){
  const p=getPlan(ui.planId),node=selectedDocumentBlock();if(!p||!node||p.status!=='Draft'||(!state.preview&&!requireWorkspace()))return;
  capturePages(p);const before=layoutSnapshot(p);
  try{applyElementLayout(node,Object.fromEntries(new FormData(form)));editorHistory(p).record(before);p.style.freeLayout=true;closeModal();saveCurrentDocument();toast('Element resized and aligned.');}catch(error){toast(error.message);}return;
 }

 if(['generator-filter-form','generator-assignment-form'].includes(form.id)){
  if(state.role!=='owner'){toast('Only the owner can assign and monitor generators.');return;}
  const data=Object.fromEntries(new FormData(form));
  if(form.id==='generator-filter-form'){ui.generatorFilter=data.generator;ui.generatorMonth=data.month;render();return;}
  if(!state.preview&&!requireWorkspace())return;
  const c=state.clients.find(c=>c.id===form.dataset.id),before=c?.assignedGeneratorId,events=state.activity,eventCount=events.length,epoch=accountEpoch;
  try{assignGenerator(state,form.dataset.id,data.generatorId);if(!state.preview){recordChange(state,'Assigned','Client',c.name);if(!await persist())throw Error('Assignment could not be saved.');}if(epoch!==accountEpoch)return;closeModal();render();toast('Client assignment saved.');}catch(e){if(c){if(before===undefined)delete c.assignedGeneratorId;else c.assignedGeneratorId=before;}events.splice(eventCount);if(epoch===accountEpoch)toast(e.message);}return;
 }
 if(await business.submit(form))return;if(!canSubmitForm(state.role||'owner',form.id)){toast('This form is available to the practice owner.');return;}if(form.id==='team-access-form'){await saveTeamMember(form);return;}if(!['login-form','reset-password-form','global-search'].includes(form.id)&&!(state.preview&&['document-link-form','document-table-form','table-properties-form'].includes(form.id))&&!(ui.demoMode&&['intake-form','requirements-form'].includes(form.id))&&!requireWorkspace())return;const data=Object.fromEntries(new FormData(form));switch(form.id){
case 'login-form':{const error=form.querySelector('#login-error');error.textContent='';const submit=form.querySelector('[type="submit"]');if(submit.disabled)return;submit.disabled=true;submit.textContent='Signing in…';form.setAttribute('aria-busy','true');try{await services.auth.signIn({email:data.email.trim(),password:data.password,remember:!!data.remember});}catch(problem){error.textContent=publicError(problem);}finally{form.querySelector('[name="password"]').value='';form.removeAttribute('aria-busy');submit.disabled=false;submit.textContent='Sign in →'}break}
case 'reset-password-form':{const error=form.querySelector('#reset-error'),submit=form.querySelector('button');if(submit.disabled)return;submit.disabled=true;submit.textContent='Sending…';try{await services.auth.resetPassword(data.email.trim());error.textContent='If this account exists, a reset link has been sent.';}catch(problem){error.textContent=publicError(problem)}finally{submit.disabled=false;submit.textContent='Send reset link'}break}
case 'setup-form':{await certificateRead;delete data['certification-upload'];if(state.setupStep===2){if(Number(data.yearsExperience)<0||Number(data.yearsExperience)>80)return;state.setup.certificationStatus=state.setup.certification?'pending-verification':'pending-upload'}Object.assign(state.setup,data);if(state.setupStep<3){state.setupStep++;if(!await persist()){state.setupStep--;break}render();window.scrollTo({top:0})}else{state.profile={...state.profile,...state.setup};state.onboarded=true;state.setup={};if(!await persist())break;go('dashboard');render();tourIndex=0;showTour()}break}
case 'credibility-form':{await certificateRead;Object.assign(state.profile,{yearsExperience:Number(data.yearsExperience),experience:data.experience,certificationStatus:state.profile.certification?'pending-verification':'pending-upload'});if(!await persist())break;render();toast('Professional credibility saved.');break}
case 'automation-form':{const ids=new FormData(form).getAll('clientIds');const enabled=!!data.enabled;if(enabled&&!ids.length){toast('Choose at least one active client.');break}state.automations={...state.automations,enabled,mode:data.mode,time:data.time,followups:!!data.followups,followupDays:Number(data.followupDays),clientIds:ids};recordChange(state,'Updated','Automation',enabled?'Enabled':'Disabled',ids.length+' selected clients');if(!await persist())break;render();toast('Trigger settings saved.');break}
case 'document-link-form':{if(!/^https?:\/\//i.test(data.url)){toast('Use a full https:// or http:// link.');break}closeModal();ensureRevision(getPlan(ui.planId));applyDocumentCommand('createLink',data.url);saveCurrentDocument();break}
case 'table-properties-form':{if(!tableTarget?.isConnected)break;ensureRevision(getPlan(ui.planId));data.repeatHeader=!!data.repeatHeader;applyTableProperties(tableTarget,data,tableColumn);closeModal();paginateDocument(getPlan(ui.planId));saveCurrentDocument();toast('Table properties updated.');break}
case 'document-table-form':{const rows=Number(data.rows),cols=Number(data.cols);if(!Number.isInteger(rows)||!Number.isInteger(cols)||rows<1||rows>20||cols<1||cols>8)break;closeModal();ensureRevision(getPlan(ui.planId));applyDocumentCommand('insertHTML',newTable(rows,cols,!!data.header));saveCurrentDocument();paginateDocument(getPlan(ui.planId));break}

case 'client-form':{const errors=validateClientRecord(data);if(Object.keys(errors).length){toast(Object.values(errors)[0]);break}const id=form.dataset.id;for(const k of ['weight','height','age','target'])data[k]=Number(data[k]);if(id){const client=getClient(id);Object.assign(client,data);syncClientDraft(state,client,data);if(ui.createClientId===id)ui.createDraft={...ui.createDraft,...state.intakeDrafts[id]?.answers}}else{data.id=nextClientId(state);data.colour=['rose','blue','green','purple'][state.clients.length%4];data.joined=now();state.clients.push(data);ui.clientId=data.id;ui.clientQuery='';ui.clientStatus='All';ui.clientGroup=null}form.dataset.id=data.id||id;recordChange(state,id?'Updated':'Created','Client',data.name);if(!await persist())break;closeModal();render();toast(id?'Client details updated.':'Client created.');break}
case 'intake-form':{const answers=captureIntake();const step=Number(form.dataset.step);const errors=validateIntake(answers,step,false);if(Object.keys(errors).length){ui.intakeErrors=errors;render();document.querySelector('.intake-error-summary')?.focus();return}ui.intakeErrors={};saveIntakeStep(step+1);render();window.scrollTo({top:0});break}
case 'requirements-form':{const answers=captureIntake();const errors=validateIntake(answers);if(Object.keys(errors).length){ui.intakeErrors=errors;const missing=intakeSections.findIndex(s=>s.fields.some(f=>errors[f.name]));if(missing>=0)saveIntakeStep(missing);ui.generationError='Complete all required answers and client agreement before generation.';render();document.querySelector('.intake-error-summary')?.focus();return}if(!form.reportValidity())return;if(!answers.name?.trim()){ui.generationError='Enter a plan title.';render();return}ui.intakeErrors={};ui.generationError='';startJob(answers,form.dataset.clientId);break}
case 'checkin-form':{if(!form.reportValidity())break;try{saveCheckin(state,data,form.dataset.id);ui.progressClientId=data.clientId;if(!await persist())break;closeModal();render();toast('Check-in saved.')}catch(error){toast(error.message)}break}
case 'settings-form':Object.assign(state.profile,data);recordChange(state,'Updated','Settings','Practice profile');if(!await persist())break;render();toast('Practice profile saved.');break;
case 'global-search':ui.clientQuery=data.query;ui.clientGroup=null;ui.clientId=null;go('clients');break;
}});
function ensureRevision(p){if(!p)return;if(p.status!=='Published'){ui.planId=p.id;return}const copy=createRevision(state.plans,p,uid('PLAN'),now());state.plans.push(copy);recordChange(state,'Created revision','Diet plan',copy.name,'Version '+copy.version);ui.planId=copy.id;sessionStorage.setItem('dia-selected-plan',copy.id);toast('Draft revision created. The published version is preserved.');const h=document.querySelector('.page-heading p');if(h)h.textContent=getClient(copy.clientId)?.name+' · Draft revision · Version '+copy.version;}
function saveCurrentDocument(){syncTableHeaders();const bodies=[...document.querySelectorAll('[data-document]')];const p=getPlan(ui.planId);if(!bodies.length||!p)return;const merged=document.createElement('div');merged.innerHTML=bodies.map(body=>body.innerHTML).join('');saveDocumentToPlan(merged,p);const rows=[...merged.querySelectorAll('[data-meal-row]')];let index=0;for(const body of bodies){for(const row of body.querySelectorAll('[data-meal-row]'))row.dataset.mealRow=String(index++);const total=body.querySelector('.report-total strong');if(total)total.textContent=p.meals.reduce((sum,meal)=>sum+Number(meal.calories),0)+' kcal'}capturePages(p);schedulePersist();const status=document.querySelector('#save-status');if(status)status.textContent='Saving…';clearTimeout(pageTimer);pageTimer=setTimeout(()=>{if(ui.route!=='report-editor'||ui.planId!==p.id||!document.querySelector('[data-document]'))return;paginateDocument(p);capturePages(p);schedulePersist()},350)}

document.addEventListener('input',e=>{const el=e.target;if(el.closest('#intake-form,#requirements-form,#design-form,[data-document],.meal-edit')&&!(state.preview&&el.closest('[data-document],#design-form,.meal-edit'))&&!isInteractiveDemo(state,ui)&&!canWriteWorkspace(state,connectionStatus))return;if(el.closest('#intake-form,#requirements-form')&&el.name){if(el.id!=='generation-client'){const answers=captureIntake();if(ui.intakeErrors?.[el.name]&&!validateIntake(answers)[el.name]){delete ui.intakeErrors[el.name];const question=el.closest('.intake-question');question?.classList.remove('has-error');question?.querySelector('.field-error')?.remove();question?.querySelectorAll('[aria-invalid]').forEach(control=>{control.removeAttribute('aria-invalid');control.setAttribute('aria-describedby',(control.getAttribute('aria-describedby')||'').split(' ').filter(id=>id!=='error-'+el.name).join(' '))});const summary=document.querySelector('.intake-error-summary');if(summary){const count=Object.keys(ui.intakeErrors).length;if(!count)summary.remove();else summary.querySelector('span').textContent=count+' '+(count===1?'answer needs':'answers need')+' attention.'}}updateIntakeProgress()}return}if(el.closest('[data-document]')){ensureRevision(getPlan(ui.planId));saveCurrentDocument();return}if(el.id==='global-search-input'){updateGlobalSearch(el);return}if(el.id==='client-search'){ui.clientQuery=el.value;const start=el.selectionStart;render();const next=document.querySelector('#client-search');next.focus();next.setSelectionRange(start,start);return}if(el.closest('#design-form')&&el.name){const p=getPlan(ui.planId);ensureRevision(p);const current=getPlan(ui.planId);if(el.name==='name'){if(!el.value.trim())return;setDocumentTitle(current,el.value)}else if(el.name==='fontCustom'){if(!el.value.trim()||!/^[\w\s,-]+$/.test(el.value))return;current.style.font=el.value.trim()}else if(['size','headingSize','margin','logoWidth','logoHeight'].includes(el.name)){const ranges={size:[8,72],headingSize:[14,72],margin:[5,35],logoWidth:[50,300],logoHeight:[30,140]};if(Number(el.value)<ranges[el.name][0]||Number(el.value)>ranges[el.name][1])return;current.style[el.name]=Number(el.value)}else{current.style[el.name]=el.type==='checkbox'?el.checked:el.value;if(el.name==='notes')delete current.style.notesHtml;}updatePreview()}if(el.closest('.meal-edit')){const form=el.closest('.meal-edit');if(el.name==='calories'&&(Number(el.value)<0||Number(el.value)>5000))return;ensureRevision(getPlan(ui.planId));const meal=getPlan(ui.planId).meals[Number(form.dataset.meal)];meal[el.name]=el.name==='calories'?Number(el.value):el.value;updatePreview()}});
document.addEventListener('change',async e=>{const el=e.target;if(el.type==='file'&&!(state.preview&&ui.route==='report-editor'&&['logo-upload','document-image-upload'].includes(el.id))&&!requireWorkspace()){el.value='';return}
if(el.id==='document-image-upload'){const file=el.files?.[0];if(!file)return;if(!['image/png','image/jpeg'].includes(file.type)||file.size>1024*1024){toast('Choose a PNG or JPG under 1 MB.');return}const data=await new Promise(resolve=>{const reader=new FileReader();reader.onload=()=>resolve(reader.result);reader.readAsDataURL(file)});ensureRevision(getPlan(ui.planId));applyDocumentCommand('insertHTML','<img src="'+data+'" alt="Document image" style="max-width:100%;width:240px"><p><br></p>');saveCurrentDocument();return}
if(el.closest('#checkin-form')&&el.name==='clientId'){const form=el.closest('form');const values=Object.fromEntries(new FormData(form));values.id=form.dataset.id;values.planId='';values.weight=getClient(el.value)?.weight;showModal('Record a check-in',views.checkinForm(getClient(el.value),values),'checkin',true);return}
if(el.id==='analysis-period'){ui.analysisPeriod=el.value;render();return}
if(el.id==='certification-upload'){certificateRead=readCertification(el);await certificateRead;return}
if(['document-font','document-size','document-colour','document-highlight','document-block'].includes(el.id)){
 ensureRevision(getPlan(ui.planId));
 const commands={'document-font':'fontName','document-size':'fontSize','document-colour':'foreColor','document-highlight':'hiliteColor','document-block':'formatBlock'};
 if(el.id==='document-size'){applyDocumentCommand('fontSize','7');const article=document.querySelector('[data-document]');article.querySelectorAll('font[size="7"]').forEach(font=>{font.removeAttribute('size');font.style.fontSize=el.value+'px'})}else applyDocumentCommand(commands[el.id],el.value);
 saveCurrentDocument();return;
}
if(el.id==='editor-plan-picker'){if(el.value)openPlan(el.value);return}if(el.id==='client-status'){ui.clientStatus=el.value;ui.clientId=null;render()}if(el.id==='generation-client'){const nextClient=el.value;captureIntake();ui.createClientId=nextClient;ui.createDraft={};ui.createStep=undefined;ui.currentJob=undefined;ui.intakeErrors={};ui.generationError='';state.lastIntakeClientId=nextClient;persist();render()}if(el.id==='progress-client'){ui.progressClientId=el.value;render()}if(el.id==='logo-upload'){const file=el.files?.[0];if(!file)return;const selectedPlan=getPlan(ui.planId);if(!selectedPlan)return;try{const data=await readLogoFile(file);const onCurrentDocument=ui.route==='report-editor'&&ui.planId===selectedPlan.id;if(onCurrentDocument)ensureRevision(selectedPlan);else if(selectedPlan.status==='Published'){toast('Return to this plan and choose the logo again to create a draft revision.');return}const target=onCurrentDocument?getPlan(ui.planId):selectedPlan;const previous=target.style.logo,previousName=target.style.logoName;target.style.logo=data;target.style.logoName=file.name;if(!save()){if(previous===undefined)delete target.style.logo;else target.style.logo=previous;if(previousName===undefined)delete target.style.logoName;else target.style.logoName=previousName;toast('Browser storage is full. Choose a smaller logo.');return}if(onCurrentDocument){syncCustomLogo(target);updatePreview();const note=document.querySelector('#logo-upload-status');if(note)note.textContent='Logo updated: '+file.name;const remove=document.querySelector('[data-action="remove-logo"]');if(remove)remove.hidden=false;document.querySelectorAll('.sheet-logo-button').forEach(button=>button.setAttribute('aria-label','Replace practice logo'));}toast('Your logo has replaced the document logo.')}catch(error){const note=document.querySelector('#logo-upload-status');if(note)note.textContent=error.message;toast(error.message)}finally{el.value=''}}});
document.addEventListener('keydown',e=>{if(!overlay.innerHTML)return;if(e.key==='Escape'){closeModal();return}if(e.key==='Tab'){const els=[...overlay.querySelectorAll('button:not([disabled]),input,select,textarea,a[href]')];if(!els.length)return;const first=els[0],last=els.at(-1);if(e.shiftKey&&document.activeElement===first){e.preventDefault();last.focus()}else if(!e.shiftKey&&document.activeElement===last){e.preventDefault();first.focus()}}});
function receiveAccount(account,error='') {
 resetEditorHistory();
 clearTimeout(authTimer);
 const epoch=++accountEpoch;currentAccount=account;sync?.stop();sync=null;activeRepository?.close();activeRepository=undefined;
 clearTimeout(pageTimer);clearTimeout(saveTimer);certificateRead=undefined;tableTarget=undefined;searchIndex=-1;tourIndex=0;
 closeModal();applyAccountSession(state,account);
 for(const key of Object.keys(ui))delete ui[key];
 Object.assign(ui,{route:'dashboard',clientTab:'Overview',createDraft:{},editorTab:'Design',authChecking:false,authError:error});
 try{sessionStorage.removeItem('dia-selected-plan')}catch{}
 document.querySelector('#toasts').replaceChildren();render();
 if(account){ui.accessChoosing=true;ui.accessEntries=[];ui.accessLoading=true;render();void refreshWorkspaceOptions(account,epoch);}
}
async function loadAccountWorkspace(account,epoch,selection={id:account.uid}){
 ui.workspaceLoading=true;ui.workspaceError='';render();
 try{
  const repository=await bounded(repositoryPromise ||= initializeFirestoreWorkspace());
  if(epoch!==accountEpoch)return;
  activeRepository=repository;
  const loaded=await repository.loadWorkspace(account,{workspaceId:selection.id,name:selection.name,onAccessLost:error=>{if(epoch!==accountEpoch)return;receiveAccount(currentAccount);ui.accessNotice='Your shared workspace access has ended or could not be verified. Choose an available practice.';render();}});
  if(epoch!==accountEpoch)return;
  const theme=state.theme;
  Object.assign(state,loaded,{theme,session:true,userId:account.uid,emailVerified:account.emailVerified,verified:true});
  state.profile.email ||= account.email;state.profile.name ||= account.displayName;
  connectServices({auth:authService,repository});
  sync=createWorkspaceSync(snapshot=>repository.saveWorkspace(snapshot),(status,error)=>{if(epoch===accountEpoch)syncStatus(status,error)});
  ui.workspaceLoading=false;ui.readOnlyPreview=false;render();
  if(state.role==='owner')void refreshTeam();
  if(!state.onboarded)onboardingPrompt();else if(!state.tourDone){tourIndex=0;showTour()}
 }catch(error){if(epoch!==accountEpoch)return;ui.workspaceLoading=false;ui.workspaceError=error.code==='permission-denied'?'Your account is signed in, but the private workspace rules have not been activated in Firestore yet.':publicError(error);render()}
}
async function signOutAccount(button) {
 if(new URLSearchParams(location.search).get('preview')==='plans'){const url=new URL(location.href);url.searchParams.delete('preview');url.hash='';location.assign(url.href);return}
 if(!state.session){ui.readOnlyPreview=false;closeModal();if(currentAccount)receiveAccount(currentAccount);else render();return}
 button.disabled=true;
 try{await services.auth.signOut();receiveAccount(null)}
 catch(error){button.disabled=false;toast(publicError(error))}
}
async function connectAccount() {
 try{
  authService=await bounded(initializeFirebaseAuthentication());
  connectServices({auth:authService});
  authTimer=setTimeout(()=>receiveAccount(null,'The sign-in connection took too long. Please retry.'),20000);
  authService.observeSession(account=>receiveAccount(account),error=>receiveAccount(null,publicError(error)));
 }catch(error){receiveAccount(null,publicError(error))}
}
function showPreviewPlans(route='diet-plans'){
 resetEditorHistory();
 clearTimeout(saveTimer);ui.pendingDraft=false;
 Object.assign(state,previewWorkspace(state.theme));state.plans=state.plans.map(p=>formatTemplatePlan(p,state.clients.find(c=>c.id===p.clientId)||{}));
 Object.assign(ui,{authChecking:false,workspaceLoading:false,readOnlyPreview:true,planId:null,clientId:null,planStatus:'All'});
 if(new URLSearchParams(location.search).get('preview')==='demo'){demoWebsite.initialize({openExtracted:new URLSearchParams(location.search).get('draft')==='extracted'});if(new URLSearchParams(location.search).get('signin')==='1')ui.demoSignedIn=false;}
 go(route);render();
}
if(new URLSearchParams(location.search).get('preview')==='demo')showPreviewPlans(location.hash.slice(1)||'create');
else if(new URLSearchParams(location.search).get('preview')==='plans')showPreviewPlans(location.hash.slice(1)||'diet-plans');
else{render();void connectAccount();}

function updateGlobalSearch(input){const menu=document.querySelector('#global-search-results');if(!menu)return;menu.innerHTML=searchResults(input.value);menu.hidden=false;input.setAttribute('aria-expanded','true');input.removeAttribute('aria-activedescendant');searchIndex=-1}
function hideGlobalSearch(){const menu=document.querySelector('#global-search-results');if(menu)menu.hidden=true;const input=document.querySelector('#global-search-input');input?.setAttribute('aria-expanded','false');input?.removeAttribute('aria-activedescendant');searchIndex=-1}
document.addEventListener('focusin',e=>{if(e.target.id==='global-search-input')updateGlobalSearch(e.target)});
document.addEventListener('click',e=>{if(!e.target.closest('#global-search'))hideGlobalSearch()});
document.addEventListener('keydown',e=>{if(e.target.id!=='global-search-input')return;const options=[...document.querySelectorAll('.global-search-result')];if(e.key==='Escape'){hideGlobalSearch();return}if(e.key==='Enter'&&searchIndex>=0){e.preventDefault();options[searchIndex]?.click();return}if(['ArrowDown','ArrowUp'].includes(e.key)){e.preventDefault();if(!options.length)return;searchIndex=(searchIndex+(e.key==='ArrowDown'?1:-1)+options.length)%options.length;options.forEach((option,i)=>option.setAttribute('aria-selected',String(i===searchIndex)));e.target.setAttribute('aria-activedescendant',options[searchIndex].id)}});
document.addEventListener('selectionchange',()=>{rememberDocumentSelection();const node=window.getSelection()?.anchorNode;selectTableFromNode(node?.nodeType===1?node:node?.parentElement)});
document.addEventListener('pointerdown',e=>{if(e.target.closest('[data-action="doc-command"],[data-action="doc-link"],[data-action="doc-table"],[data-action="doc-page-break"],[data-action="doc-table-row"],[data-action="doc-table-column"],[data-action="doc-table-properties"],[data-action^="doc-delete"],[data-action="doc-merge-cell"],[data-action="doc-split-cell"]'))e.preventDefault()});
document.addEventListener('paste',e=>{if(!e.target.closest('[data-document]'))return;if(!state.preview&&!requireWorkspace()){e.preventDefault();return}e.preventDefault();ensureRevision(getPlan(ui.planId));const html=e.clipboardData.getData('text/html');if(html)applyDocumentCommand('insertHTML',cleanRichText(html));else applyDocumentCommand('insertText',e.clipboardData.getData('text/plain'));saveCurrentDocument()});
async function readCertification(input){if(!connectionStatus.files&&!isInteractiveDemo(state,ui)){input.value='';toast('Secure file uploads are the next connection step. Profile details entered so far remain saved.');return}const file=input.files?.[0];if(!file)return;const target=state.onboarded?state.profile:state.setup;if(!['application/pdf','image/png','image/jpeg'].includes(file.type)||file.size>2*1024*1024){toast('Choose a PDF, PNG or JPG under 2 MB.');input.value='';return}const data=await new Promise((resolve,reject)=>{const reader=new FileReader();reader.onload=()=>resolve(reader.result);reader.onerror=reject;reader.readAsDataURL(file)});const old=target.certification;target.certification={name:file.name,type:file.type,size:file.size,data,uploadedAt:new Date().toISOString()};if(!save()){target.certification=old;input.value='';toast('Browser storage is full. Choose a smaller certificate.');return}document.querySelector('#certification-current').innerHTML=certificateSummary(target.certification);input.required=false;toast('Certification uploaded locally.')}
function syncCustomLogo(plan){if(!plan.documentHtml)return;const doc=new DOMParser().parseFromString(plan.documentHtml,'text/html');const logo=doc.querySelector('.report-logo');if(logo){logo.style.textAlign=plan.style.logoAlign||'left';const img=logo.querySelector('img');if(img){img.src=plan.style.logo||logoUrl;img.style.maxWidth=(plan.style.logoWidth||150)+'px'}}plan.documentHtml=cleanRichText(doc.body.innerHTML)}

async function getAccessService(){await bounded(repositoryPromise ||= initializeFirestoreWorkspace());return bounded(accessPromise ||= initializeWorkspaceAccess());}
async function refreshWorkspaceOptions(account,epoch){
 ui.accessLoading=true;ui.accessError='';render();
 try{const service=await getAccessService();const entries=await bounded(service.list(),12000);if(epoch!==accountEpoch)return;ui.accessEntries=entries;}
 catch(error){if(epoch!==accountEpoch)return;ui.accessError=error.code==='permission-denied'?'Shared access cannot be read yet. Publish the updated access rules. You can still open My practice.':publicError(error);}
 finally{if(epoch===accountEpoch){ui.accessLoading=false;render();}}
}
async function chooseWorkspace(id){
 if(!currentAccount)return;
 const selection=id===currentAccount.uid?{id}:ui.accessEntries?.find(e=>e.id===id);
 if(!selection){toast('Choose an available workspace.');return;}
 sync?.stop();sync=null;activeRepository?.close();activeRepository=undefined;
 clearTimeout(saveTimer);clearTimeout(pageTimer);closeModal();
 applyAccountSession(state,currentAccount);
 for(const key of Object.keys(ui))delete ui[key];
 Object.assign(ui,{route:'dashboard',clientTab:'Overview',createDraft:{},editorTab:'Design',authChecking:false,selectedWorkspace:selection});
 team.members=[];team.error='';team.loading=false;
 const epoch=++accountEpoch;void loadAccountWorkspace(currentAccount,epoch,selection);
}
async function refreshTeam(){
 if(state.role!=='owner'||!state.verified||state.preview)return;
 const epoch=accountEpoch,workspace=state.workspaceId;team.loading=true;team.error='';render();
 try{const service=await getAccessService();const members=await bounded(service.members(workspace));if(epoch===accountEpoch){team.members=members;state.teamMembers=[{id:state.workspaceId,name:state.profile.name||'Owner',active:true,role:'owner'},...members];}}
 catch(error){if(epoch===accountEpoch)team.error=publicError(error);}
 finally{if(epoch===accountEpoch){team.loading=false;render();}}
}
async function saveTeamMember(form){
 if(state.role!=='owner'||!requireWorkspace()){toast('Only the practice owner can manage access.');return;}
 const submit=form.querySelector('button');if(submit.disabled)return;
 const data=Object.fromEntries(new FormData(form)),epoch=accountEpoch;submit.disabled=true;
 try{const service=await getAccessService();await bounded(service.setMember(state.workspaceId,{uid:data.uid.trim(),name:data.name,active:true},state.profile.company));if(epoch!==accountEpoch)return;form.reset();toast('Sales associate access granted.');await refreshTeam();}
 catch(error){if(epoch===accountEpoch)toast(publicError(error));}
 finally{submit.disabled=false;}
}
async function handleAccessAction(action,el,id){
 if(action==='choose-workspace'){el.disabled=true;void chooseWorkspace(id);return true;}
 if(action==='switch-workspace'){receiveAccount(currentAccount);return true;}
 if(action==='retry-access'){if(currentAccount)void refreshWorkspaceOptions(currentAccount,accountEpoch);return true;}
 if(action==='refresh-team'){await refreshTeam();return true;}
 if(action==='change-member'){
  if(state.role!=='owner'||!requireWorkspace()){toast('Only the owner can manage team access.');return true;}
  const member=team.members.find(m=>m.id===id);if(!member||el.disabled)return true;
  const active=el.dataset.active==='true',epoch=accountEpoch;
  if(!active&&!window.confirm('Revoke access for '+member.name+'?'))return true;
  el.disabled=true;
  try{const service=await getAccessService();await bounded(service.setMember(state.workspaceId,{uid:id,name:member.name,active},state.profile.company));if(epoch===accountEpoch){toast(active?'Access restored.':'Access revoked.');await refreshTeam();}}
  catch(error){if(epoch===accountEpoch)toast(publicError(error));}
  finally{el.disabled=false;}return true;
 }
 return false;
}
window.addEventListener('hashchange',()=>{if(location.hash==='#team-access'&&state.role==='owner')void refreshTeam();});

document.addEventListener('pointerdown',e=>{if(e.target.closest('.sheet-body')&&!e.target.closest('[data-template-controls]'))selectDocumentBlock(e.target);});
document.addEventListener('beforeinput',e=>{if(!e.target.closest?.('.sheet-body')||!e.inputType||e.inputType.startsWith('history'))return;const p=getPlan(ui.planId);if(!p||p.status!=='Draft')return;const time=Date.now();if(time-lastTypingSnapshot>700){capturePages(p);editorHistory(p).record(layoutSnapshot(p));lastTypingSnapshot=time;}});
document.addEventListener('keydown',e=>{if(!(e.ctrlKey||e.metaKey)||e.key.toLowerCase()!=='z'||!e.target.closest?.('.sheet-body'))return;const p=getPlan(ui.planId);if(!p||p.status!=='Draft')return;const h=editorHistory(p);if(!(e.shiftKey?h.future.length:h.past.length))return;e.preventDefault();void handleEditorTool(e.shiftKey?'editor-redo':'editor-undo',{dataset:{}});});

document.addEventListener('dragstart',e=>{const p=getPlan(ui.planId);if(ui.route!=='report-editor'||!p||p.status!=='Draft')return;beginDocumentDrag(e);});
document.addEventListener('dragover',e=>{if(e.dataTransfer?.types.includes('application/x-dietograms-element')&&e.target.closest?.('.sheet-body')){e.preventDefault();e.dataTransfer.dropEffect='move';}});
document.addEventListener('drop',async e=>{
 if(!e.dataTransfer?.types.includes('application/x-dietograms-element')||!e.target.closest?.('.sheet-body'))return;
 e.preventDefault();const p=getPlan(ui.planId);if(!p||p.status!=='Draft'||(!state.preview&&!requireWorkspace()))return;
 capturePages(p);const before=layoutSnapshot(p);const result=dropDocumentBlock(e);if(!result)return;
 editorHistory(p).record(before);p.style.freeLayout=true;if(result.logo)p.style.hideLogo=true;enhanceMovableLogos(app,p);enhanceTemplateImages(app);saveCurrentDocument();result.node.scrollIntoView({behavior:'smooth',block:'center'});
});
document.addEventListener('dragend',finishDocumentDrag);

let imageResize=null;
document.addEventListener('pointerdown',e=>{
 const handle=e.target.closest?.('[data-image-resize-handle]');if(!handle)return;
 const p=getPlan(ui.planId),slot=handle.closest('[data-image-slot]');if(!p||p.status!=='Draft'||!slot||(!state.preview&&!requireWorkspace()))return;
 e.preventDefault();e.stopPropagation();capturePages(p);const rect=slot.getBoundingClientRect(),parent=slot.parentElement.getBoundingClientRect();
 imageResize={plan:p,slot,before:layoutSnapshot(p),x:e.clientX,y:e.clientY,width:rect.width,height:rect.height,parentWidth:parent.width,zoom:parseFloat(slot.closest('.report-pages')?.style.zoom)||1};handle.setPointerCapture?.(e.pointerId);
});
document.addEventListener('pointermove',e=>{if(!imageResize)return;e.preventDefault();const r=imageResize;const width=Math.min(100,Math.max(5,(r.width+e.clientX-r.x)/Math.max(1,r.parentWidth)*100)),height=Math.min(600,Math.max(90,(r.height+e.clientY-r.y)/r.zoom));applyElementLayout(r.slot,{width,height});});
function finishImageResize(){if(!imageResize)return;const r=imageResize;imageResize=null;editorHistory(r.plan).record(r.before);r.plan.style.freeLayout=true;saveCurrentDocument();}
document.addEventListener('pointerup',finishImageResize);document.addEventListener('pointercancel',finishImageResize);
