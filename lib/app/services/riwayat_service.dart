import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import '../config/firebase_config.dart';
import '../models/payment_model.dart';
import '../models/reservasi_model.dart';
import '../models/riwayat_model.dart';
import '../modules/reservasi/controllers/reservasi_controller.dart';

class RiwayatService extends GetxService {
  final RxList<RiwayatModel> _items = <RiwayatModel>[].obs;

  FirebaseFirestore get _firestore => FirebaseConfig.firestore;
  String? get _userId => FirebaseConfig.auth.currentUser?.uid;

  List<RiwayatModel> get all => _items;

  @override
  void onInit() {
    super.onInit();
    print('RiwayatService initialized');
  }

  /// Load history from Firestore for the current user
  Future<void> loadFromFirestore() async {
    final userId = _userId;
    if (userId == null) {
      print('Cannot load history: user not logged in');
      return;
    }

    try {
      print('Loading history from Firestore for user: $userId');
      final rows = await fetchHistoryByUser(userId);

      _items.clear();

      for (var row in rows) {
        final hikers =
            (row['hikers'] as List?)
                ?.map(
                  (h) => HikerInfo(
                    name: (h['name'] ?? '-').toString(),
                    nik: (h['nik'] ?? '-').toString(),
                  ),
                )
                .toList() ??
            [];

        final reservasi = ReservasiModel(
          id: (row['reservasi_id'] ?? 'unknown').toString(),
          code: (row['reservasi_code'] ?? '-').toString(),
          mountainName: (row['mountain_name'] ?? '-').toString(),
          hikingTrail: (row['hiking_trail'] ?? '-').toString(),
          startDate:
              DateTime.tryParse((row['start_date'] ?? '').toString()) ??
              DateTime.now(),
          hikers: hikers,
          ticketPrice: (row['ticket_price'] ?? 15000) as int,
        );

        PaymentModel? payment;
        if (row['payment_code'] != null) {
          payment = PaymentModel(
            id: (row['reservasi_id'] ?? 'payment-unknown').toString(),
            code: row['payment_code'].toString(),
            total: (row['payment_total'] ?? 0) as int,
            date:
                DateTime.tryParse((row['payment_date'] ?? '').toString()) ??
                DateTime.now(),
            status: row['payment_status'] == 'paid'
                ? PaymentStatus.paid
                : PaymentStatus.waiting,
          );
        }

        final statusStr = (row['hiking_status'] ?? '').toString();
        final hikingStatus = statusStr == 'finished'
            ? HikingHistoryStatus.finished
            : statusStr == 'hiking'
            ? HikingHistoryStatus.hiking
            : HikingHistoryStatus.waiting;

        final item = RiwayatModel(
          id: (row['id'] ?? '').toString(),
          reservasi: reservasi,
          payment: payment,
          hikingStatus: hikingStatus,
          checkInDate: DateTime.tryParse(
            (row['check_in_date'] ?? '').toString(),
          ),
          checkOutDate: DateTime.tryParse(
            (row['check_out_date'] ?? '').toString(),
          ),
        );

        _items.add(item);
      }

      print('Loaded ${_items.length} history items from Firestore');
    } catch (e) {
      print('Error loading history from Firestore: $e');
    }
  }

  /// Create a history item immediately after payment and upsert to Firestore
  Future<void> addFromPaymentAndUpsert({
    required Map<String, dynamic> reservasiRow,
    required Map<String, dynamic> paymentRow,
    String? userId,
  }) async {
    try {
      final hikers =
          (reservasiRow['hikers'] as List?)
              ?.map(
                (h) => HikerInfo(
                  name: (h['name'] ?? '-').toString(),
                  nik: (h['nik'] ?? '-').toString(),
                ),
              )
              .toList() ??
          [];

      final reservasi = ReservasiModel(
        id: (reservasiRow['id'] ?? '').toString(),
        code: (reservasiRow['code'] ?? '-').toString(),
        mountainName: (reservasiRow['mountain_name'] ?? '-').toString(),
        hikingTrail: (reservasiRow['hiking_trail'] ?? '-').toString(),
        startDate:
            DateTime.tryParse((reservasiRow['start_date'] ?? '').toString()) ??
            DateTime.now(),
        hikers: hikers,
        ticketPrice: (reservasiRow['ticket_price'] ?? 15000) as int,
      );

      final payment = PaymentModel(
        id: (paymentRow['id'] ?? 'payment-unknown').toString(),
        code: (paymentRow['code'] ?? '-').toString(),
        total: (paymentRow['total'] ?? 0) as int,
        date:
            DateTime.tryParse((paymentRow['date'] ?? '').toString()) ??
            DateTime.now(),
        status: PaymentStatus.paid,
      );

      final item = RiwayatModel(
        id: 'riwayat-${DateTime.now().millisecondsSinceEpoch}',
        reservasi: reservasi,
        payment: payment,
        hikingStatus: HikingHistoryStatus.waiting,
        checkInDate: null,
        checkOutDate: null,
      );

      _items.insert(0, item);
      final uid = userId ?? _userId;
      await _upsertRiwayat(item, userId: uid);

      print('Created history from payment for reservasi: ${reservasi.id}');
    } catch (e) {
      print('Error creating history from payment: $e');
    }
  }

