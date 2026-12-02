import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:hikepass_app/app/config/firebase_config.dart';
import 'package:hikepass_app/app/models/laporan_model.dart';
import 'package:hikepass_app/app/services/cloudinary_service.dart';

class LaporanService {
  final FirebaseFirestore _firestore = FirebaseConfig.firestore;
  static const String collectionName = 'laporan';
  static const String cloudinaryFolder = 'laporan-foto';

  Future<String?> uploadFoto(File foto) async {
    try {
      return await CloudinaryService.uploadImage(
        foto,
        folder: cloudinaryFolder,
      );
    } catch (e) {
      throw Exception('Gagal upload foto: $e');
    }
  }

  Future<void> deleteFoto(String fotoUrl) async {
    // Unsigned Cloudinary upload tidak menghapus file langsung dari client demi keamanan API secret.
    debugPrint('Info: skip hapus file remote Cloudinary untuk $fotoUrl');
  }

  Future<LaporanModel> createLaporan(LaporanModel laporan) async {
    try {
      final docRef = _firestore.collection(collectionName).doc();
      final now = DateTime.now().toIso8601String();
      final userId = FirebaseConfig.auth.currentUser?.uid;

      final payload = {
        ...laporan.toJson(),
        'id': docRef.id,
        'user_id': ?userId,
        'created_at': now,
        'updated_at': now,
      };

      await docRef.set(payload);
      return LaporanModel.fromJson(payload);
    } catch (e) {
      throw Exception('Gagal membuat laporan: $e');
    }
  }

  Future<List<LaporanModel>> getAllLaporan({
    int? limit,
    int? offset,
  }) async {
    try {
      final snapshot = await _firestore.collection(collectionName).get();
      final items =
          snapshot.docs
              .map(
                (doc) => LaporanModel.fromJson({'id': doc.id, ...doc.data()}),
              )
              .toList()
            ..sort(
              (a, b) => (b.createdAt ?? b.tanggalKejadian).compareTo(
                a.createdAt ?? a.tanggalKejadian,
              ),
            );

      final start = (offset != null && offset > 0) ? offset : 0;
      if (start >= items.length) return [];

      final sliced = items.sublist(start);
      if (limit != null && limit > 0) {
        return sliced.take(limit).toList();
      }
      return sliced;
    } catch (e) {
      throw Exception('Gagal mengambil data laporan: $e');
    }
  }

  Future<LaporanModel?> getLaporanById(String id) async {
    try {
      final doc = await _firestore.collection(collectionName).doc(id).get();
      if (!doc.exists || doc.data() == null) return null;

      return LaporanModel.fromJson({'id': doc.id, ...doc.data()!});
    } catch (e) {
      throw Exception('Gagal mengambil laporan: $e');
    }
  }

  Future<LaporanModel> updateLaporan(String id, LaporanModel laporan) async {
    try {
      final now = DateTime.now().toIso8601String();
      final payload = {
        ...laporan.toJson(),
        'id': id,
        'updated_at': now,
      };

      await _firestore
          .collection(collectionName)
          .doc(id)
          .set(payload, SetOptions(merge: true));

      return LaporanModel.fromJson(payload);
    } catch (e) {
      throw Exception('Gagal update laporan: $e');
    }
  }

  Future<void> deleteLaporan(String id) async {
    try {
      await _firestore.collection(collectionName).doc(id).delete();
    } catch (e) {
      throw Exception('Gagal hapus laporan: $e');
    }
  }

  Future<List<LaporanModel>> searchLaporan(String keyword) async {
    try {
      final lower = keyword.trim().toLowerCase();
      final all = await getAllLaporan();
      if (lower.isEmpty) return all;

      return all.where((item) {
        return item.namaPelapor.toLowerCase().contains(lower) ||
            item.lokasiKejadian.toLowerCase().contains(lower);
      }).toList();
    } catch (e) {
      throw Exception('Gagal mencari laporan: $e');
    }
  }

  Future<List<LaporanModel>> getLaporanByDateRange(
    DateTime startDate,
    DateTime endDate,
  ) async {
    try {
      final startStr = startDate.toIso8601String().split('T')[0];
      final endStr = endDate.toIso8601String().split('T')[0];

      final snapshot = await _firestore
          .collection(collectionName)
          .where('tanggal_kejadian', isGreaterThanOrEqualTo: startStr)
          .where('tanggal_kejadian', isLessThanOrEqualTo: endStr)
          .get();

      final items =
          snapshot.docs
              .map(
                (doc) => LaporanModel.fromJson({'id': doc.id, ...doc.data()}),
              )
              .toList()
            ..sort((a, b) => b.tanggalKejadian.compareTo(a.tanggalKejadian));

      return items;
    } catch (e) {
      throw Exception('Gagal mengambil laporan berdasarkan tanggal: $e');
    }
  }
}
