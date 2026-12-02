import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../config/constants.dart';
import '../models/reading.dart';
import '../models/team_message.dart';

class FirestoreService {
  FirestoreService._();
  static final FirestoreService instance = FirestoreService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// The newest reading. The board overwrites live/current every report.
  Stream<Reading?> liveStream() {
    return _db
        .collection(FirestorePaths.live)
        .doc(FirestorePaths.liveDoc)
        .snapshots()
        .map((s) {
      final d = s.data();
      return d == null ? null : Reading.fromMap(d);
    });
  }

  /// Saved readings taken at or after [from] and before [to] (up to now when
  /// [to] is null), oldest first. Only the newest [limit] readings in the
  /// range are returned, because every reading loaded is one Firestore read.
  Future<List<Reading>> history({
    required DateTime from,
    DateTime? to,
    int limit = kHistoryMaxReadings,
  }) async {
    Query<Map<String, dynamic>> q = _db
        .collection(FirestorePaths.history)
        .where(Fields.timestamp,
            isGreaterThanOrEqualTo: from.millisecondsSinceEpoch);
    if (to != null) {
      q = q.where(Fields.timestamp, isLessThan: to.millisecondsSinceEpoch);
    }
    final snap = await q.orderBy(Fields.timestamp).limitToLast(limit).get();
    return snap.docs.map((d) => Reading.fromMap(d.data())).toList();
  }

  /// Team board, newest first.
  Stream<List<TeamMessage>> messagesStream({int limit = 100}) {
    return _db
        .collection(FirestorePaths.messages)
        .orderBy(Fields.createdAt, descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(TeamMessage.fromDoc).toList());
  }

  /// Posts a notice. `to` is "all" or a user's uid.
  Future<void> sendMessage({
    required String text,
    String to = 'all',
    String toName = 'Everyone',
    bool isAlert = false,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Not signed in');
    final email = user.email ?? '';
    final name = (user.displayName ?? '').trim().isNotEmpty
        ? user.displayName!.trim()
        : (email.contains('@') ? email.split('@').first : 'User');
    await _db.collection(FirestorePaths.messages).add({
      Fields.fromUid: user.uid,
      Fields.fromName: name,
      Fields.to: to,
      Fields.toName: toName,
      Fields.text: text.trim(),
      Fields.isAlert: isAlert,
      Fields.createdAt: FieldValue.serverTimestamp(),
    });
  }
}
