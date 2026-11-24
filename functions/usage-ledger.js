const safeId=id=>typeof id==='string'&&/^[A-Za-z0-9_-]{1,128}$/.test(id);
const nonnegative=n=>Number.isSafeInteger(n)&&n>=0;
export function validateUsage(event){
 if(!safeId(event.workspaceId)||!safeId(event.actorId)||!safeId(event.generationId)||!safeId(event.attemptId)||!(event.planId===''||safeId(event.planId))||!['Standard','Pro','Plus'].includes(event.model)||typeof event.providerModel!=='string'||!event.providerModel||event.providerModel.length>200||!nonnegative(event.inputTokens)||!nonnegative(event.outputTokens)||!nonnegative(event.cachedInputTokens)||event.cachedInputTokens>event.inputTokens||!nonnegative(event.credits)||!['Completed','Failed','Cancelled'].includes(event.status)||!Number.isFinite(Date.parse(event.at))||(event.status==='Completed'&&!event.planId))throw Error('Invalid provider usage event.');
 return {actorId:event.actorId,generationId:event.generationId,attemptId:event.attemptId,planId:event.planId,model:event.model,providerModel:event.providerModel,inputTokens:event.inputTokens,outputTokens:event.outputTokens,cachedInputTokens:event.cachedInputTokens,credits:event.credits,status:event.status,at:new Date(event.at).toISOString()};
}
// SERVER ONLY. Call from the trusted generation worker using provider response
// usage and the authenticated job actor, never usage values posted by the client.
// A separate attempt ID preserves paid retries while deduplicating redelivery.
export async function recordGenerationUsage(db,event,timestamp){
 const payload=validateUsage(event);
 const id=event.generationId+'_'+event.attemptId;
 if(id.length>250)throw Error('Usage event ID too long.');
 const ref=db.doc(`workspaces/${event.workspaceId}/usageEvents/${id}`);
 return db.runTransaction(async tx=>{
  const existing=await tx.get(ref);
  if(existing.exists){if(JSON.stringify(existing.data().payload)!==JSON.stringify(payload))throw Error('Conflicting usage event.');return false;}
  tx.create(ref,{id,workspaceId:event.workspaceId,schemaVersion:1,createdBy:'generation-service',createdAt:timestamp(),updatedAt:timestamp(),revision:1,active:true,payload});
  return true;
 });
}
