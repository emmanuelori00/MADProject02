const {initializeApp} = require('firebase-admin/app');
const {getFirestore, FieldValue} = require('firebase-admin/firestore');
const {getMessaging} = require('firebase-admin/messaging');
const {onDocumentCreated} = require('firebase-functions/v2/firestore');
const {dayKey,whole,challenge,reward,encounter} = require('./game');
initializeApp();
const db = getFirestore();
const stamp = () => FieldValue.serverTimestamp();

// Clients submit commands. Only the server changes rewards, totals and membership.
exports.processAction = onDocumentCreated({document:'users/{uid}/actions/{id}',maxInstances:2}, async event => {
  const {uid,id} = event.params;
  const actionRef = event.data.ref;
  const day = dayKey();
  try {
    await db.runTransaction(async tx => {
      const actionSnap = await tx.get(actionRef);
      const a = actionSnap.data();
      if (!a || a.status !== 'pending') return;
      if (Date.now()-a.createdAt.toMillis() > 300000) throw Error('Request expired. Please try again.');
      const characterRef = db.doc(`characters/${uid}`);
      const dailyRef = db.doc(`users/${uid}/days/${day}`);
      const charSnap = await tx.get(characterRef);
      const dailySnap = await tx.get(dailyRef);
      if (!charSnap.exists) throw Error('Create a character first.');
      const c = charSnap.data();
      const d = dailySnap.data() || {steps:0,used:0,claimed:false,hasReading:false};
      const p = a.payload;
      let result = '';
      if (a.type === 'steps') {
        if (p.day !== day) throw Error('This reading belongs to another UTC day.');
        whole(p.total,0,50000);
        // Max daily total avoids duplicate syncs and double counting two phones.
        const total = Math.max(d.steps,p.total);
        if (dailySnap.exists && d.hasReading && total > d.steps) {
          const seconds = Math.max(0,(Date.now()-(d.updatedAt?.toMillis() || Date.now()))/1000);
          if (total-d.steps > Math.max(500,seconds*4)) throw Error('Step change too large. Wait and check the sensor.');
        }
        const delta = total-d.steps;
        if (c.guildId && delta>0) {
          const memberRef = db.doc(`guilds/${c.guildId}/members/${uid}`);
          const member = await tx.get(memberRef);
          if (member.exists) tx.update(memberRef,{contribution:FieldValue.increment(delta),updatedAt:stamp()});
        }
        tx.set(dailyRef,{...d,steps:total,hasReading:true,updatedAt:stamp()});
        result = `${total} steps saved for ${day}.`;
      } else if (a.type === 'quest') {
        if (d.goal !== undefined) result = 'Today’s quest is already saved.';
        else {
          const history = [];
          const wins = [];
          for(let offset=7;offset>=1;offset--) {
            const date=new Date(`${day}T00:00:00Z`); date.setUTCDate(date.getUTCDate()-offset);
            const old = await tx.get(db.doc(`users/${uid}/days/${dayKey(date)}`));
            history.push(old.exists && old.data().hasReading?old.data().steps:null);
            wins.push(old.exists && old.data().claimed === true);
          }
          const choice=challenge(history,c.level,wins,whole(p.maximum,1,10000),p.adaptive!==false);
          tx.set(dailyRef,{...d,goal:choice.goal,reason:choice.reason,backup:choice.backup,updatedAt:stamp()});
          result=`Today’s goal: ${choice.goal} steps. ${choice.reason}`;
        }
      } else if (a.type === 'claimQuest') {
        if (d.claimed) throw Error('Today’s quest was already claimed.');
        if (!d.goal || d.steps < d.goal) throw Error('Finish today’s saved goal first.');
        tx.update(characterRef,{...reward(c,50,'Quest badge'),updatedAt:stamp()});
        tx.update(dailyRef,{claimed:true,updatedAt:stamp()});
        result='Quest claimed: 50 experience.';
      } else if (a.type === 'battle') {
        const fight=encounter(c,d.steps,d.used);
        tx.update(characterRef,{...reward(c,fight.xp,fight.item),updatedAt:stamp()});
        tx.update(dailyRef,{used:d.used+fight.cost,updatedAt:stamp()});
        result=`Enemy strength ${fight.enemy}. ${fight.won?'Won':'Lost'}: ${fight.xp} experience. 500 steps used.`;
      } else if (a.type === 'createGuild') {
        if(c.guildId) throw Error('You already belong to a guild.');
        const name=String(p.name||'').trim();
        if(name.length<1 || name.length>30) throw Error('Use 1–30 letters for the guild name.');
        const guildRef=db.doc(`guilds/${id}`);
        tx.create(guildRef,{name,ownerId:uid,createdAt:stamp()});
        tx.create(guildRef.collection('members').doc(uid),{name:c.name,role:'owner',contribution:0,claimed:false,joinedAt:stamp()});
        tx.update(characterRef,{guildId:id,updatedAt:stamp()});
        result=`Guild created. Join code: ${id}`;
      } else if (a.type === 'joinGuild') {
        if(c.guildId) throw Error('You already belong to a guild.');
        const code=String(p.code||'');
        if(!/^[a-zA-Z0-9]{20}$/.test(code)) throw Error('Check the join code.');
        const guildRef=db.doc(`guilds/${code}`);
        const guild=await tx.get(guildRef);
        if(!guild.exists) throw Error('Guild not found.');
        tx.create(guildRef.collection('members').doc(uid),{name:c.name,role:'member',contribution:0,claimed:false,joinedAt:stamp()});
        tx.update(characterRef,{guildId:code,updatedAt:stamp()});
        tx.create(db.doc(`guilds/${code}/notices/${id}`),{text:'A player joined the guild.',createdAt:stamp()});
        result='Joined the guild. Only new steps count toward the guild.';
      } else if (a.type === 'claimGuild') {
        if(!c.guildId) throw Error('Join a guild first.');
        const memberRef=db.doc(`guilds/${c.guildId}/members/${uid}`);
        const member=await tx.get(memberRef);
        const members=await tx.get(db.collection(`guilds/${c.guildId}/members`));
        const total=members.docs.reduce((sum,row)=>sum+row.data().contribution,0);
        if(!member.exists || member.data().claimed) throw Error('Guild reward already claimed.');
        if(total<10000 || member.data().contribution<500) throw Error('The guild needs 10000 steps and you need 500 contributed steps.');
        tx.update(memberRef,{claimed:true});
        tx.update(characterRef,{...reward(c,50,'Guild badge'),updatedAt:stamp()});
        result='Guild reward claimed: 50 experience.';
      } else throw Error('Unknown action.');
      tx.update(actionRef,{status:'done',result,finishedAt:stamp()});
    });
  } catch(error) {
    // Recheck status so a duplicate delivery cannot replace an earlier success.
    await db.runTransaction(async tx=>{
      const current=await tx.get(actionRef);
      if(current.data()?.status==='pending') tx.update(actionRef,{status:'error',result:error.message,finishedAt:stamp()});
    });
  }
});

// A separate Firestore trigger sends a public, non-personal guild alert.
exports.guildNotice = onDocumentCreated({document:'guilds/{guild}/notices/{id}',maxInstances:2}, async event => {
  if(process.env.FUNCTIONS_EMULATOR === 'true') {
    await event.data.ref.update({delivery:'emulator: push delivery not tested'});
    return;
  }
  await getMessaging().send({topic:`guild_${event.params.guild}`,notification:{title:'StepQuest',body:'Your guild has an update.'},data:{screen:'guild',noticeId:event.params.id,guildId:event.params.guild}});
  await event.data.ref.update({delivery:'sent',sentAt:stamp()});
});
