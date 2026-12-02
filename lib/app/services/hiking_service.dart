import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import '../config/firebase_config.dart';
import '../models/hiking_model.dart';
import '../models/riwayat_model.dart';
import 'riwayat_service.dart';

class HikingService extends GetxService {
  final RxList<HikingModel> _hikingList = <HikingModel>[].obs;

  FirebaseFirestore get _firestore => FirebaseConfig.firestore;
  String? get _userId => FirebaseConfig.auth.currentUser?.uid;

  RxList<HikingModel> get allHikings => _hikingList;

  List<HikingModel> get pendingCheckIns =>
      _hikingList.where((h) => h.status == HikingStatus.pending).toList();

  List<HikingModel> get checkedIns =>
      _hikingList.where((h) => h.status == HikingStatus.checkedIn).toList();

  List<HikingModel> get checkedOuts =>
      _hikingList.where((h) => h.status == HikingStatus.checkedOut).toList();

  @override
  void onInit() {
    super.onInit();
    print('HikingService initialized - Instance: $hashCode');
  }

  /// Load hiking records from Firestore for the current user
  Future<void> loadFromFirestore({String? status}) async {
    final userId = _userId;
    if (userId == null) {
      print('Cannot load hiking: user not logged in');
      return;
    }

    try {
      print('Loading hiking records from Firestore for user: $userId');
      final rows = await fetchHikingByUser(userId, status: status);

      _hikingList.clear();

      for (var row in rows) {
        final hiking = HikingModel(
          id: (row['id'] ?? '').toString(),
          reservasiId: (row['reservasi_id'] ?? '').toString(),
          paymentId: row['payment_id']?.toString(),
          mountainName: (row['mountain_name'] ?? '-').toString(),
          hikingTrail: (row['hiking_trail'] ?? '-').toString(),
          startDate:
              DateTime.tryParse((row['start_date'] ?? '').toString()) ??
              DateTime.now(),
          checkInDate: DateTime.tryParse(
            (row['check_in_date'] ?? '').toString(),
          ),
          checkOutDate: DateTime.tryParse(
            (row['check_out_date'] ?? '').toString(),
          ),
          status: _parseStatus(row['status']?.toString()),
          checkInItems: row['check_in_items']?.toString(),
          checkInCheckboxes: (row['check_in_checkboxes'] as List?)
              ?.map((e) => e == true)
              .toList(),
          checkOutItems: row['check_out_items']?.toString(),
          checkOutCheckboxes: (row['check_out_checkboxes'] as List?)
              ?.map((e) => e == true)
              .toList(),
        );

        _hikingList.add(hiking);
      }

      print('Loaded ${_hikingList.length} hiking records from Firestore');

      // Cek reservasi pending yang belum punya dokumen hiking
      try {
        final reservSnap = await _firestore
            .collection('reservasi')
            .where('user_id', isEqualTo: userId)
            .get();

        for (var doc in reservSnap.docs) {
          final r = {'id': doc.id, ...doc.data()};
          final reservasiId =
              (r['id'] ?? r['reservasiId'] ?? r['reservation_id'])?.toString();
          final hikingStatusField =
              (r['hiking_status'] ??
                      r['hikingStatus'] ??
                      r['hikingStatusText'] ??
                      '')
                  .toString();
          final paymentStatusField =
              (r['payment_status'] ?? r['paymentStatus'] ?? '').toString();

          final isPendingReservasi =
              hikingStatusField.toLowerCase().contains('menunggu') ||
              hikingStatusField.toLowerCase().contains('waiting') ||
              paymentStatusField.toLowerCase().contains('lunas');

          if (isPendingReservasi &&
              reservasiId != null &&
              !_hikingList.any((h) => h.reservasiId == reservasiId)) {
            final mountainName =
                (r['mountain_name'] ?? r['mountainName'] ?? r['title'] ?? '-')
                    .toString();
            final hikingTrail =
                (r['hiking_trail'] ?? r['hikingTrail'] ?? r['jalur'] ?? '-')
                    .toString();
            final startDate =
                DateTime.tryParse(
                  (r['start_date'] ?? r['startDate'] ?? '').toString(),
                ) ??
                DateTime.now();

            final synthetic = HikingModel(
              id: 'hiking-resv-$reservasiId',
              reservasiId: reservasiId,
              paymentId: (r['payment_code'] ?? r['paymentCode'])?.toString(),
              mountainName: mountainName,
              hikingTrail: hikingTrail,
              startDate: startDate,
              status: HikingStatus.pending,
            );

            _hikingList.add(synthetic);
          }
        }
      } catch (e) {
        print('Error while checking reservations for pending hikes: $e');
      }
    } catch (e) {
      print('Error loading hiking from Firestore: $e');
    }
  }

