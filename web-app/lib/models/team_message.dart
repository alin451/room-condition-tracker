import 'package:cloud_firestore/cloud_firestore.dart';
import '../config/constants.dart';
import 'parse_utils.dart';

/// A notice on the team board. `to` is "all" or a user's uid.
class TeamMessage {
  final String id;
  final String fromUid;
  final String fromName;
  final String to;
  final String toName;
  final String text;
  final bool isAlert;
  final DateTime? createdAt;

  const TeamMessage({
    required this.id,
    required this.fromUid,
    required this.fromName,
    required this.to,
    required this.toName,
    required this.text,
    required this.isAlert,
    this.createdAt,
  });

  factory TeamMessage.fromDoc(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final m = doc.data();
    return TeamMessage(
      id: doc.id,
      fromUid: (m[Fields.fromUid] ?? '').toString(),
      fromName: (m[Fields.fromName] ?? 'Someone').toString(),
      to: (m[Fields.to] ?? 'all').toString(),
      toName: (m[Fields.toName] ?? 'Everyone').toString(),
      text: (m[Fields.text] ?? '').toString(),
      isAlert: m[Fields.isAlert] == true,
      createdAt: parseTime(m[Fields.createdAt]),
    );
  }

  bool get isForEveryone => to == 'all';
}