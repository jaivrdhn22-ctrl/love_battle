const functions = require("firebase-functions");
const admin = require("firebase-admin");

admin.initializeApp();
const db = admin.firestore();

function clamp(score) {
  if (score > 1000) return 1000;
  if (score < 50) return 50;
  return score;
}

function isValidUid(uid) {
  return typeof uid === "string" && uid.trim().length > 10;
}

// 🔥 ACTIVITY EVENT
exports.userActive = functions.https.onCall(async (data, context) => {
  try {
    if (!data || !isValidUid(data.uid)) {
      console.log("userActive skipped: invalid uid");
      return { success: false };
    }

    const uid = data.uid;

    const userRef = db.collection("users").doc(uid);
    const snap = await userRef.get();
    if (!snap.exists) return { success: false };

    const algo = snap.data().algo || {};
    let activity = algo.activityScore || 500;

    activity += 2;
    activity = clamp(activity);

    await userRef.update({
      "algo.activityScore": activity,
      "algo.lastActiveAt": admin.firestore.FieldValue.serverTimestamp(),
    });

    return { success: true };
  } catch (e) {
    console.error("userActive error:", e);
    return { success: false };
  }
});

// 🔥 LIKE RECEIVED EVENT
exports.likeReceived = functions.https.onCall(async (data, context) => {
  try {
    if (!data || !isValidUid(data.targetUid)) {
      console.log("likeReceived skipped: invalid uid");
      return { success: false };
    }

    const targetUid = data.targetUid;

    const userRef = db.collection("users").doc(targetUid);
    const snap = await userRef.get();
    if (!snap.exists) return { success: false };

    const algo = snap.data().algo || {};
    let desirability = algo.desirabilityScore || 500;

    desirability += 4;
    desirability = clamp(desirability);

    await userRef.update({
      "algo.desirabilityScore": desirability,
    });

    return { success: true };
  } catch (e) {
    console.error("likeReceived error:", e);
    return { success: false };
  }
});

// 🔥 MATCH EVENT
exports.matchCreated = functions.https.onCall(async (data, context) => {
  try {
    if (!data || !isValidUid(data.uid1) || !isValidUid(data.uid2)) {
      console.log("matchCreated skipped: invalid uids");
      return { success: false };
    }

    const uid1 = data.uid1;
    const uid2 = data.uid2;

    if (uid1 === uid2) return { success: false };

    const ref1 = db.collection("users").doc(uid1);
    const ref2 = db.collection("users").doc(uid2);

    const s1 = await ref1.get();
    const s2 = await ref2.get();
    if (!s1.exists || !s2.exists) return { success: false };

    let d1 = s1.data().algo?.desirabilityScore || 500;
    let d2 = s2.data().algo?.desirabilityScore || 500;

    d1 = clamp(d1 + 10);
    d2 = clamp(d2 + 10);

    await ref1.update({ "algo.desirabilityScore": d1 });
    await ref2.update({ "algo.desirabilityScore": d2 });

    return { success: true };
  } catch (e) {
    console.error("matchCreated error:", e);
    return { success: false };
  }
});
