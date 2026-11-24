import {initializeApp} from 'firebase-admin/app';
import {getAuth} from 'firebase-admin/auth';
import {getFirestore,FieldValue} from 'firebase-admin/firestore';
import {onCall,HttpsError} from 'firebase-functions/v2/https';
import {provisionAssociate} from './owner-service.js';
initializeApp();
const options={region:'us-central1',maxInstances:3};
const createGenerator=async request=>{
 if(!request.auth)throw new HttpsError('unauthenticated','Sign in as the practice owner.');
 try{return await provisionAssociate({actorId:request.auth.uid,data:request.data||{},db:getFirestore(),auth:getAuth(),timestamp:()=>FieldValue.serverTimestamp()});}
 catch(error){
  if(error.code==='auth/email-already-exists')throw new HttpsError('already-exists','This email already has a login. Use Connect an existing account to grant access.');
  if(['invalid-argument','permission-denied'].includes(error.code))throw new HttpsError(error.code,error.message);
  throw new HttpsError('internal','Could not create the generator login. No password was stored in practice records.');
 }
};
export const createDietPlanGenerator=onCall(options,createGenerator);
// Legacy endpoint alias; updated clients accept both stored role names.
export const createSalesAssociate=onCall(options,createGenerator);