  HikingStatus _parseStatus(String? status) {
    switch (status) {
      case 'checkedIn':
        return HikingStatus.checkedIn;
      case 'checkedOut':
        return HikingStatus.checkedOut;
      default:
        return HikingStatus.pending;
    }
  }

  Future<HikingModel> createFromReservation({
    required String reservasiId,
    String? paymentId,
    required String mountainName,
    required String hikingTrail,
    required DateTime startDate,
    String? userId,
  }) async {
    final hiking = HikingModel(
      id: 'hiking-${DateTime.now().millisecondsSinceEpoch}',
      reservasiId: reservasiId,
      paymentId: paymentId,
      mountainName: mountainName,
      hikingTrail: hikingTrail,
      startDate: startDate,
      status: HikingStatus.pending,
    );

    _hikingList.add(hiking);
    final uid = userId ?? _userId;

    await _upsertHiking(hiking, userId: uid);
    return hiking;
  }

  Future<List<Map<String, dynamic>>> fetchHikingByUser(
    String userId, {
    String? status,
  }) async {
    final snapshot = await _firestore
        .collection('hiking')
        .where('user_id', isEqualTo: userId)
        .get();

    var rows = snapshot.docs
        .map((doc) => {'id': doc.id, ...doc.data()})
        .toList();

    if (status != null && status.isNotEmpty) {
      rows = rows.where((r) => r['status'] == status).toList();
    }

    rows.sort((a, b) {
      final aDate = DateTime.tryParse((a['start_date'] ?? '').toString()) ??
          DateTime(1970);
      final bDate = DateTime.tryParse((b['start_date'] ?? '').toString()) ??
          DateTime(1970);
      return bDate.compareTo(aDate);
    });

    return rows;
  }

  HikingModel? getHikingById(String id) {
    try {
      return _hikingList.firstWhere((h) => h.id == id);
    } catch (e) {
      return null;
    }
  }

  Future<void> processInitialCheckIn(String hikingId) async {
    final index = _hikingList.indexWhere((h) => h.id == hikingId);
    if (index == -1) return;

    _hikingList[index] = _hikingList[index].copyWith(
      checkInDate: DateTime.now(),
    );
    await _upsertHiking(_hikingList[index]);
  }

  Future<void> processCheckInForm({
    required String hikingId,
    required String checkInItems,
    required List<bool> checkInCheckboxes,
  }) async {
    final index = _hikingList.indexWhere((h) => h.id == hikingId);
    if (index == -1) return;

    _hikingList[index] = _hikingList[index].copyWith(
      checkInItems: checkInItems,
      checkInCheckboxes: checkInCheckboxes,
      status: HikingStatus.checkedIn,
    );
    await _upsertHiking(_hikingList[index]);

    try {
      final riwayatService = Get.isRegistered<RiwayatService>()
          ? Get.find<RiwayatService>()
          : Get.put(RiwayatService(), permanent: true);
      final reservasiId = _hikingList[index].reservasiId;
      await riwayatService.updateHikingStatus(
        reservasiId,
        HikingHistoryStatus.hiking,
      );
    } catch (e) {
      print('Could not update riwayat status: $e');
    }
  }

  Future<void> processInitialCheckOut(String hikingId) async {
    final index = _hikingList.indexWhere((h) => h.id == hikingId);
    if (index == -1) return;

    _hikingList[index] = _hikingList[index].copyWith(
      checkOutDate: DateTime.now(),
    );
    await _upsertHiking(_hikingList[index]);
  }

