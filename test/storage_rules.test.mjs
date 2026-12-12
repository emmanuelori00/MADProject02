import {readFileSync} from 'node:fs';
import {before,after,test} from 'node:test';
import {initializeTestEnvironment,assertSucceeds,assertFails} from '@firebase/rules-unit-testing';
import {ref,uploadBytes,getBytes} from 'firebase/storage';
let env;
before(async()=>{env=await initializeTestEnvironment({projectId:'demo-stepquest',storage:{rules:readFileSync('storage.rules','utf8')}});});
after(()=>env.cleanup());
test('Owner can upload and download a small profile image',async()=>{
 const file=ref(env.authenticatedContext('owner').storage(),'avatars/owner/profile.jpg');
 await assertSucceeds(uploadBytes(file,new Uint8Array([255,216,255,217]),{contentType:'image/jpeg'}));
 await assertSucceeds(getBytes(file));
});
test('Other users and signed-out users cannot access private photos',async()=>{
 for(const context of [env.authenticatedContext('other'),env.unauthenticatedContext()]){
  const file=ref(context.storage(),'avatars/owner/profile.jpg');
  await assertFails(getBytes(file));
  await assertFails(uploadBytes(file,new Uint8Array([1]),{contentType:'image/jpeg'}));
 }
});
test('Reject wrong type and files at the 2MB limit',async()=>{
 const file=ref(env.authenticatedContext('owner').storage(),'avatars/owner/profile.jpg');
 await assertFails(uploadBytes(file,new Uint8Array([1]),{contentType:'text/plain'}));
 await assertFails(uploadBytes(file,new Uint8Array(2*1024*1024),{contentType:'image/jpeg'}));
});
