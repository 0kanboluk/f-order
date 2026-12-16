# Shared Firestore contract (Spark)
Use the same Firebase project and Firebase Auth UID across all modules. Existing Spark documents are compatible; no migration needed if the team uses these exact fields.

- `users/{uid}`: name, phone (international format), block, room (all strings); active (boolean); bannedAt (timestamp or null), banMatch (string or null), noShowCount (integer).
- `matches/{matchId}`: document ID is kickoff epoch milliseconds as a decimal string; start/end Firestore timestamps (one hour apart); regular/subs ordered lists of UID strings (14 and 2 max). Existing slot creation rules use Istanbul 16:00–00:00 and an eight-day horizon.
- `matches/{matchId}/contacts/{uid}`: name, phone, block, room, copied from own user profile atomically with booking; delete atomically on cancellation. No unrestricted listing.
- `matches/{matchId}/messages/{autoId}`: uid, name, room (`block-room`), text (1–500 characters), createdAt (server timestamp), expiresAt (exact match end timestamp).
- `matches/{matchId}/reports/{targetUid}`: reporters (ordered list of unique regular UID strings). Fourth report and user ban update must be atomic.
- `admins/{uid}`: enabled (boolean true). Grant through trusted Firebase console only. Proposed rule now checks enabled rather than document existence; align teammate admin visibility with this.

Rules are a shared team-owned file. Do not replace an independently changed rules file blindly. Booking/identity sections are carried over from Spark prototype, not independently certified. Default deny; rules enforce membership and server time, not client UI. No RTDB, functions, billing or background scheduler. Chat is readable by admins for cleanup, and by active members before match end. Client timer closes the screen; no guarantee of remote erasure of cached/copied data. Disable persistent Firestore cache at app initialization if privacy policy requires it; consult team before changing shared settings. Administrator must manually purge expired messages; no unattended deletion on Spark. Latest 100 messages displayed (no pagination in this module).
