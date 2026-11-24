const validId=id=>typeof id==='string'&&/^[A-Za-z0-9_-]{1,128}$/.test(id);
export function validateAssociate(data){
 if(!validId(data.workspaceId)||typeof data.name!=='string'||!data.name.trim()||data.name.length>120||typeof data.email!=='string'||data.email.length>254||!/^\S+@\S+\.\S+$/.test(data.email)||typeof data.password!=='string'||data.password.length<12||data.password.length>128)throw Object.assign(Error('Enter a valid name, email and temporary password of 12–128 characters.'),{code:'invalid-argument'});
 return {workspaceId:data.workspaceId,name:data.name.trim(),email:data.email.trim(),password:data.password};
}
// Admin SDK operations are injected so ownership and rollback are testable.
export async function provisionAssociate({actorId,data,db,auth,timestamp}){
 const input=validateAssociate(data);
 if(!actorId||actorId!==input.workspaceId)throw Object.assign(Error('Only the practice owner can create generator accounts.'),{code:'permission-denied'});
 const root=await db.doc('workspaces/'+input.workspaceId).get();
 if(!root.exists||root.data().ownerId!==actorId)throw Object.assign(Error('Practice ownership could not be verified.'),{code:'permission-denied'});
 const user=await auth.createUser({email:input.email,password:input.password,displayName:input.name,emailVerified:false});
 try{
  // Recheck ownership after account creation, before publishing membership.
  await db.runTransaction(async tx=>{
   const workspace=await tx.get(db.doc('workspaces/'+input.workspaceId));
   if(workspace.data()?.ownerId!==actorId)throw Object.assign(Error('Ownership changed.'),{code:'permission-denied'});
   const base='workspaces/'+input.workspaceId;
   tx.set(db.doc(base+'/members/'+user.uid),{role:'dietPlanGenerator',name:input.name,active:true,updatedBy:actorId,updatedAt:timestamp()});
   tx.set(db.doc('userWorkspaceAccess/'+user.uid+'/workspaces/'+input.workspaceId),{name:'Shared practice'});
   tx.set(db.doc(base+'/employees/'+user.uid),{workspaceId:input.workspaceId,id:user.uid,schemaVersion:1,createdBy:actorId,updatedBy:actorId,createdAt:timestamp(),updatedAt:timestamp(),revision:1,active:true,payload:{id:user.uid,name:input.name,jobTitle:'Diet plan generator',manager:actorId,email:input.email,phone:'',startOn:new Date().toISOString().slice(0,10),status:'Active',clientIds:[]}});
  });
 }catch(error){try{await auth.deleteUser(user.uid);}catch{/* Do not expose or log the password. Membership is not granted on failure. */}throw error;}
 return {uid:user.uid,email:input.email,name:input.name};
}
