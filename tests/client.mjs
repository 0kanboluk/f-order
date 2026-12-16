// TEST CLIENT ONLY. No Node process is used by the deployed mobile application.
import {initializeTestEnvironment} from '@firebase/rules-unit-testing';
import {readFileSync} from 'node:fs';
import {doc,getDoc,setDoc,runTransaction,serverTimestamp,increment,Timestamp} from 'firebase/firestore';
export const projectId='demo-forder-spark';
export function emulatorOnly() {
  if (!process.env.FIRESTORE_EMULATOR_HOST) throw Error('Run with firebase emulators:exec --project demo-forder-spark. Production testing is disabled.');
}
export async function environment(){
  emulatorOnly();
  return initializeTestEnvironment({projectId,firestore:{rules:readFileSync(new URL('../firestore.rules',import.meta.url),'utf8')}});
}
export const contact={name:'Test student',phone:'+905551234567',block:'A',room:'304'};
export const profile={...contact,active:true,bannedAt:null,banMatch:null,noShowCount:0};
export const user=(db,id)=>doc(db,'users',id);
export const match=(db,id)=>doc(db,'matches',id);
export const roster=(db,id,uid)=>doc(db,'matches',id,'contacts',uid);
export const report=(db,id,target)=>doc(db,'matches',id,'reports',target);
export const message=(db,id,msg)=>doc(db,'matches',id,'messages',msg);
export function futureSlot(){const now=new Date();return Date.UTC(now.getUTCFullYear(),now.getUTCMonth(),now.getUTCDate()+1,13);}
export function slot(start,regular=[],subs=[]){return {start:Timestamp.fromMillis(start),end:Timestamp.fromMillis(start+3600000),regular,subs};}
export async function fixture(env,ids,matchId,matchData){
  await env.withSecurityRulesDisabled(async c=>{
    const db=c.firestore();
    await Promise.all(ids.map(id=>setDoc(user(db,id),profile)));
    if(matchData){await setDoc(match(db,matchId),matchData);await Promise.all([...matchData.regular,...matchData.subs].map(id=>setDoc(roster(db,matchId,id),contact)));}
  });
}
export async function book(db,id,uid,action='book'){
  return runTransaction(db,async tx=>{
    const p=(await tx.get(user(db,uid))).data(), m=(await tx.get(match(db,id))).data();
    if(!p.active)throw Error('inactive');
    const regular=[...m.regular],subs=[...m.subs];
    if(action==='book'){
      if(p.bannedAt && p.bannedAt.toMillis()+7*86400000>Date.now())throw Error('banned');
      if(regular.includes(uid)||subs.includes(uid))throw Error('duplicate');
      if(Date.now()>=m.start.toMillis())throw Error('started');
      if(regular.length<14)regular.push(uid);else if(subs.length<2)subs.push(uid);else throw Error('full');
      tx.set(roster(db,id,uid),Object.fromEntries(Object.keys(contact).map(k=>[k,p[k]])));
    }else{
      if(Date.now()>m.start.toMillis()-900000)throw Error('late');
      if(regular.includes(uid)){regular.splice(regular.indexOf(uid),1);if(subs.length)regular.push(subs.shift());}
      else if(subs.includes(uid))subs.splice(subs.indexOf(uid),1);else throw Error('unbooked');
      tx.delete(roster(db,id,uid));
    }
    tx.update(match(db,id),{regular,subs});
    return regular.includes(uid)?'regular':subs.includes(uid)?'substitute':'cancelled';
  },{maxAttempts:5});
}
export async function submitReport(db,id,uid,target){
  return runTransaction(db,async tx=>{
    const m=(await tx.get(match(db,id))).data();
    const ref=report(db,id,target), old=await tx.get(ref);
    const reporters=old.exists()?[...old.data().reporters]:[];
    if(uid===target||!m.regular.includes(uid)||!m.regular.includes(target)||reporters.includes(uid))throw Error('invalid report');
    reporters.push(uid);tx.set(ref,{reporters});
    if(reporters.length===4)tx.update(user(db,target),{bannedAt:serverTimestamp(),banMatch:id,noShowCount:increment(1)});
  });
}
export const chat=(uid,end,text='hello')=>({uid,name:contact.name,room:'A-304',text,createdAt:serverTimestamp(),expiresAt:end});
