import {createHash, createHmac, randomBytes, randomUUID, scrypt, timingSafeEqual} from "node:crypto";
import {promisify} from "node:util";
import {getAuth} from "firebase-admin/auth";
import {FieldValue, getFirestore, Timestamp} from "firebase-admin/firestore";
import {defineSecret} from "firebase-functions/params";
import {HttpsError, onCall} from "firebase-functions/v2/https";

const pepper = defineSecret("PIN_PEPPER");
const options = {region: "europe-west3", secrets: [pepper], concurrency: 4, maxInstances: 10,
  enforceAppCheck: process.env.FUNCTIONS_EMULATOR !== "true"};
const derive = promisify(scrypt);
const digest = (value: string) => createHash("sha256").update(value).digest("hex");
const invalid = () => new HttpsError("unauthenticated", "Ad soyad veya PIN hatalı.");

function validate(input: unknown, register: boolean) {
  const data = input as Record<string, unknown>;
  const keys = register ? ["fullName", "password", "roomNumber", "phoneNumber"] : ["fullName", "password"];
  if (!data || typeof data !== "object" || Array.isArray(data) ||
      Object.keys(data).length !== keys.length || keys.some(k => typeof data[k] !== "string")) {
    throw new HttpsError("invalid-argument", "Eksik veya geçersiz alan.");
  }
  const password = data.password as string;
  if (!/^[0-9]{6}$/.test(password)) {
    throw new HttpsError("invalid-argument", "PIN tam olarak 6 rakam olmalıdır.");
  }
  const fullName = (data.fullName as string).normalize("NFKC").trim().replace(/\s+/gu, " ");
  if (fullName.length > 100 || !/^[\p{L}][\p{L}\p{M} .’'-]*$/u.test(fullName)) {
    throw new HttpsError("invalid-argument", "Geçerli bir ad soyad girin.");
  }
  const id = digest(fullName.toLocaleLowerCase("tr-TR").normalize("NFC"));
  const roomNumber = register ? (data.roomNumber as string).trim() : "";
  let phoneNumber = register ? (data.phoneNumber as string).replace(/[\s()-]/g, "") : "";
  if (/^(?:0|90)?5\d{9}$/.test(phoneNumber)) phoneNumber = "+90" + phoneNumber.slice(-10);
  if (register && (!roomNumber || roomNumber.length > 100 || /[\p{C}]/u.test(roomNumber) ||
      !/^\+[1-9]\d{7,14}$/.test(phoneNumber))) {
    throw new HttpsError("invalid-argument", "Oda veya telefon numarası geçersiz.");
  }
  return {id, fullName, roomNumber, phoneNumber, password};
}

// Count attempts before verification, including parallel requests.
async function throttle(key: string, max: number) {
  const db = getFirestore();
  const ref = db.collection("pinAttempts").doc(key);
  await db.runTransaction(async tx => {
    const old = (await tx.get(ref)).data();
    const now = Date.now();
    const active = old && old.expiresAt.toMillis() > now;
    const count = active ? old.count + 1 : 1;
    if (count > max) throw new HttpsError("resource-exhausted", "Çok fazla deneme. 15 dakika sonra tekrar deneyin.");
    tx.set(ref, {count, expiresAt: active ? old.expiresAt : Timestamp.fromMillis(now + 900000)});
  });
}

async function verifier(pin: string, salt: string) {
  const secret = pepper.value();
  if (!secret || secret.length < 32) throw new HttpsError("internal", "PIN yapılandırması eksik.");
  const input = createHmac("sha256", secret).update(pin).digest();
  return await derive(input, salt, 32) as Buffer;
}

async function session(uid: string) {
  return {token: await getAuth().createCustomToken(uid, {pinSession: true})};
}

export const registerPin = onCall(options, async req => {
  const {id, fullName, roomNumber, phoneNumber, password} = validate(req.data, true);
  await throttle("register-" + digest(req.rawRequest.ip || "unknown"), 20);
  const db = getFirestore();
  const ref = db.collection("pinAccounts").doc(id);
  const uid = randomUUID();
  const salt = randomBytes(16).toString("hex");
  const hash = (await verifier(password, salt)).toString("hex");
  // Sign first so an IAM failure cannot leave a new name reserved.
  const result = await session(uid);
  await db.runTransaction(async tx => {
    if ((await tx.get(ref)).exists) {
      throw new HttpsError("already-exists", "Bu ad soyad zaten kayıtlı. Giriş yapın veya yöneticiye başvurun.");
    }
    tx.create(ref, {uid, salt, hash});
    tx.create(db.doc("users/" + uid), {fullName, roomNumber, phoneNumber, isActive:true,
      banUntil:null, banMatch:null, noShowCount:0, createdAt:FieldValue.serverTimestamp()});
  });
  return result;
});

export const loginPin = onCall(options, async req => {
  const {id, password} = validate(req.data, false);
  await throttle("login-" + digest(req.rawRequest.ip || "unknown"), 60);
  const db = getFirestore();
  const account = (await db.collection("pinAccounts").doc(id).get()).data();
  if (account) await throttle("user-" + id, 6);
  const candidate = await verifier(password, account?.salt ?? id.slice(0, 32));
  if (!account || !timingSafeEqual(candidate, Buffer.from(account.hash, "hex"))) throw invalid();
  const profile = await db.doc("users/" + account.uid).get();
  if (profile.get("isActive") !== true) throw invalid();
  const result = await session(account.uid);
  await db.doc("pinAttempts/user-" + id).delete();
  return result;
});
