import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../config/firebase_config.dart';
import '../models/informasi_model.dart';

class InformasiRepository {
  final FirebaseFirestore _firestore = FirebaseConfig.firestore;
  static const String _collection = 'informasi';
  static const String _subCollection = 'informasi_content';

  Future<InformasiModel> _buildModelWithContents(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) async {
    final data = {'id': doc.id, ...?doc.data()};
    var model = InformasiModel.fromJson(data);

    // Jika contents belum tersimpan sebagai embedded array, cek subcollection
    if (model.contents.isEmpty) {
      final subSnap = await doc.reference.collection(_subCollection).get();
      if (subSnap.docs.isNotEmpty) {
        final subContents =
            subSnap.docs
                .map(
                  (c) => InformasiContent.fromJson({
                    'id': c.id,
                    'informasi_id': doc.id,
                    ...c.data(),
                  }),
                )
                .toList()
              ..sort((a, b) => a.urutan.compareTo(b.urutan));
        model = model.copyWith(contents: subContents);
      }
    }

    return model;
  }

  // Get informasi by kategori dengan contents
  Future<InformasiModel?> getInformasiByKategori(String kategori) async {
    try {
      debugPrint('Fetching informasi for kategori: $kategori');

      final snapshot = await _firestore
          .collection(_collection)
          .where('kategori', isEqualTo: kategori)
          .limit(1)
          .get();

      if (snapshot.docs.isEmpty) return null;

      final model = await _buildModelWithContents(snapshot.docs.first);
      debugPrint(
        'Found informasi: ${model.kategori} (${model.contents.length} items)',
      );
      return model;
    } catch (e, stackTrace) {
      debugPrint('Error getInformasiByKategori: $e');
      debugPrint('StackTrace: $stackTrace');
      throw Exception('Gagal mengambil informasi: $e');
    }
  }

  // Get all informasi dengan contents
  Future<List<InformasiModel>> getAllInformasi() async {
    try {
      debugPrint('Fetching all informasi...');

      final snapshot = await _firestore.collection(_collection).get();
      final items = <InformasiModel>[];

      for (final doc in snapshot.docs) {
        items.add(await _buildModelWithContents(doc));
      }

      items.sort((a, b) => a.urutan.compareTo(b.urutan));
      debugPrint('Found ${items.length} informasi records');
      return items;
    } catch (e, stackTrace) {
      debugPrint('Error getAllInformasi: $e');
      debugPrint('StackTrace: $stackTrace');
      throw Exception('Gagal mengambil semua informasi: $e');
    }
  }

  // Get informasi by ID
  Future<InformasiModel?> getInformasiById(String id) async {
    try {
      debugPrint('Fetching informasi by ID: $id');

      final doc = await _firestore.collection(_collection).doc(id).get();
      if (!doc.exists || doc.data() == null) return null;

      return await _buildModelWithContents(doc);
    } catch (e) {
      debugPrint('Error getInformasiById: $e');
      throw Exception('Gagal mengambil informasi: $e');
    }
  }

  // Get only contents by informasi_id
  Future<List<InformasiContent>> getContentsByInformasiId(
    String informasiId,
  ) async {
    try {
      final info = await getInformasiById(informasiId);
      return info?.contents ?? [];
    } catch (e) {
      debugPrint('Error getContentsByInformasiId: $e');
      throw Exception('Gagal mengambil contents: $e');
    }
  }

  // Insert informasi baru (Admin only)
  Future<InformasiModel> createInformasi({
    required String kategori,
    required String imageUrl,
    int urutan = 0,
  }) async {
    try {
      final now = DateTime.now().toIso8601String();
      final docRef = _firestore.collection(_collection).doc();
      final payload = {
        'id': docRef.id,
        'kategori': kategori,
        'image_url': imageUrl,
        'urutan': urutan,
        'informasi_content': <Map<String, dynamic>>[],
        'created_at': now,
        'updated_at': now,
      };

      await docRef.set(payload);
      return InformasiModel.fromJson(payload);
    } catch (e) {
      debugPrint('Error createInformasi: $e');
      throw Exception('Gagal membuat informasi: $e');
    }
  }

  // Insert content baru ke embedded array informasi_content
  Future<InformasiContent> createContent({
    required String informasiId,
    required String title,
    required String description,
    int urutan = 0,
  }) async {
    try {
      final now = DateTime.now().toIso8601String();
      final contentId = 'content-${DateTime.now().millisecondsSinceEpoch}';
      final contentData = {
        'id': contentId,
        'informasi_id': informasiId,
        'title': title,
        'description': description,
        'urutan': urutan,
        'created_at': now,
        'updated_at': now,
      };

      await _firestore.collection(_collection).doc(informasiId).update({
        'informasi_content': FieldValue.arrayUnion([contentData]),
        'updated_at': now,
      });

      return InformasiContent.fromJson(contentData);
    } catch (e) {
      debugPrint('Error createContent: $e');
      throw Exception('Gagal membuat content: $e');
    }
  }

  // Update informasi (Admin only)
  Future<void> updateInformasi(String id, Map<String, dynamic> updates) async {
    try {
      await _firestore.collection(_collection).doc(id).update({
        ...updates,
        'updated_at': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      debugPrint('Error updateInformasi: $e');
      throw Exception('Gagal update informasi: $e');
    }
  }

  // Update content di dalam dokumen informasi (mencari di seluruh dokumen)
  Future<void> updateContent(String id, Map<String, dynamic> updates) async {
    try {
      final now = DateTime.now().toIso8601String();
      final snapshot = await _firestore.collection(_collection).get();

      for (final doc in snapshot.docs) {
        final rawList = doc.data()['informasi_content'];
        if (rawList is List) {
          final list = rawList
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          final idx = list.indexWhere((item) => item['id'] == id);
          if (idx != -1) {
            list[idx] = {...list[idx], ...updates, 'updated_at': now};
            await doc.reference.update({
              'informasi_content': list,
              'updated_at': now,
            });
            return;
          }
        }
      }
    } catch (e) {
      debugPrint('Error updateContent: $e');
      throw Exception('Gagal update content: $e');
    }
  }

  // Delete informasi beserta subcollection jika ada
  Future<void> deleteInformasi(String id) async {
    try {
      final docRef = _firestore.collection(_collection).doc(id);
      final subSnap = await docRef.collection(_subCollection).get();
      final batch = _firestore.batch();
      for (final subDoc in subSnap.docs) {
        batch.delete(subDoc.reference);
      }
      batch.delete(docRef);
      await batch.commit();
    } catch (e) {
      debugPrint('Error deleteInformasi: $e');
      throw Exception('Gagal delete informasi: $e');
    }
  }

  // Test connection
  Future<bool> testConnection() async {
    try {
      await _firestore.collection(_collection).limit(1).get();
      return true;
    } catch (e) {
      debugPrint('Informasi connection failed: $e');
      return false;
    }
  }
}
