"use strict";
var __createBinding = (this && this.__createBinding) || (Object.create ? (function(o, m, k, k2) {
    if (k2 === undefined) k2 = k;
    var desc = Object.getOwnPropertyDescriptor(m, k);
    if (!desc || ("get" in desc ? !m.__esModule : desc.writable || desc.configurable)) {
      desc = { enumerable: true, get: function() { return m[k]; } };
    }
    Object.defineProperty(o, k2, desc);
}) : (function(o, m, k, k2) {
    if (k2 === undefined) k2 = k;
    o[k2] = m[k];
}));
var __setModuleDefault = (this && this.__setModuleDefault) || (Object.create ? (function(o, v) {
    Object.defineProperty(o, "default", { enumerable: true, value: v });
}) : function(o, v) {
    o["default"] = v;
});
var __importStar = (this && this.__importStar) || (function () {
    var ownKeys = function(o) {
        ownKeys = Object.getOwnPropertyNames || function (o) {
            var ar = [];
            for (var k in o) if (Object.prototype.hasOwnProperty.call(o, k)) ar[ar.length] = k;
            return ar;
        };
        return ownKeys(o);
    };
    return function (mod) {
        if (mod && mod.__esModule) return mod;
        var result = {};
        if (mod != null) for (var k = ownKeys(mod), i = 0; i < k.length; i++) if (k[i] !== "default") __createBinding(result, mod, k[i]);
        __setModuleDefault(result, mod);
        return result;
    };
})();
Object.defineProperty(exports, "__esModule", { value: true });
exports.loginPin = exports.registerPin = exports.notifyPromotedSubstitute = void 0;
const app_1 = require("firebase-admin/app");
const firestore_1 = require("firebase-admin/firestore");
const messaging_1 = require("firebase-admin/messaging");
const firestore_2 = require("firebase-functions/v2/firestore");
const logger = __importStar(require("firebase-functions/logger"));
(0, app_1.initializeApp)();
const db = (0, firestore_1.getFirestore)();
const messaging = (0, messaging_1.getMessaging)();
const PITCH_UTC_OFFSET_MS = 3 * 60 * 60 * 1000;
function formatPitchKickoff(startTime) {
    if (!startTime)
        return "your upcoming match";
    const local = new Date(startTime.toMillis() + PITCH_UTC_OFFSET_MS);
    const hh = String(local.getUTCHours()).padStart(2, "0");
    const mm = String(local.getUTCMinutes()).padStart(2, "0");
    return `${hh}:${mm}`;
}
/**
 * Activity Diagram AD-02:
 * When a regular player cancels and the first substitute in the FIFO queue is
 * promoted to REGULAR inside the booking transaction, notify the promoted
 * player via Firebase Cloud Messaging.
 */
exports.notifyPromotedSubstitute = (0, firestore_2.onDocumentUpdated)({ document: "match_slots/{matchId}/roster/{userId}", region: "europe-west3" }, async (event) => {
    const before = event.data?.before.data();
    const after = event.data?.after.data();
    if (!before || !after)
        return;
    const wasPromoted = before.status === "BOOKED" &&
        before.playerType === "SUBSTITUTE" &&
        after.playerType === "REGULAR" &&
        after.status === "BOOKED";
    if (!wasPromoted)
        return;
    const { matchId, userId } = event.params;
    // One inbox entry per event, even when Firestore retries delivery.
    const inbox = db.collection("users").doc(userId)
        .collection("notifications").doc(event.id);
    await db.runTransaction(async (tx) => {
        if ((await tx.get(inbox)).exists)
            return;
        tx.create(inbox, {
            type: "SUBSTITUTE_PROMOTED",
            matchId,
            matchStartTime: after.matchStartTime,
            createdAt: firestore_1.FieldValue.serverTimestamp(),
            readAt: null,
        });
    });
    // FCM has no local emulator. Never send real push during emulator tests.
    if (process.env.FUNCTIONS_EMULATOR || process.env.FIRESTORE_EMULATOR_HOST)
        return;
    const tokenDoc = await db.collection("fcm_tokens").doc(userId).get();
    const tokens = tokenDoc.data()?.tokens ?? [];
    if (tokens.length === 0) {
        logger.info("No FCM tokens registered for promoted substitute", {
            matchId,
            userId,
        });
        return;
    }
    const kickoff = formatPitchKickoff(after.matchStartTime);
    const response = await messaging.sendEachForMulticast({
        tokens,
        notification: {
            title: "You are promoted to Regular Squad!",
            body: `A spot opened for the ${kickoff} match. Arrive 10 minutes before kickoff.`,
        },
        data: {
            type: "SUBSTITUTE_PROMOTED",
            matchId,
        },
    });
    // Prune invalid or expired device tokens.
    const invalidTokens = [];
    response.responses.forEach((res, idx) => {
        if (!res.success) {
            const code = res.error?.code;
            if (code === "messaging/invalid-registration-token" ||
                code === "messaging/registration-token-not-registered") {
                invalidTokens.push(tokens[idx]);
            }
        }
    });
    if (invalidTokens.length > 0) {
        await db
            .collection("fcm_tokens")
            .doc(userId)
            .update({
            tokens: firestore_1.FieldValue.arrayRemove(...invalidTokens),
        });
    }
    logger.info("Sent substitute promotion notification", {
        matchId,
        userId,
        sent: response.successCount,
        failed: response.failureCount,
    });
});
var pin_1 = require("./pin");
Object.defineProperty(exports, "registerPin", { enumerable: true, get: function () { return pin_1.registerPin; } });
Object.defineProperty(exports, "loginPin", { enumerable: true, get: function () { return pin_1.loginPin; } });
//# sourceMappingURL=index.js.map