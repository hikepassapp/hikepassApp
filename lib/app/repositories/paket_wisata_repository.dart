import 'package:cloud_firestore/cloud_firestore.dart';
import '../config/firebase_config.dart';
import '../models/paket_wisata_model.dart';

class PaketWisataRepository {
  final FirebaseFirestore _firestore = FirebaseConfig.firestore;
  static const String _collection = 'paket_wisata';

  DateTime _parseCreatedAt(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.tryParse(value) ?? DateTime(1970);
    return DateTime(1970);
  }

  List<PaketWisataModel> _mapAndSortDocs(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    final sorted = [...docs]
      ..sort(
        (a, b) => _parseCreatedAt(
          b.data()['created_at'],
        ).compareTo(_parseCreatedAt(a.data()['created_at'])),
      );

    return sorted
        .map((doc) => PaketWisataModel.fromJson({'id': doc.id, ...doc.data()}))
        .toList();
  }

  // Get all paket wisata
  Future<List<PaketWisataModel>> getAllPaketWisata() async {
    try {
      final snapshot = await _firestore.collection(_collection).get();
      return _mapAndSortDocs(snapshot.docs);
    } catch (e) {
      throw Exception('Gagal mengambil data paket wisata: $e');
    }
  }

  // Get paket wisata by ID
  Future<PaketWisataModel?> getPaketWisataById(String id) async {
    try {
      final doc = await _firestore.collection(_collection).doc(id).get();
      if (!doc.exists || doc.data() == null) return null;

      return PaketWisataModel.fromJson({'id': doc.id, ...doc.data()!});
    } catch (e) {
      throw Exception('Gagal mengambil detail paket wisata: $e');
    }
  }

  // Get limited paket wisata for home page
  Future<List<PaketWisataModel>> getHomePaketWisata({int limit = 5}) async {
    try {
      final all = await getAllPaketWisata();
      return all.take(limit).toList();
    } catch (e) {
      throw Exception('Gagal mengambil data paket wisata: $e');
    }
  }

  // Search paket wisata (client-side case-insensitive substring match pengganti ilike)
  Future<List<PaketWisataModel>> searchPaketWisata(String query) async {
    try {
      final keyword = query.trim().toLowerCase();
      final all = await getAllPaketWisata();
      if (keyword.isEmpty) return all;

      return all.where((item) {
        return item.title.toLowerCase().contains(keyword) ||
            item.description.toLowerCase().contains(keyword);
      }).toList();
    } catch (e) {
      throw Exception('Gagal mencari paket wisata: $e');
    }
  }
}
