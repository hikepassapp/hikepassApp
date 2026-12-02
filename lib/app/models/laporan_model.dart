import 'package:cloud_firestore/cloud_firestore.dart';

DateTime? _parseOptionalDate(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
  return null;
}

class LaporanModel {
  final String? id;
  final String namaPelapor;
  final DateTime tanggalKejadian;
  final String lokasiKejadian;
  final String deskripsiKejadian;
  final String? fotoUrl;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  LaporanModel({
    this.id,
    required this.namaPelapor,
    required this.tanggalKejadian,
    required this.lokasiKejadian,
    required this.deskripsiKejadian,
    this.fotoUrl,
    this.createdAt,
    this.updatedAt,
  });

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'nama_pelapor': namaPelapor,
      'tanggal_kejadian': tanggalKejadian.toIso8601String().split('T')[0],
      'lokasi_kejadian': lokasiKejadian,
      'deskripsi_kejadian': deskripsiKejadian,
      if (fotoUrl != null) 'foto_url': fotoUrl,
    };
  }

  factory LaporanModel.fromJson(Map<String, dynamic> json) {
    return LaporanModel(
      id: json['id']?.toString(),
      namaPelapor: (json['nama_pelapor'] ?? '').toString(),
      tanggalKejadian:
          _parseOptionalDate(json['tanggal_kejadian']) ?? DateTime.now(),
      lokasiKejadian: (json['lokasi_kejadian'] ?? '').toString(),
      deskripsiKejadian: (json['deskripsi_kejadian'] ?? '').toString(),
      fotoUrl: json['foto_url']?.toString(),
      createdAt: _parseOptionalDate(json['created_at']),
      updatedAt: _parseOptionalDate(json['updated_at']),
    );
  }

  LaporanModel copyWith({
    String? id,
    String? namaPelapor,
    DateTime? tanggalKejadian,
    String? lokasiKejadian,
    String? deskripsiKejadian,
    String? fotoUrl,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return LaporanModel(
      id: id ?? this.id,
      namaPelapor: namaPelapor ?? this.namaPelapor,
      tanggalKejadian: tanggalKejadian ?? this.tanggalKejadian,
      lokasiKejadian: lokasiKejadian ?? this.lokasiKejadian,
      deskripsiKejadian: deskripsiKejadian ?? this.deskripsiKejadian,
      fotoUrl: fotoUrl ?? this.fotoUrl,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  String toString() {
    return 'LaporanModel(id: $id, namaPelapor: $namaPelapor, tanggalKejadian: $tanggalKejadian)';
  }
}
