import { initializeApp } from "firebase-admin/app";
import { FieldValue, getFirestore, Timestamp } from "firebase-admin/firestore";
import { getMessaging } from "firebase-admin/messaging";
import { onDocumentUpdated } from "firebase-functions/v2/firestore";
import * as logger from "firebase-functions/logger";

initializeApp();

const db = getFirestore();
const messaging = getMessaging();

const PITCH_UTC_OFFSET_MS = 3 * 60 * 60 * 1000;

function formatPitchKickoff(startTime: Timestamp | undefined): string {
  if (!startTime) return "your upcoming match";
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
export const notifyPromotedSubstitute = onDocumentUpdated(
  {document: "match_slots/{matchId}/roster/{userId}", region: "europe-west3"},
  async (event) => {
    const before = event.data?.before.data();
    const after = event.data?.after.data();
    if (!before || !after) return;

    const wasPromoted =
      before.status === "BOOKED" &&
      before.playerType === "SUBSTITUTE" &&
      after.playerType === "REGULAR" &&
      after.status === "BOOKED";

    if (!wasPromoted) return;

    const { matchId, userId } = event.params;
    // One inbox entry per event, even when Firestore retries delivery.
    const inbox = db.collection("users").doc(userId)
      .collection("notifications").doc(event.id);
    await db.runTransaction(async tx => {
      if ((await tx.get(inbox)).exists) return;
      tx.create(inbox, {
        type: "SUBSTITUTE_PROMOTED",
        matchId,
        matchStartTime: after.matchStartTime,
        createdAt: FieldValue.serverTimestamp(),
        readAt: null,
      });
    });
    // FCM has no local emulator. Never send real push during emulator tests.
    if (process.env.FUNCTIONS_EMULATOR || process.env.FIRESTORE_EMULATOR_HOST) return;

    const tokenDoc = await db.collection("fcm_tokens").doc(userId).get();
    const tokens = (tokenDoc.data()?.tokens as string[] | undefined) ?? [];

    if (tokens.length === 0) {
      logger.info("No FCM tokens registered for promoted substitute", {
        matchId,
        userId,
      });
      return;
    }

    const kickoff = formatPitchKickoff(after.matchStartTime as Timestamp | undefined);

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
    const invalidTokens: string[] = [];
    response.responses.forEach((res, idx) => {
      if (!res.success) {
        const code = res.error?.code;
        if (
          code === "messaging/invalid-registration-token" ||
          code === "messaging/registration-token-not-registered"
        ) {
          invalidTokens.push(tokens[idx]);
        }
      }
    });

    if (invalidTokens.length > 0) {
      await db
        .collection("fcm_tokens")
        .doc(userId)
        .update({
          tokens: FieldValue.arrayRemove(...invalidTokens),
        });
    }

    logger.info("Sent substitute promotion notification", {
      matchId,
      userId,
      sent: response.successCount,
      failed: response.failureCount,
    });
  }
);
export {registerPin, loginPin} from "./pin";
