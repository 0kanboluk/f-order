"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
exports.loginPin = exports.registerPin = void 0;
const node_crypto_1 = require("node:crypto");
const node_util_1 = require("node:util");
const auth_1 = require("firebase-admin/auth");
const firestore_1 = require("firebase-admin/firestore");
const params_1 = require("firebase-functions/params");
const https_1 = require("firebase-functions/v2/https");
const pepper = (0, params_1.defineSecret)("PIN_PEPPER");
const options = { region: "europe-west3", secrets: [pepper], concurrency: 4, maxInstances: 10,
    enforceAppCheck: process.env.FUNCTIONS_EMULATOR !== "true" };
const derive = (0, node_util_1.promisify)(node_crypto_1.scrypt);
const digest = (value) => (0, node_crypto_1.createHash)("sha256").update(value).digest("hex");
const invalid = () => new https_1.HttpsError("unauthenticated", "Ad soyad veya PIN hatalı.");
function validate(input, register) {
    const data = input;
    const keys = register ? ["fullName", "password", "roomNumber", "phoneNumber"] : ["fullName", "password"];
    if (!data || typeof data !== "object" || Array.isArray(data) ||
        Object.keys(data).length !== keys.length || keys.some(k => typeof data[k] !== "string")) {
        throw new https_1.HttpsError("invalid-argument", "Eksik veya geçersiz alan.");
    }
    const password = data.password;
    if (!/^[0-9]{6}$/.test(password)) {
        throw new https_1.HttpsError("invalid-argument", "PIN tam olarak 6 rakam olmalıdır.");
    }
    const fullName = data.fullName.normalize("NFKC").trim().replace(/\s+/gu, " ");
    if (fullName.length > 100 || !/^[\p{L}][\p{L}\p{M} .’'-]*$/u.test(fullName)) {
        throw new https_1.HttpsError("invalid-argument", "Geçerli bir ad soyad girin.");
    }
    const id = digest(fullName.toLocaleLowerCase("tr-TR").normalize("NFC"));
    const roomNumber = register ? data.roomNumber.trim() : "";
    let phoneNumber = register ? data.phoneNumber.replace(/[\s()-]/g, "") : "";
    if (/^(?:0|90)?5\d{9}$/.test(phoneNumber))
        phoneNumber = "+90" + phoneNumber.slice(-10);
    if (register && (!roomNumber || roomNumber.length > 100 || /[\p{C}]/u.test(roomNumber) ||
        !/^\+[1-9]\d{7,14}$/.test(phoneNumber))) {
        throw new https_1.HttpsError("invalid-argument", "Oda veya telefon numarası geçersiz.");
    }
    return { id, fullName, roomNumber, phoneNumber, password };
}
// Count attempts before verification, including parallel requests.
async function throttle(key, max) {
    const db = (0, firestore_1.getFirestore)();
    const ref = db.collection("pinAttempts").doc(key);
    await db.runTransaction(async (tx) => {
        const old = (await tx.get(ref)).data();
        const now = Date.now();
        const active = old && old.expiresAt.toMillis() > now;
        const count = active ? old.count + 1 : 1;
        if (count > max)
            throw new https_1.HttpsError("resource-exhausted", "Çok fazla deneme. 15 dakika sonra tekrar deneyin.");
        tx.set(ref, { count, expiresAt: active ? old.expiresAt : firestore_1.Timestamp.fromMillis(now + 900000) });
    });
}
async function verifier(pin, salt) {
    const secret = pepper.value();
    if (!secret || secret.length < 32)
        throw new https_1.HttpsError("internal", "PIN yapılandırması eksik.");
    const input = (0, node_crypto_1.createHmac)("sha256", secret).update(pin).digest();
    return await derive(input, salt, 32);
}
async function session(uid) {
    return { token: await (0, auth_1.getAuth)().createCustomToken(uid, { pinSession: true }) };
}
exports.registerPin = (0, https_1.onCall)(options, async (req) => {
    const { id, fullName, roomNumber, phoneNumber, password } = validate(req.data, true);
    await throttle("register-" + digest(req.rawRequest.ip || "unknown"), 20);
    const db = (0, firestore_1.getFirestore)();
    const ref = db.collection("pinAccounts").doc(id);
    const uid = (0, node_crypto_1.randomUUID)();
    const salt = (0, node_crypto_1.randomBytes)(16).toString("hex");
    const hash = (await verifier(password, salt)).toString("hex");
    // Sign first so an IAM failure cannot leave a new name reserved.
    const result = await session(uid);
    await db.runTransaction(async (tx) => {
        if ((await tx.get(ref)).exists) {
            throw new https_1.HttpsError("already-exists", "Bu ad soyad zaten kayıtlı. Giriş yapın veya yöneticiye başvurun.");
        }
        tx.create(ref, { uid, salt, hash });
        tx.create(db.doc("users/" + uid), { fullName, roomNumber, phoneNumber, isActive: true,
            banUntil: null, banMatch: null, noShowCount: 0, createdAt: firestore_1.FieldValue.serverTimestamp() });
    });
    return result;
});
exports.loginPin = (0, https_1.onCall)(options, async (req) => {
    const { id, password } = validate(req.data, false);
    await throttle("login-" + digest(req.rawRequest.ip || "unknown"), 60);
    const db = (0, firestore_1.getFirestore)();
    const account = (await db.collection("pinAccounts").doc(id).get()).data();
    if (account)
        await throttle("user-" + id, 6);
    const candidate = await verifier(password, account?.salt ?? id.slice(0, 32));
    if (!account || !(0, node_crypto_1.timingSafeEqual)(candidate, Buffer.from(account.hash, "hex")))
        throw invalid();
    const profile = await db.doc("users/" + account.uid).get();
    if (profile.get("isActive") !== true)
        throw invalid();
    const result = await session(account.uid);
    await db.doc("pinAttempts/user-" + id).delete();
    return result;
});
//# sourceMappingURL=pin.js.map