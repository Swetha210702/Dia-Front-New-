const invalid = () => Object.assign(Error('Access denied.'), {code:'permission-denied'});
export const safeWorkspaceId = id => typeof id==='string' && /^[A-Za-z0-9_-]{1,128}$/.test(id);
export function createWorkspaceAccess(db,sdk,getAccount) {
 function account() {const user=getAccount();if(!user?.uid)throw invalid();return user;}
 function owner(workspaceId) {const user=account();if(user.uid!==workspaceId)throw invalid();return user;}
 return {
  async list() {
   const user=account();
   const snapshot=await sdk.getDocs(sdk.collection(db,'userWorkspaceAccess',user.uid,'workspaces'));
   if(getAccount()?.uid!==user.uid)throw invalid();
   return snapshot.docs.filter(d=>d.id!==user.uid).map(d=>({id:d.id,name:String(d.data().name||'Shared practice'),role:'dietPlanGenerator'}));
  },
  async members(workspaceId) {
   owner(workspaceId);
   const snapshot=await sdk.getDocs(sdk.collection(db,'workspaces',workspaceId,'members'));
   owner(workspaceId);
   return snapshot.docs.map(d=>({...d.data(),id:d.id}));
  },
  async setMember(workspaceId,{uid,name,active=true},practiceName='Shared practice') {
   const user=owner(workspaceId);
   if(!safeWorkspaceId(uid)||uid===workspaceId||typeof name!=='string'||!name.trim()||name.length>200||typeof active!=='boolean')throw Object.assign(Error('Enter a valid account UID and name.'),{code:'invalid-member'});
   const batch=sdk.writeBatch(db);
   batch.set(sdk.doc(db,'workspaces',workspaceId,'members',uid),{role:'dietPlanGenerator',name:name.trim(),active,updatedBy:user.uid,updatedAt:sdk.serverTimestamp()});
   const directory=sdk.doc(db,'userWorkspaceAccess',uid,'workspaces',workspaceId);
   if(active)batch.set(directory,{name:String(practiceName||'Shared practice').slice(0,200)});else batch.delete(directory);
   await batch.commit();owner(workspaceId);
  }
 };
}
export async function initializeWorkspaceAccess() {
 const [{getApp},{getAuth},sdk]=await Promise.all([import('firebase/app'),import('firebase/auth'),import('firebase/firestore')]);
 const app=getApp();return createWorkspaceAccess(sdk.getFirestore(app),sdk,()=>getAuth(app).currentUser);
}
