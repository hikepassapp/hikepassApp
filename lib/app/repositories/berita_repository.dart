import 'package:cloud_firestore/cloud_firestore.dart';
import '../config/firebase_config.dart';
import '../models/berita_model.dart';

class BeritaRepository {
  final FirebaseFirestore _firestore = FirebaseConfig.firestore;
  static const String _collection = 'berita';

  DateTime _parseCreatedAt(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.tryParse(value) ?? DateTime(1970);
    return DateTime(1970);
  }

  List<BeritaModel> _mapAndSortDocs(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    final sorted = [...docs]
      ..sort(
        (a, b) => _parseCreatedAt(
          b.data()['created_at'],
        ).compareTo(_parseCreatedAt(a.data()['created_at'])),
      );

    return sorted
        .map((doc) => BeritaModel.fromJson({'id': doc.id, ...doc.data()}))
        .toList();
  }

  // Get all berita
  Future<List<BeritaModel>> getAllBerita() async {
    try {
      final snapshot = await _firestore.collection(_collection).get();
      return _mapAndSortDocs(snapshot.docs);
    } catch (e) {
      throw Exception('Gagal mengambil data berita: $e');
    }
  }

  // Get berita by ID
  Future<BeritaModel?> getBeritaById(String id) async {
    try {
      final doc = await _firestore.collection(_collection).doc(id).get();
      if (!doc.exists || doc.data() == null) return null;

      return BeritaModel.fromJson({'id': doc.id, ...doc.data()!});
    } catch (e) {
      throw Exception('Gagal mengambil detail berita: $e');
    }
  }

  // Get limited berita for home page
  Future<List<BeritaModel>> getHomeBerita({int limit = 3}) async {
    try {
      final all = await getAllBerita();
      return all.take(limit).toList();
    } catch (e) {
      throw Exception('Gagal mengambil data berita: $e');
    }
  }

  // Get berita by kategori
  Future<List<BeritaModel>> getBeritaByKategori(String kategori) async {
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('kategori', isEqualTo: kategori)
          .get();

      return _mapAndSortDocs(snapshot.docs);
    } catch (e) {
      throw Exception('Gagal mengambil berita by kategori: $e');
    }
  }

  // Search berita (client-side case-insensitive substring match pengganti ilike)
  Future<List<BeritaModel>> searchBerita(String query) async {
    try {
      final keyword = query.trim().toLowerCase();
      final all = await getAllBerita();
      if (keyword.isEmpty) return all;

      return all.where((item) {
        return item.title.toLowerCase().contains(keyword) ||
            item.introText.toLowerCase().contains(keyword);
      }).toList();
    } catch (e) {
      throw Exception('Gagal mencari berita: $e');
    }
  }
}