  Future<void> processCheckOutForm({
    required String hikingId,
    required String checkOutItems,
    required List<bool> checkOutCheckboxes,
  }) async {
    final index = _hikingList.indexWhere((h) => h.id == hikingId);
    if (index == -1) return;

    _hikingList[index] = _hikingList[index].copyWith(
      checkOutItems: checkOutItems,
      checkOutCheckboxes: checkOutCheckboxes,
      status: HikingStatus.checkedOut,
    );
    await _upsertHiking(_hikingList[index]);

    try {
      final riwayatService = Get.isRegistered<RiwayatService>()
          ? Get.find<RiwayatService>()
          : Get.put(RiwayatService(), permanent: true);
      final reservasiId = _hikingList[index].reservasiId;
      await riwayatService.updateHikingStatus(
        reservasiId,
        HikingHistoryStatus.finished,
      );
    } catch (e) {
      print('Could not update riwayat status for checkout: $e');
    }
  }

  Future<Map<String, dynamic>?> completeCheckOut(String hikingId) async {
    final hiking = getHikingById(hikingId);
    if (hiking == null ||
        hiking.checkInDate == null ||
        hiking.checkOutDate == null) {
      return null;
    }

    final historyData = {
      'id': 'riwayat-${DateTime.now().millisecondsSinceEpoch}',
      'hikingId': hiking.id,
      'reservasiId': hiking.reservasiId,
      'paymentId': hiking.paymentId,
      'mountainName': hiking.mountainName,
      'hikingTrail': hiking.hikingTrail,
      'startDate': hiking.startDate.toIso8601String(),
      'checkInDate': hiking.checkInDate!.toIso8601String(),
      'checkOutDate': hiking.checkOutDate!.toIso8601String(),
      'checkInItems': hiking.checkInItems ?? '',
      'checkOutItems': hiking.checkOutItems ?? '',
      if (_userId != null) 'userId': _userId,
    };

    await _upsertHiking(hiking, userId: _userId);
    _hikingList.removeWhere((h) => h.id == hikingId);

    return historyData;
  }

  void clearAll() {
    _hikingList.clear();
  }

  Future<void> _upsertHiking(HikingModel h, {String? userId}) async {
    final uid = userId ?? _userId;
    final payload = {
      'id': h.id,
      'reservasi_id': h.reservasiId,
      'payment_id': h.paymentId,
      'mountain_name': h.mountainName,
      'hiking_trail': h.hikingTrail,
      'start_date': h.startDate.toIso8601String(),
      'check_in_date': h.checkInDate?.toIso8601String(),
      'check_out_date': h.checkOutDate?.toIso8601String(),
      'status': h.status.name,
      'check_in_items': h.checkInItems,
      'check_in_checkboxes': h.checkInCheckboxes,
      'check_out_items': h.checkOutItems,
      'check_out_checkboxes': h.checkOutCheckboxes,
      'user_id': ?uid,
      'updated_at': DateTime.now().toIso8601String(),
    };

    try {
      await _firestore
          .collection('hiking')
          .doc(h.id)
          .set(payload, SetOptions(merge: true));
      print('Hiking upserted successfully: ${h.id}');
    } catch (e) {
      print('Error upserting hiking: $e');
    }
  }

  Future<Map<String, dynamic>> dbCheckIn({
    required String reservasiId,
    required String userId,
    DateTime? at,
  }) async {
    final docRef = _firestore.collection('hiking').doc();
    final payload = {
      'id': docRef.id,
      'reservasi_id': reservasiId,
      'user_id': userId,
      'status': 'checkedIn',
      'check_in_date': (at ?? DateTime.now()).toIso8601String(),
    };
    await docRef.set(payload);
    return payload;
  }

  Future<Map<String, dynamic>> dbCheckOut({
    required String hikingId,
    required String userId,
    required String checkOutItems,
    required List<bool> checkOutCheckboxes,
    DateTime? at,
  }) async {
    final docRef = _firestore.collection('hiking').doc(hikingId);
    final payload = {
      'status': 'checkedOut',
      'check_out_date': (at ?? DateTime.now()).toIso8601String(),
      'check_out_items': checkOutItems,
      'check_out_checkboxes': checkOutCheckboxes,
    };
    await docRef.set(payload, SetOptions(merge: true));
    final updated = await docRef.get();
    return {'id': updated.id, ...?updated.data()};
  }

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>> subscribeUserHiking(
    String userId,
    void Function() onChange,
  ) {
    return _firestore
        .collection('hiking')
        .where('user_id', isEqualTo: userId)
        .snapshots()
        .listen((_) => onChange());
  }
}
