import 'package:firebase_auth/firebase_auth.dart';
import '../../core/models/app_models.dart';
import '../../core/services/firestore_refs.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Stream<User?> get authStateChanges => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  Future<UserModel?> getUserProfile(String uid) async {
    final doc = await FirestoreRefs.users.doc(uid).get();
    if (!doc.exists || doc.data() == null) return null;
    return UserModel.fromMap(doc.data()!, doc.id);
  }

  Future<UserModel> signUp({
    required String name,
    required String email,
    required String password,
    required String role,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final uid = cred.user!.uid;
    final userModel = UserModel(
      uid: uid,
      name: name.trim(),
      email: email.trim(),
      role: role,
    );
    await FirestoreRefs.users.doc(uid).set(userModel.toMap());
    return userModel;
  }

  Future<UserModel?> signIn({
    required String email,
    required String password,
  }) async {
    final cred = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    return getUserProfile(cred.user!.uid);
  }

  Future<void> signOut() => _auth.signOut();
}