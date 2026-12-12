const {test,after}=require('node:test');
const assert=require('node:assert/strict');
const req=require('node:module').createRequire(require('node:path').resolve('functions/package.json'));
const {initializeApp,deleteApp}=req('firebase-admin/app');
const {getFirestore,FieldValue,Timestamp}=req('firebase-admin/firestore');
if(!process.env.FIRESTORE_EMULATOR_HOST)throw Error('Use Firebase emulators only.');
const app=initializeApp({projectId:'demo-stepquest'});const db=getFirestore();
const day=new Date().toISOString().slice(0,10);
const uid='game-test';
const c=db.doc(`characters/${uid}`);
async function action(type,payload={},user=uid){
 const ref=db.collection(`users/${user}/actions`).doc();
 await ref.set({type,payload,status:'pending',createdAt:FieldValue.serverTimestamp()});
 for(let n=0;n<150;n++){
  const data=(await ref.get()).data();
  if(data.status!=='pending')return {...data,id:ref.id};
  await new Promise(resolve=>setTimeout(resolve,100));
 }
 throw Error('Server did not finish '+type);
}
after(()=>deleteApp(app));
test('Server handles steps, duplicate sync, quest claim, battles and guild rewards',async()=>{
 await c.set({ownerId:uid,name:'Demo Walker',avatar:'Walker',level:1,experience:0,strength:1,inventory:[],createdAt:FieldValue.serverTimestamp()});
 assert.equal((await action('quest',{maximum:3000,adaptive:true})).status,'done');
 assert.equal((await action('steps',{total:1000,day})).status,'done');
 assert.equal((await action('steps',{total:1000,day})).status,'done');
 assert.equal((await db.doc(`users/${uid}/days/${day}`).get()).data().steps,1000);
 assert.equal((await action('steps',{total:-1,day})).status,'error');
 assert.equal((await action('steps',{total:1000,day:'2000-01-01'})).status,'error');
 const claims=await Promise.all([action('claimQuest'),action('claimQuest')]);
 assert.equal(claims.filter(a=>a.status==='done').length,1);
 assert.equal((await c.get()).data().experience,50);
 assert.equal((await action('battle')).status,'done');
 assert.equal((await action('battle')).status,'done');
 assert.equal((await action('battle')).status,'error');
 assert.equal((await c.get()).data().experience,90);
 const guild=await action('createGuild',{name:'Test Guild'});assert.equal(guild.status,'done');
 const second='game-test-two';
 await db.doc(`characters/${second}`).set({ownerId:second,name:'Demo Runner',avatar:'Runner',level:1,experience:0,strength:1,inventory:[]});
 assert.equal((await action('joinGuild',{code:guild.id},second)).status,'done');
 assert.equal((await action('joinGuild',{code:guild.id},second)).status,'error');
 assert.equal((await action('steps',{total:1000,day})).status,'done');
 assert.equal((await db.doc(`guilds/${guild.id}/members/${uid}`).get()).data().contribution,0);
 // Simulate elapsed time so the rate guard allows another 1000 legitimate steps.
 await db.doc(`users/${uid}/days/${day}`).update({updatedAt:Timestamp.fromMillis(Date.now()-600000)});
 assert.equal((await action('steps',{total:2000,day})).status,'done');
 assert.equal((await db.doc(`guilds/${guild.id}/members/${uid}`).get()).data().contribution,1000);
 assert.equal((await action('steps',{total:10000,day},second)).status,'done');
 assert.equal((await action('claimGuild')).status,'done');
 assert.equal((await action('claimGuild')).status,'error');
 assert.equal((await c.get()).data().experience,140);
 assert.equal((await c.get()).data().level,2);
 console.log('Verified: server transactions, concurrent quest claims, duplicates, invalid dates/numbers, insufficient steps, guild contributions and one-time rewards.');
});