  RiwayatModel? getById(String id) {
    try {
      return _items.firstWhere((e) => e.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<DocumentReference<Map<String, dynamic>>?> _findRiwayatDocRef(
    String idOrReservasiId,
  ) async {
    final directRef = _firestore.collection('riwayat').doc(idOrReservasiId);
    final directSnap = await directRef.get();
    if (directSnap.exists) return directRef;

    final byReservasi = await _firestore
        .collection('riwayat')
        .where('reservasi_id', isEqualTo: idOrReservasiId)
        .limit(1)
        .get();
    if (byReservasi.docs.isNotEmpty) return byReservasi.docs.first.reference;
    return null;
  }

  /// Update check_in_date di koleksi riwayat
  Future<void> updateCheckInDate(
    String reservasiId,
    DateTime checkInDate,
  ) async {
    try {
      final docRef = await _findRiwayatDocRef(reservasiId);
      if (docRef == null) return;

      await docRef.update({'check_in_date': checkInDate.toIso8601String()});
    } catch (e) {
      print('Error updating riwayat check_in_date: $e');
      rethrow;
    }
  }

  /// Update check_out_date di koleksi riwayat
  Future<void> updateCheckOutDate(
    String reservasiId,
    DateTime checkOutDate,
  ) async {
    try {
      final docRef = await _findRiwayatDocRef(reservasiId);
      if (docRef == null) return;

      await docRef.update({'check_out_date': checkOutDate.toIso8601String()});
    } catch (e) {
      print('Error updating riwayat check_out_date: $e');
      rethrow;
    }
  }

  Future<void> addFromHikingHistory(
    Map<String, dynamic> history, {
    String? userId,
  }) async {
    final reservasiId = (history['reservasiId'] ?? '').toString();
    final existingIndex = _items.indexWhere(
      (item) => item.reservasi.id == reservasiId,
    );

    if (existingIndex != -1) {
      final existing = _items[existingIndex];
      final checkInDate =
          DateTime.tryParse((history['checkInDate'] ?? '').toString()) ??
          existing.checkInDate;
      final checkOutDate =
          DateTime.tryParse((history['checkOutDate'] ?? '').toString()) ??
          existing.checkOutDate;

      final updatedReservasi = ReservasiModel(
        id: reservasiId,
        code: (history['reservasiCode'] ?? existing.reservasi.code).toString(),
        mountainName:
            (history['mountainName'] ?? existing.reservasi.mountainName)
                .toString(),
        hikingTrail: (history['hikingTrail'] ?? existing.reservasi.hikingTrail)
            .toString(),
        startDate:
            DateTime.tryParse((history['startDate'] ?? '').toString()) ??
            existing.reservasi.startDate,
        hikers: existing.reservasi.hikers,
        ticketPrice:
            (history['ticketPrice'] ?? existing.reservasi.ticketPrice) as int,
      );

      _items[existingIndex] = RiwayatModel(
        id: existing.id,
        reservasi: updatedReservasi,
        payment: existing.payment,
        hikingStatus: HikingHistoryStatus.finished,
        checkInDate: checkInDate,
        checkOutDate: checkOutDate,
      );
      final uid = userId ?? _userId;
      await _upsertRiwayat(
        _items[existingIndex],
        userId: uid,
        history: history,
      );
      return;
    }

    List<dynamic> hikersList = history['hikers'] ?? [];
    if (hikersList.isEmpty && Get.isRegistered<ReservasiController>()) {
      final reservasiC = Get.find<ReservasiController>();
      try {
        final match = reservasiC.riwayat.firstWhere(
          (item) => (item['id'] ?? '') == reservasiId,
          orElse: () => {},
        );
        if (match.isNotEmpty && match['hikers'] != null) {
          hikersList = match['hikers'] as List<dynamic>;
        }
      } catch (_) {}
    }

    final hikers = hikersList.isEmpty
        ? [
            HikerInfo(
              name: (history['hikerName'] ?? '-').toString(),
              nik: (history['hikerNik'] ?? '-').toString(),
            ),
          ]
        : hikersList.map((h) {
            if (h is HikerInfo) return h;
            return HikerInfo(
              name: (h['name'] ?? '-').toString(),
              nik: (h['nik'] ?? '-').toString(),
            );
          }).toList();

    final reservasi = ReservasiModel(
      id: reservasiId.isNotEmpty ? reservasiId : 'reservasi-unknown',
      code: (history['reservasiCode'] ?? '-').toString(),
      mountainName: (history['mountainName'] ?? '-').toString(),
      hikingTrail: (history['hikingTrail'] ?? '-').toString(),
      startDate:
          DateTime.tryParse((history['startDate'] ?? '').toString()) ??
          DateTime.now(),
      hikers: hikers,
      ticketPrice: (history['ticketPrice'] ?? 15000) as int,
    );

    PaymentModel? payment;
    if ((history['paymentId'] ?? '').toString().isNotEmpty ||
        (history['paymentCode'] ?? '').toString().isNotEmpty) {
      final totalTickets = hikers.length;
      final ticketPrice = (history['ticketPrice'] ?? 15000) as int;
      final totalPayment = ticketPrice * totalTickets;

      payment = PaymentModel(
        id: (history['paymentId'] ?? 'payment-unknown').toString(),
        code: (history['paymentCode'] ?? '-').toString(),
        total: totalPayment,
        date:
            DateTime.tryParse((history['paymentDate'] ?? '').toString()) ??
            DateTime.now(),
        status: PaymentStatus.paid,
      );
    }

    final item = RiwayatModel(
      id: (history['id'] ?? 'riwayat-${DateTime.now().millisecondsSinceEpoch}')
          .toString(),
      reservasi: reservasi,
      payment: payment,
      hikingStatus: HikingHistoryStatus.finished,
      checkInDate: DateTime.tryParse((history['checkInDate'] ?? '').toString()),
      checkOutDate: DateTime.tryParse(
        (history['checkOutDate'] ?? '').toString(),
      ),
    );

    _items.insert(0, item);
    final uid = userId ?? _userId;
    await _upsertRiwayat(item, userId: uid, history: history);
  }

  Future<void> _upsertRiwayat(
    RiwayatModel r, {
    String? userId,
    Map<String, dynamic>? history,
  }) async {
    final uid = userId ?? _userId;
    final ticketCount =
        (history?['ticketCount'] as int?) ?? r.reservasi.hikers.length;
    final totalPrice = r.reservasi.ticketPrice * ticketCount;

    final payload = {
      'id': r.id,
      'reservasi_id': r.reservasi.id,
      'reservasi_code': r.reservasi.code,
      'mountain_name': r.reservasi.mountainName,
      'hiking_trail': r.reservasi.hikingTrail,
      'start_date': r.reservasi.startDate.toIso8601String(),
      'check_in_date': r.checkInDate?.toIso8601String(),
      'check_out_date': r.checkOutDate?.toIso8601String(),
      'hiking_status': r.hikingStatus.name,
      'hikers': r.reservasi.hikers
          .map((h) => {'name': h.name, 'nik': h.nik})
          .toList(),
      'ticket_price': r.reservasi.ticketPrice,
      'ticket_count': ticketCount,
      'total_price': totalPrice,
      'payment_code': r.payment?.code,
      'payment_total': r.payment?.total,
      'payment_date': r.payment?.date.toIso8601String(),
      'payment_status': r.payment?.status.name,
      'user_id': ?uid,
      'updated_at': DateTime.now().toIso8601String(),
    };

    try {
      await _firestore
          .collection('riwayat')
          .doc(r.id)
          .set(payload, SetOptions(merge: true));
      print('Riwayat upserted successfully: ${r.id}');
    } catch (e) {
      print('Error upserting riwayat: $e');
    }
  }

  /// Update hiking status in riwayat after check-in/check-out
  Future<void> updateHikingStatus(
    String riwayatOrReservasiId,
    HikingHistoryStatus status,
  ) async {
    try {
      final docRef = await _findRiwayatDocRef(riwayatOrReservasiId);
      if (docRef != null) {
        await docRef.update({'hiking_status': status.name});
      }

      final index = _items.indexWhere(
        (item) =>
            item.id == riwayatOrReservasiId ||
            item.reservasi.id == riwayatOrReservasiId,
      );
      if (index != -1) {
        _items[index] = _items[index].copyWith(hikingStatus: status);
      }
    } catch (e) {
      print('Error updating riwayat status: $e');
    }
  }

  // Fetch history rows for a user
  Future<List<Map<String, dynamic>>> fetchHistoryByUser(String userId) async {
    final snapshot = await _firestore
        .collection('riwayat')
        .where('user_id', isEqualTo: userId)
        .get();

    final rows = snapshot.docs
        .map((doc) => {'id': doc.id, ...doc.data()})
        .toList();

    rows.sort((a, b) {
      final aDate = DateTime.tryParse((a['start_date'] ?? '').toString()) ??
          DateTime(1970);
      final bDate = DateTime.tryParse((b['start_date'] ?? '').toString()) ??
          DateTime(1970);
      return bDate.compareTo(aDate);
    });

    return rows;
  }

  // Subscribe to changes for a user's history to refresh UI
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>> subscribeUserHistory(
    String userId,
    void Function() onChange,
  ) {
    return _firestore
        .collection('riwayat')
        .where('user_id', isEqualTo: userId)
        .snapshots()
        .listen((_) => onChange());
  }
}
