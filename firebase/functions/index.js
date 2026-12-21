// Supabase's third-party auth requires the Firebase ID token to carry
// `role: "authenticated"`. These blocking functions add that claim whenever a
// user is created or signs in, so the claim is in the very first token.
//
// Requires: Firebase Authentication upgraded to Identity Platform and the
// Blaze (pay-as-you-go) plan - blocking functions are not available otherwise.
// Deploy:   firebase deploy --only functions
const {
  beforeUserCreated,
  beforeUserSignedIn,
} = require('firebase-functions/v2/identity');

exports.addSupabaseRoleOnCreate = beforeUserCreated(() => ({
  customClaims: { role: 'authenticated' },
}));

exports.addSupabaseRoleOnSignIn = beforeUserSignedIn(() => ({
  customClaims: { role: 'authenticated' },
}));
