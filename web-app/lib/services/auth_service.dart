import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../config/constants.dart';
import '../models/user_profile.dart';

class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Stream<User?> get authChanges => _auth.authStateChanges();

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _db.collection(FirestorePaths.users).doc(uid);

  Future<void> signIn(String email, String password) async {
    await _auth.signInWithEmailAndPassword(
        email: email.trim(), password: password);
  }

  /// Creates the account and a "viewer" profile. Staff access is granted by an
  /// administrator in the Firebase console.
  Future<void> register(String name, String email, String password) async {
    final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(), password: password);
    final user = cred.user;
    if (user == null) return;
    await user.updateDisplayName(name.trim());
    await _userDoc(user.uid).set({
      Fields.displayName: name.trim(),
      Fields.email: email.trim(),
      Fields.role: kRoleViewer,
      Fields.createdAt: FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  Future<void> signOut() => _auth.signOut();

  /// Makes sure users/{uid} exists (for accounts created in the console).
  Future<void> ensureProfile() async {
    final user = _auth.currentUser;
    if (user == null) return;
    final ref = _userDoc(user.uid);
    final snap = await ref.get();
    if (snap.exists) return;
    final p = UserProfile.fromAuthUser(user);
    await ref.set({
      Fields.displayName: p.displayName,
      Fields.email: p.email,
      Fields.role: kRoleViewer,
      Fields.createdAt: FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Stream<UserProfile> profileStream(String uid) => _userDoc(uid)
      .snapshots()
      .map((snap) => UserProfile.fromMap(uid, snap.data()));

  Stream<List<UserProfile>> membersStream() {
    return _db.collection(FirestorePaths.users).snapshots().map((snap) {
      final list =
          snap.docs.map((d) => UserProfile.fromMap(d.id, d.data())).toList();
      list.sort((a, b) =>
          a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()));
      return list;
    });
  }

  /// Records "I have read the team board up to now" (drives the unread badge).
  Future<void> markMessagesSeen(String uid) async {
    try {
      await _userDoc(uid)
          .update({Fields.lastSeenMessages: FieldValue.serverTimestamp()});
    } catch (_) {
      // Profile not created yet or offline - the badge just stays as it is.
    }
  }
}

String authErrorText(Object e) {
  if (e is FirebaseAuthException) {
    switch (e.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'Email or password is incorrect.';
      case 'invalid-email':
        return 'That email address does not look right.';
      case 'email-already-in-use':
        return 'An account with that email already exists. Try signing in.';
      case 'weak-password':
        return 'Choose a stronger password (at least 6 characters).';
      case 'too-many-requests':
        return 'Too many attempts. Wait a minute and try again.';
      case 'network-request-failed':
        return 'No connection. Check your internet and try again.';
      case 'operation-not-allowed':
        return 'Email/password sign-in is not turned on in Firebase yet.';
      default:
        return e.message ?? 'Sign-in failed. Please try again.';
    }
  }
  return 'Something went wrong. Check your connection and try again.';
}