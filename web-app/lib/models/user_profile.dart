import 'package:firebase_auth/firebase_auth.dart';
import '../config/constants.dart';
import 'parse_utils.dart';

/// A signed-in person, stored in Firestore at users/{uid}.
class UserProfile {
  final String uid;
  final String displayName;
  final String email;
  final String role;
  final DateTime? lastSeenMessages;

  const UserProfile({
    required this.uid,
    required this.displayName,
    required this.email,
    required this.role,
    this.lastSeenMessages,
  });

  bool get isStaff => role == kRoleStaff;

  factory UserProfile.fromMap(String uid, Map<String, dynamic>? m) {
    final data = m ?? const <String, dynamic>{};
    final email = (data[Fields.email] ?? '').toString();
    var name = (data[Fields.displayName] ?? '').toString().trim();
    if (name.isEmpty) {
      name = email.contains('@') ? email.split('@').first : 'User';
    }
    return UserProfile(
      uid: uid,
      displayName: name,
      email: email,
      role: (data[Fields.role] ?? kRoleViewer).toString(),
      lastSeenMessages: parseTime(data[Fields.lastSeenMessages]),
    );
  }

  /// Used for the moment before the profile document has loaded or exists.
  factory UserProfile.fromAuthUser(User user) {
    final email = user.email ?? '';
    final name = (user.displayName ?? '').trim();
    return UserProfile(
      uid: user.uid,
      displayName: name.isNotEmpty
          ? name
          : (email.contains('@') ? email.split('@').first : 'User'),
      email: email,
      role: kRoleViewer,
    );
  }
}