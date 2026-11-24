import {emptyWorkspace} from '../core/workspace-state.js';
import {workspaceRecords,recordChanges} from './workspace-records.js';
import {canWriteRecord} from '../core/access-policy.js';
import {safeWorkspaceId} from './workspace-access.js';
const writable=['settings','clients','assessments','plans','checkins','trash','activity','notificationReads','personalNotificationReads','salesLeads','salesTasks','employees','salesTargets','salesPayments'];
const readOnly={generations:'jobs',invoices:'invoices',creditLedger:'creditHistory',notifications:'notifications',usageEvents:'usageEvents'};
const optionalBusiness=new Set(['salesLeads','salesTasks','employees','salesTargets','salesPayments','usageEvents']);
const denied=()=>Object.assign(Error('Workspace access is unavailable.'),{code:'permission-denied'});
export function bounded(operation,milliseconds=20000) {
 let timer;return Promise.race([operation,new Promise((_,reject)=>{timer=setTimeout(()=>reject(Object.assign(Error('The connection timed out.'),{code:'unavailable'})),milliseconds)})]).finally(()=>clearTimeout(timer));
}
export function createFirestoreWorkspace(db,sdk,getAccount){
 let identity=null,workspace=null,role=null,baseline=new Map(),loaded=false,version=0,stopMember;
 function close(){version++;loaded=false;identity=workspace=role=null;baseline=new Map();stopMember?.();stopMember=undefined;}
 const access=(token=version)=>{
  const account=getAccount();
  if(token!==version||!identity||account?.uid!==identity)throw Object.assign(Error('Account changed.'),{code:'account-changed'});
  return identity;
 };
 async function validate(tx,token){
  const actor=access(token);
  if(role!=='owner'){
   const member=await tx.get(sdk.doc(db,'workspaces',workspace,'members',actor));
   if(!member.exists()||!['dietPlanGenerator','salesAssociate'].includes(member.data().role)||member.data().active!==true)throw denied();
  }
  access(token);
 }
 return {
  close,
  async loadWorkspace(account,options={}){
   close();identity=account.uid;workspace=options.workspaceId||account.uid;
   if(!safeWorkspaceId(workspace))throw denied();
   role=workspace===account.uid?'owner':'dietPlanGenerator';const token=version;
   const actor=access(token),root=sdk.doc(db,'workspaces',workspace);
   try{
    await bounded(sdk.runTransaction(db,async tx=>{
     await validate(tx,token);const existing=await tx.get(root);
     if(!existing.exists()){if(role!=='owner')throw denied();tx.set(root,{ownerId:actor,schemaVersion:1,createdAt:sdk.serverTimestamp()});}
     else if(existing.data().ownerId!==workspace)throw denied();
    }));
    access(token);
    const state=emptyWorkspace();
    const collections=role==='owner'?[...writable.filter(n=>n!=='personalNotificationReads'),...Object.keys(readOnly)]:['clients','assessments','plans','checkins','activity','generations','usageEvents','notifications','personalNotificationReads'];
    const groups=await bounded(Promise.all(collections.map(async name=>{
     let ref=sdk.collection(db,'workspaces',workspace,name);
     if(name==='personalNotificationReads'||(role!=='owner'&&name==='usageEvents'))ref=sdk.query(ref,sdk.where('payload.actorId','==',actor));
     if(role!=='owner'&&name==='activity')ref=sdk.query(ref,sdk.where('createdBy','==',actor));
     try{return [name,await sdk.getDocs(ref)];}
     catch(error){if(!optionalBusiness.has(name))throw error;state.businessLoadError='Team reporting could not be loaded. The updated reporting rules may need to be published. Your original workspace is still available.';return [name,{docs:[]}];}
    })));
    const nextBaseline=new Map();
    for(const [name,snapshot] of groups){
     if(readOnly[name]){state[readOnly[name]]=snapshot.docs.filter(d=>d.data().active!==false).map(d=>({...d.data().payload,id:d.id}));continue;}
     for(const doc of snapshot.docs){const value=doc.data();nextBaseline.set(`${name}/${doc.id}`,value);if(!value.active)continue;
      const payload=structuredClone(value.payload);
      if(name==='settings'&&doc.id==='profile')Object.assign(state,payload);
      else if(name==='settings'&&doc.id==='automation')state.automations=payload;
      else if(name==='assessments')state.intakeDrafts[doc.id]=payload;
      else if(['notificationReads','personalNotificationReads'].includes(name))continue;
      else if(name!=='settings'){const field=({clients:'clients',plans:'plans',checkins:'progress',trash:'trash',activity:'activity'})[name]||name;(state[field] ||= []).push(payload);}
     }
    }
    for(const notification of state.notifications)notification.read=nextBaseline.get(role==='owner'?`notificationReads/${notification.id}`:`personalNotificationReads/${actor}--${notification.id}`)?.payload.read===true;
    const entitlement=await bounded(sdk.getDoc(sdk.doc(db,'workspaces',workspace,'entitlements','current')));
    if(entitlement.exists()){const e=entitlement.data();state.tier=['Standard','Pro','Plus'].includes(e.tier)?e.tier:null;state.credits=Number.isSafeInteger(e.credits)&&e.credits>=0?e.credits:0;}
    access(token);baseline=nextBaseline;loaded=true;
    state.workspaceId=workspace;state.verified=true;state.role=role;
    if(role!=='owner'){
     state.onboarded=true;state.tourDone=true;
     state.profile.name=account.displayName||options.memberName||'Diet plan generator';state.profile.email=account.email||'';state.profile.company=options.name||'Shared practice';
     if(sdk.onSnapshot)stopMember=sdk.onSnapshot(sdk.doc(db,'workspaces',workspace,'members',actor),snapshot=>{
      if(token!==version)return;
      if(!snapshot.exists()||!['dietPlanGenerator','salesAssociate'].includes(snapshot.data().role)||snapshot.data().active!==true){close();options.onAccessLost?.(denied());}
     },error=>{if(token===version){close();options.onAccessLost?.(error);}});
    }
    return state;
   }catch(error){if(token===version)close();throw error;}
  },
  async saveWorkspace(state){
   const actor=access(),owner=workspace,token=version;
   if(!loaded)throw Object.assign(Error('Load first.'),{code:'account-changed'});
   if(state.workspaceId&&state.workspaceId!==workspace)throw denied();
   const all=workspaceRecords(state),next=role==='owner'?all:new Map([...all].filter(([path])=>canWriteRecord(role,path)));
   const changes=recordChanges(baseline,next);
   if(!changes.length)return;
   if(changes.some(c=>!canWriteRecord(role,c.path,c.active)))throw denied();
   if(changes.length>150)throw Object.assign(Error('Too many changes.'),{code:'record-too-large'});
   const committed=await bounded(sdk.runTransaction(db,async tx=>{
    await validate(tx,token);
    const refs=changes.map(change=>sdk.doc(db,'workspaces',owner,...change.path.split('/')));
    const snapshots=await Promise.all(refs.map(ref=>tx.get(ref)));
    access(token);
    for(let i=0;i<changes.length;i++){
     const expected=baseline.get(changes[i].path)?.revision||0;
     if((snapshots[i].data()?.revision||0)!==expected)throw Object.assign(Error('Newer changes exist.'),{code:'workspace-conflict'});
     if(changes[i].path.startsWith('activity/')&&baseline.has(changes[i].path))throw denied();
    }
    return changes.map((change,i)=>{
     const existing=snapshots[i].data();
     const record={workspaceId:owner,id:change.path.split('/')[1],schemaVersion:1,createdBy:existing?.createdBy||actor,createdAt:existing?.createdAt||sdk.serverTimestamp(),updatedAt:sdk.serverTimestamp(),updatedBy:actor,revision:(existing?.revision||0)+1,active:change.active,payload:change.payload};
     tx.set(refs[i],record);return [change.path,record];
    });
   }));
   access(token);for(const [path,record] of committed)baseline.set(path,record);
  }
 };
}
export async function initializeFirestoreWorkspace(){
 const [{getApp},{getAuth},sdk]=await Promise.all([import('firebase/app'),import('firebase/auth'),import('firebase/firestore')]);
 const app=getApp();
 const db=sdk.initializeFirestore(app,{localCache:sdk.memoryLocalCache(),experimentalForceLongPolling:true});
 return createFirestoreWorkspace(db,sdk,()=>getAuth(app).currentUser);
}
