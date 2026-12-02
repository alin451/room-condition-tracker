import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../config/constants.dart';

/// Shared settings the whole app listens to.
///
/// * thresholds - Firestore settings/thresholds (anyone can read, staff edit)
/// * celsius    - display preference, this browser/phone only
class AppSettings {
  AppSettings._();
  static final AppSettings instance = AppSettings._();

  final ValueNotifier<ThresholdConfig> thresholds =
      ValueNotifier<ThresholdConfig>(ThresholdConfig.defaults);
  final ValueNotifier<bool> celsius = ValueNotifier<bool>(false);

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _thresholdSub;

  DocumentReference<Map<String, dynamic>> get _thresholdDoc =>
      FirebaseFirestore.instance
          .collection(FirestorePaths.settings)
          .doc(FirestorePaths.thresholdsDoc);

  /// (Re)starts listening for threshold changes. Called at startup and
  /// whenever someone signs in or out.
  void start() {
    _thresholdSub?.cancel();
    _thresholdSub = _thresholdDoc.snapshots().listen(
      (snap) {
        thresholds.value = ThresholdConfig.fromMap(snap.data());
      },
      onError: (Object _) {},
    );
  }

  Future<void> saveThresholds(ThresholdConfig config, String uid) {
    return _thresholdDoc.set({
      ...config.toMap(),
      Fields.updatedBy: uid,
      Fields.updatedAt: FieldValue.serverTimestamp(),
    });
  }
}
