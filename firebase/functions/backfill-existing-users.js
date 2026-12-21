// One-off: give users who signed up BEFORE the functions were deployed the
// `role: authenticated` claim. Run locally with a service-account key:
//   GOOGLE_APPLICATION_CREDENTIALS=./serviceAccount.json node backfill-existing-users.js
// (never commit the key). Users must sign out and back in afterwards.
const admin = require('firebase-admin');
admin.initializeApp();

async function main() {
  let token;
  let count = 0;
  do {
    const page = await admin.auth().listUsers(1000, token);
    for (const user of page.users) {
      await admin.auth().setCustomUserClaims(user.uid, {
        ...(user.customClaims || {}),
        role: 'authenticated',
      });
      count++;
    }
    token = page.pageToken;
  } while (token);
  console.log(`Updated ${count} users`);
}
main().catch((e) => { console.error(e); process.exit(1); });
