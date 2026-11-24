import {bounded} from './firestore-workspace.js';
export async function initializeBusinessService(){
 const [{getApp},{getAuth},sdk,functions]=await Promise.all([import('firebase/app'),import('firebase/auth'),import('firebase/firestore'),import('firebase/functions')]);
 const app=getApp(),db=sdk.getFirestore(app);
 return {
  async usage(workspaceId,role){
   const uid=getAuth(app).currentUser?.uid;if(!uid)throw Error('Sign in first.');
   let ref=sdk.collection(db,'workspaces',workspaceId,'usageEvents');
   if(role!=='owner')ref=sdk.query(ref,sdk.where('payload.actorId','==',uid));
   const snapshot=await bounded(sdk.getDocs(ref));
   if(getAuth(app).currentUser?.uid!==uid)throw Error('Account changed.');
   return snapshot.docs.filter(d=>d.data().active!==false).map(d=>({...d.data().payload,id:d.id}));
  },
  async createAssociate(data){
   const call=functions.httpsCallable(functions.getFunctions(app,'us-central1'),'createDietPlanGenerator');
   return (await bounded(call(data))).data;
  }
 };
}
