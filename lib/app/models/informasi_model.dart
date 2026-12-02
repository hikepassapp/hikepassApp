import 'package:cloud_firestore/cloud_firestore.dart';

DateTime? _parseDateTime(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
  return null;
}

class InformasiModel {
  final String id;
  final String kategori; // 'peraturan', 'tips', 'umum'
  final String imageUrl;
  final int urutan;
  final List<InformasiContent> contents;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  InformasiModel({
    required this.id,
    required this.kategori,
    required this.imageUrl,
    this.urutan = 0,
    required this.contents,
    this.createdAt,
    this.updatedAt,
  });

  // Factory constructor untuk parsing JSON dari Firestore
  factory InformasiModel.fromJson(Map<String, dynamic> json) {
    List<InformasiContent> contentsList = [];

    final rawContents = json['informasi_content'] ?? json['contents'];
    if (rawContents is List) {
      contentsList = rawContents
          .map(
            (content) => InformasiContent.fromJson(
              Map<String, dynamic>.from(content as Map),
            ),
          )
          .toList();

      contentsList.sort((a, b) => a.urutan.compareTo(b.urutan));
    }

    return InformasiModel(
      id: (json['id'] ?? '').toString(),
      kategori: (json['kategori'] ?? '').toString(),
      imageUrl: (json['image_url'] ?? '').toString(),
      urutan: (json['urutan'] ?? 0) is int
          ? json['urutan'] as int
          : int.tryParse(json['urutan'].toString()) ?? 0,
      contents: contentsList,
      createdAt: _parseDateTime(json['created_at']),
      updatedAt: _parseDateTime(json['updated_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'kategori': kategori,
      'image_url': imageUrl,
      'urutan': urutan,
      'informasi_content': contents.map((c) => c.toJson()).toList(),
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
    };
  }

  InformasiModel copyWith({
    String? id,
    String? kategori,
    String? imageUrl,
    int? urutan,
    List<InformasiContent>? contents,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return InformasiModel(
      id: id ?? this.id,
      kategori: kategori ?? this.kategori,
      imageUrl: imageUrl ?? this.imageUrl,
      urutan: urutan ?? this.urutan,
      contents: contents ?? this.contents,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class InformasiContent {
  final String id;
  final String informasiId;
  final String title;
  final String description;
  final int urutan;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  InformasiContent({
    this.id = '',
    this.informasiId = '',
    required this.title,
    required this.description,
    this.urutan = 0,
    this.createdAt,
    this.updatedAt,
  });

  factory InformasiContent.fromJson(Map<String, dynamic> json) {
    return InformasiContent(
      id: (json['id'] ?? '').toString(),
      informasiId: (json['informasi_id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      urutan: (json['urutan'] ?? 0) is int
          ? json['urutan'] as int
          : int.tryParse(json['urutan'].toString()) ?? 0,
      createdAt: _parseDateTime(json['created_at']),
      updatedAt: _parseDateTime(json['updated_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'informasi_id': informasiId,
      'title': title,
      'description': description,
      'urutan': urutan,
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
    };
  }

  InformasiContent copyWith({
    String? id,
    String? informasiId,
    String? title,
    String? description,
    int? urutan,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return InformasiContent(
      id: id ?? this.id,
      informasiId: informasiId ?? this.informasiId,
      title: title ?? this.title,
      description: description ?? this.description,
      urutan: urutan ?? this.urutan,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
