import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import '../config/firebase_config.dart';
import 'cloudinary_service.dart';
import 'riwayat_service.dart';

class ReservasiService extends GetxService {
  FirebaseFirestore get _firestore => FirebaseConfig.firestore;

  Future<void> upsertReservation(Map<String, dynamic> data) async {
    final docId =
        (data['id'] ?? 'resv-${DateTime.now().millisecondsSinceEpoch}')
            .toString();
    final userId = data['userId'] ?? FirebaseConfig.auth.currentUser?.uid;

    final payload = {
      'id': docId,
      'code': data['code'],
      'mountain_name': data['mountainName'],
      'hiking_trail': data['hikingTrail'],
      'start_date': (data['startDate'] is DateTime)
          ? (data['startDate'] as DateTime).toIso8601String()
          : data['startDate'],
      'ticket_price': data['ticketPrice'],
      'ticket_count': data['ticketCount'],
      'hikers': data['hikers'],
      'user_id': ?userId,
      if (data['status'] != null) 'status': data['status'],
      'updated_at': DateTime.now().toIso8601String(),
    };

    try {
      print('Upserting reservation: ${data['code']}');
      await _firestore
          .collection('reservasi')
          .doc(docId)
          .set(payload, SetOptions(merge: true));
      print('Reservation upserted successfully: $docId');
    } catch (e) {
      print('Error upserting reservation: $e');
      rethrow;
    }
  }

  Future<void> upsertPayment(Map<String, dynamic> data) async {
    final paymentId =
        (data['paymentId'] ??
                data['paymentCode'] ??
                'pay-${DateTime.now().millisecondsSinceEpoch}')
            .toString();
    final reservasiId = (data['reservasiId'] ?? '').toString();

    final payload = {
      'id': paymentId,
      'reservasi_id': reservasiId,
      'code': data['paymentCode'],
      'total': data['totalPrice'],
      'date': (data['paymentDate'] is DateTime)
          ? (data['paymentDate'] as DateTime).toIso8601String()
          : data['paymentDate'],
      'status': 'paid',
      'updated_at': DateTime.now().toIso8601String(),
    };

    try {
      print('Upserting payment: ${data["paymentCode"]}');
      await _firestore
          .collection('payment')
          .doc(paymentId)
          .set(payload, SetOptions(merge: true));
      print('Payment upserted successfully: $paymentId');

      if (reservasiId.isNotEmpty) {
        await _firestore.collection('reservasi').doc(reservasiId).set({
          'payment_status': 'lunas',
          'payment_code': data['paymentCode'],
          'hiking_status': 'menunggu',
          'updated_at': DateTime.now().toIso8601String(),
        }, SetOptions(merge: true));
      }

      try {
        final reservasiDoc = await _firestore
            .collection('reservasi')
            .doc(reservasiId)
            .get();

        if (!reservasiDoc.exists || reservasiDoc.data() == null) {
          throw Exception('Reservasi $reservasiId tidak ditemukan');
        }

        final reservasiRow = {'id': reservasiDoc.id, ...reservasiDoc.data()!};

        final riwayatService = Get.isRegistered<RiwayatService>()
            ? Get.find<RiwayatService>()
            : Get.put(RiwayatService(), permanent: true);

        final userId = data['userId'] ?? FirebaseConfig.auth.currentUser?.uid;

        await riwayatService.addFromPaymentAndUpsert(
          reservasiRow: reservasiRow,
          paymentRow: payload,
          userId: userId,
        );
      } catch (e) {
        print('ERROR creating history after payment: $e');
        rethrow;
      }
    } catch (e) {
      print('Error upserting payment: $e');
      rethrow;
    }
  }

  Future<Map<String, dynamic>> createReservation({
    required String code,
    required String mountainName,
    required String hikingTrail,
    required DateTime startDate,
    required List<dynamic> hikers,
    required int ticketPrice,
    String? userId,
    Map<String, dynamic>? payment,
  }) async {
    final docRef = _firestore.collection('reservasi').doc();
    final uid = userId ?? FirebaseConfig.auth.currentUser?.uid;
    final now = DateTime.now().toIso8601String();

    final reservationPayload = {
      'id': docRef.id,
      'code': code,
      'mountain_name': mountainName,
      'hiking_trail': hikingTrail,
      'start_date': startDate.toIso8601String(),
      'ticket_price': ticketPrice,
      'ticket_count': hikers.length,
      'hikers': hikers,
      'user_id': ?uid,
      'status': 'active',
      'created_at': now,
      'updated_at': now,
    };

    await docRef.set(reservationPayload);

    if (payment != null) {
      final payRef = _firestore.collection('payment').doc();
      final paymentPayload = {
        'id': payRef.id,
        'reservasi_id': docRef.id,
        'code': payment['code'],
        'total': payment['total'],
        'date': (payment['date'] is DateTime)
            ? (payment['date'] as DateTime).toIso8601String()
            : payment['date'],
        'status': payment['status'] ?? 'paid',
        'created_at': now,
      };

      await payRef.set(paymentPayload);
    }

    return reservationPayload;
  }

  Future<List<Map<String, dynamic>>> fetchReservationsByUser(
    String userId,
  ) async {
    final snapshot = await _firestore
        .collection('reservasi')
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

  Future<void> cancelReservation(String reservasiId) async {
    try {
      await _firestore.collection('reservasi').doc(reservasiId).update({
        'status': 'canceled',
        'updated_at': DateTime.now().toIso8601String(),
      });
    } catch (_) {
      await _firestore.collection('reservasi').doc(reservasiId).delete();
    }
  }

  Future<Map<String, dynamic>?> fetchReservationById(String reservasiId) async {
    try {
      final doc = await _firestore
          .collection('reservasi')
          .doc(reservasiId)
          .get();
      if (!doc.exists || doc.data() == null) return null;
      return {'id': doc.id, ...doc.data()!};
    } catch (e) {
      print('Error fetching reservation: $e');
      return null;
    }
  }

  Future<Map<String, dynamic>?> fetchPaymentByReservasiId(
    String reservasiId,
  ) async {
    try {
      final snapshot = await _firestore
          .collection('payment')
          .where('reservasi_id', isEqualTo: reservasiId)
          .limit(1)
          .get();
      if (snapshot.docs.isEmpty) return null;
      final doc = snapshot.docs.first;
      return {'id': doc.id, ...doc.data()};
    } catch (e) {
      print('No payment found for reservation: $e');
      return null;
    }
  }

  Future<void> updateReservationStatus(
    String reservasiId,
    String status,
  ) async {
    try {
      await _firestore.collection('reservasi').doc(reservasiId).update({
        'status': status,
        'updated_at': DateTime.now().toIso8601String(),
      });
      print('Reservation status updated to: $status');
    } catch (e) {
      print('Error updating reservation status: $e');
      rethrow;
    }
  }

  /// Subscribe to changes for a specific reservation (Firestore snapshots)
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>
  subscribeReservation(String reservasiId, void Function() onChange) {
    return _firestore
        .collection('reservasi')
        .doc(reservasiId)
        .snapshots()
        .listen((_) => onChange());
  }

  Future<int> getReservationCountByUser(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('reservasi')
          .where('user_id', isEqualTo: userId)
          .get();
      return snapshot.docs
          .where((d) => (d.data()['status'] ?? '') == 'active')
          .length;
    } catch (e) {
      print('Error getting reservation count: $e');
      return 0;
    }
  }

  Future<String> uploadFoto(File foto) async {
    return CloudinaryService.uploadImage(foto, folder: 'ktp');
  }
}
