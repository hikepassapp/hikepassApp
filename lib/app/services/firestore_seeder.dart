import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../config/firebase_config.dart';

/// Seeder otomatis & idempoten untuk mengisi koleksi `berita`, `paket_wisata`,
/// dan `informasi` di Cloud Firestore jika masih kosong (khusus demo/prototype).
class FirestoreSeeder {
  static bool _checkedInSession = false;

  static Future<void> seedIfEmpty({bool force = false}) async {
    if (_checkedInSession && !force) return;

    final firestore = FirebaseConfig.firestore;

    try {
      final results = await Future.wait([
        _seedCollectionIfEmpty(
          firestore,
          collection: 'berita',
          items: _beritaDemoData,
          force: force,
        ),
        _seedCollectionIfEmpty(
          firestore,
          collection: 'paket_wisata',
          items: _paketWisataDemoData,
          force: force,
        ),
        _seedCollectionIfEmpty(
          firestore,
          collection: 'informasi',
          items: _informasiDemoData,
          force: force,
        ),
      ]);

      final seededCount = results.where((seeded) => seeded).length;
      if (seededCount > 0) {
        debugPrint(
          'FirestoreSeeder: Berhasil mengisi $seededCount koleksi demo.',
        );
      }
      _checkedInSession = true;
    } catch (e) {
      // Tidak menggagalkan startup (misal user belum login & rules butuh auth untuk write)
      debugPrint('FirestoreSeeder dilewati: $e');
    }
  }

  static Future<bool> _seedCollectionIfEmpty(
    FirebaseFirestore firestore, {
    required String collection,
    required Map<String, Map<String, dynamic>> items,
    bool force = false,
  }) async {
    if (!force) {
      final existing = await firestore.collection(collection).limit(1).get();
      if (existing.docs.isNotEmpty) {
        return false;
      }
    }

    final batch = firestore.batch();
    for (final entry in items.entries) {
      final docRef = firestore.collection(collection).doc(entry.key);
      batch.set(docRef, {'id': entry.key, ...entry.value});
    }
    await batch.commit();
    return true;
  }

  static final Map<String, Map<String, dynamic>> _beritaDemoData = {
    'berita-1': {
      'title': 'Pembukaan Jalur Pendakian Gunung Puntang Musim Kemarau',
      'kategori': 'Berita',
      'tanggal': '12 November 2026',
      'author': 'Tim Pengelola HikePass',
      'image_url': 'assets/images/banner1.png',
      'intro_text':
          'Pengelola kawasan wisata alam Gunung Puntang resmi membuka kembali seluruh jalur pendakian dengan sistem kuota harian berbasis reservasi digital HikePass.',
      'content_sections': [
        {
          'title': 'Sistem Kuota dan Reservasi Online',
          'content':
              'Setiap pendaki wajib melakukan pemesanan tiket secara daring melalui aplikasi HikePass minimal H-1 sebelum keberangkatan untuk menjaga daya dukung ekosistem jalur.',
        },
        {
          'title': 'Pemeriksaan Perlengkapan Wajib',
          'content':
              'Petugas pos pendaftaran akan melakukan pemeriksaan perlengkapan standar keselamatan seperti jaket tahan angin, lampu kepala, jas hujan, serta kantong sampah bawa turun.',
        },
        {
          'title': 'Jam Operasional Check-In & Check-Out',
          'content':
              'Layanan check-in pendaki dibuka mulai pukul 06.00 hingga 16.00 WIB. Seluruh pendaki diwajibkan melapor check-out melalui fitur Hiking di aplikasi setelah turun.',
        },
      ],
      'source_title': 'Pengelola Wisata Alam Gunung Puntang',
      'source_url': 'https://hikepass.example.com/berita/pembukaan-jalur',
      'created_at': '2026-11-12T08:00:00.000Z',
    },
    'berita-2': {
      'title': 'Aksi Bersih Gunung & Penanaman 500 Bibit Pohon Endemik',
      'kategori': 'Acara',
      'tanggal': '20 November 2026',
      'author': 'Komunitas Rimba Bandung',
      'image_url': 'assets/images/banner2.png',
      'intro_text':
          'Lebih dari 150 relawan pendaki bergabung dalam kegiatan bersih jalur dan konservasi di sekitar Pos Panorama hingga Puncak Mega Gunung Puntang.',
      'content_sections': [
        {
          'title': 'Kolaborasi Relawan dan Pengelola',
          'content':
              'Kegiatan ini bertujuan mengurangi jejak sampah plastik di area perkemahan serta mengedukasi pendaki pemula mengenai prinsip Leave No Trace.',
        },
        {
          'title': 'Penanaman Bibit Rasamala dan Puspa',
          'content':
              'Sebanyak 500 bibit pohon endemik ditanam di lereng terbuka untuk membantu menjaga resapan air dan mencegah erosi saat musim hujan tiba.',
        },
      ],
      'source_title': 'Komunitas Rimba Bandung',
      'source_url': 'https://hikepass.example.com/berita/aksi-bersih-gunung',
      'created_at': '2026-11-20T09:30:00.000Z',
    },
    'berita-3': {
      'title': 'Tips Menghadapi Perubahan Cuaca Ekstrem di Jalur Pegunungan',
      'kategori': 'Edukasi',
      'tanggal': '28 November 2026',
      'author': 'Tim SAR & Edukasi Pendakian',
      'image_url': 'assets/images/banner3.png',
      'intro_text':
          'Cuaca di kawasan pegunungan dapat berubah cepat dalam hitungan menit. Persiapan fisik dan manajemen perjalanan menjadi kunci keselamatan utama.',
      'content_sections': [
        {
          'title': 'Pantau Prakiraan Cuaca Sebelum Berangkat',
          'content':
              'Gunakan fitur cuaca di beranda HikePass dan hindari memaksakan pendakian menuju puncak ketika kabut tebal atau petir mulai muncul.',
        },
        {
          'title': 'Terapkan Sistem Layering Pakaian',
          'content':
              'Gunakan lapisan base layer cepat kering, mid layer hangat seperti fleece, dan outer layer tahan air serta angin untuk mencegah hipotermia.',
        },
      ],
      'source_title': 'Edukasi Keselamatan Pendakian',
      'source_url': 'https://hikepass.example.com/berita/tips-cuaca-ekstrem',
      'created_at': '2026-11-28T07:15:00.000Z',
    },
    'berita-4': {
      'title': 'Pembaruan Titik Pos Evakuasi & Rambu Jalur Cinyiruan',
      'kategori': 'Pengumuman',
      'tanggal': '01 Desember 2026',
      'author': 'Tim Pengelola HikePass',
      'image_url': 'assets/images/banner4.png',
      'intro_text':
          'Sebanyak 18 papan petunjuk arah reflektif dan 2 shelter darurat baru telah dipasang di sepanjang Jalur Cinyiruan untuk meningkatkan keamanan pendaki.',
      'content_sections': [
        {
          'title': 'Rambu Reflektif untuk Pendakian Dini Hari',
          'content':
              'Papan penunjuk kini dilengkapi stiker pemantul cahaya sehingga mudah terlihat saat terkena sinar headlamp pada perjalanan malam atau subuh.',
        },
        {
          'title': 'Gunakan Fitur Laporan Darurat',
          'content':
              'Apabila menemukan kerusakan rambu, pohon tumbang, atau kondisi darurat di jalur, segera laporkan melalui menu Laporan di aplikasi HikePass.',
        },
      ],
      'source_title': 'Pengelola Wisata Alam Gunung Puntang',
      'source_url': 'https://hikepass.example.com/berita/rambu-cinyiruan',
      'created_at': '2026-12-01T10:00:00.000Z',
    },
  };

  static final Map<String, Map<String, dynamic>> _paketWisataDemoData = {
    'paket-1': {
      'title': 'Open Trip Gunung Puntang via Panorama',
      'agen': 'Puntang Adventure',
      'trip_type': 'Open Trip',
      'date': '14 - 15 Des 2026',
      'image_url': 'assets/images/gunung-puntang.jpg',
      'description':
          'Nikmati pengalaman mendaki Gunung Puntang dengan jalur rindang, situs bersejarah Stasiun Radio Malabar, dan pemandangan matahari terbit dari Puncak Mega bersama pemandu bersertifikat.',
      'rating': 4.9,
      'admin': 'Raka Pratama',
      'tanggal': '14 - 15 Desember 2026',
      'biaya': 'Rp 275.000 / orang',
      'titik_kumpul': 'Basecamp Gunung Puntang, Banjaran, Bandung',
      'jam_keberangkatan': '07.00 WIB',
      'narahubung': '0812-3456-7890',
      'fasilitas': [
        'Tiket masuk & SIMAKSI resmi',
        'Pemandu lokal berpengalaman',
        'Tenda kapasitas 4 orang & matras',
        'Makan 3x selama pendakian',
        'P3K standar & dokumentasi perjalanan',
      ],
      'destinasi': [
        'Situs Stasiun Radio Malabar',
        'Curug Siliwangi',
        'Camp Area Panorama',
        'Puncak Mega (2.223 mdpl)',
      ],
      'created_date': '2026-12-01',
      'created_at': '2026-12-01T08:00:00.000Z',
    },
    'paket-2': {
      'title': 'Tektok Sunrise Puncak Mega Express',
      'agen': 'Bandung Trail Runners',
      'trip_type': 'One Day Trip',
      'date': '20 Des 2026',
      'image_url': 'assets/images/banner(1).png',
      'description':
          'Paket pendakian satu hari (tektok) tanpa menginap, cocok untuk pendaki dengan waktu terbatas yang ingin mengejar panorama pagi di Puncak Mega.',
      'rating': 4.8,
      'admin': 'Nadia Kusuma',
      'tanggal': '20 Desember 2026',
      'biaya': 'Rp 145.000 / orang',
      'titik_kumpul': 'Gerbang Utama Wisata Gunung Puntang',
      'jam_keberangkatan': '03.30 WIB',
      'narahubung': '0813-9876-5432',
      'fasilitas': [
        'Tiket masuk & asuransi kawasan',
        'Leader & sweeper bersertifikat',
        'Sarapan hangat & kopi Puntang',
        'Trekking pole pinjaman (terbatas)',
      ],
      'destinasi': [
        'Pos 1 Hutan Pinus',
        'Pos 3 Sumber Air',
        'Puncak Mega Gunung Puntang',
      ],
      'created_date': '2026-11-29',
      'created_at': '2026-11-29T08:00:00.000Z',
    },
    'paket-3': {
      'title': 'Family Camping & Edukasi Kopi Puntang',
      'agen': 'Lestari Camp Organizer',
      'trip_type': 'Camping Ceria',
      'date': '26 - 27 Des 2026',
      'image_url': 'assets/images/banner(5).png',
      'description':
          'Kemah santai ramah pemula dan keluarga di tepi sungai jernih Gunung Puntang, lengkap dengan tur kebun kopi lokal dan sesi seduh manual.',
      'rating': 4.9,
      'admin': 'Dimas Saputra',
      'tanggal': '26 - 27 Desember 2026',
      'biaya': 'Rp 320.000 / orang',
      'titik_kumpul': 'Area Parkir Camping Ground Puntang',
      'jam_keberangkatan': '13.00 WIB',
      'narahubung': '0852-1122-3344',
      'fasilitas': [
        'Tenda dome premium + sleeping bag',
        'Makan malam BBQ & sarapan pagi',
        'Workshop seduh Kopi Arabika Puntang',
        'Akses toilet bersih & mushola',
      ],
      'destinasi': [
        'Camping Ground Sungai Cigeureuh',
        'Kolam Cinta & Goa Belanda',
        'Kebun Kopi Lokal Puntang',
      ],
      'created_date': '2026-11-25',
      'created_at': '2026-11-25T08:00:00.000Z',
    },
    'paket-4': {
      'title': 'Eksplorasi Jalur Cinyiruan 2H1M',
      'agen': 'Jabar Outdoor Club',
      'trip_type': 'Private Trip',
      'date': '02 - 03 Jan 2027',
      'image_url': 'assets/images/banner(6).png',
      'description':
          'Rasakan suasana hutan hujan tropis yang tenang melewati jalur Cinyiruan dengan jadwal fleksibel untuk rombongan privat maksimal 8 orang.',
      'rating': 4.7,
      'admin': 'Fajar Nugroho',
      'tanggal': '02 - 03 Januari 2027',
      'biaya': 'Rp 350.000 / orang',
      'titik_kumpul': 'Pos Pendakian Cinyiruan',
      'jam_keberangkatan': '08.00 WIB',
      'narahubung': '0857-4455-6677',
      'fasilitas': [
        'Tiket reservasi & izin pendakian',
        'Private guide & porter tim',
        'Logistik & alat masak lengkap',
        'Dokumentasi foto & video',
      ],
      'destinasi': [
        'Hutan Lumut Cinyiruan',
        'Shelter Camp Atas',
        'Puncak Mega Gunung Puntang',
      ],
      'created_date': '2026-11-20',
      'created_at': '2026-11-20T08:00:00.000Z',
    },
    'paket-5': {
      'title': 'Workshop Navigasi Darat & Survival Pemula',
      'agen': 'Akademi Pendaki Nusantara',
      'trip_type': 'Edukasi',
      'date': '09 - 10 Jan 2027',
      'image_url': 'assets/images/banner(7).png',
      'description':
          'Pelatihan langsung di alam terbuka mengenai pembacaan peta topografi, penggunaan kompas bidik, manajemen logistik, serta pertolongan pertama di gunung.',
      'rating': 5.0,
      'admin': 'Budi Santoso',
      'tanggal': '09 - 10 Januari 2027',
      'biaya': 'Rp 290.000 / orang',
      'titik_kumpul': 'Aula Basecamp Gunung Puntang',
      'jam_keberangkatan': '07.30 WIB',
      'narahubung': '0811-2233-4455',
      'fasilitas': [
        'Modul & sertifikat pelatihan',
        'Peta topografi & kompas praktik',
        'Instruktur bersertifikat BNSP',
        'Konsumsi 3x & area camp',
      ],
      'destinasi': [
        'Basecamp Gunung Puntang',
        'Jalur Simulasi Navigasi Hutan Pinus',
        'Area Camp Pos 2',
      ],
      'created_date': '2026-11-18',
      'created_at': '2026-11-18T08:00:00.000Z',
    },
  };

  static final Map<String, Map<String, dynamic>> _informasiDemoData = {
    'informasi-peraturan': {
      'kategori': 'peraturan',
      'image_url': 'assets/images/peraturan-banner.png',
      'urutan': 1,
      'created_at': '2026-11-01T08:00:00.000Z',
      'updated_at': '2026-11-01T08:00:00.000Z',
      'informasi_content': [
        {
          'id': 'peraturan-1',
          'informasi_id': 'informasi-peraturan',
          'title': 'Wajib Reservasi & Identitas Asli',
          'description':
              'Setiap pendaki wajib melakukan reservasi online melalui aplikasi HikePass dan menunjukkan identitas resmi (KTP/SIM/Kartu Pelajar) yang sesuai saat check-in di pos pendaftaran.',
          'urutan': 1,
        },
        {
          'id': 'peraturan-2',
          'informasi_id': 'informasi-peraturan',
          'title': 'Bawa Turun Seluruh Sampah',
          'description':
              'Dilarang keras membuang sampah di sepanjang jalur maupun area perkemahan. Petugas akan memeriksa daftar barang bawaan saat check-in dan check-out.',
          'urutan': 2,
        },
        {
          'id': 'peraturan-3',
          'informasi_id': 'informasi-peraturan',
          'title': 'Dilarang Membuat Api Unggun & Merusak Flora/Fauna',
          'description':
              'Untuk mencegah kebakaran hutan, penggunaan api unggun dilarang. Gunakan kompor portabel dengan bijak serta jangan memetik tanaman atau mengganggu satwa liar.',
          'urutan': 3,
        },
        {
          'id': 'peraturan-4',
          'informasi_id': 'informasi-peraturan',
          'title': 'Patuhi Jalur Resmi & Batas Waktu',
          'description':
              'Pendaki dilarang memotong jalur (vandalisme jalur) dan wajib melapor check-out sebelum batas waktu maksimal agar tidak dinyatakan hilang.',
          'urutan': 4,
        },
      ],
    },
    'informasi-tips': {
      'kategori': 'tips',
      'image_url': 'assets/images/tips-banner.png',
      'urutan': 2,
      'created_at': '2026-11-01T08:00:00.000Z',
      'updated_at': '2026-11-01T08:00:00.000Z',
      'informasi_content': [
        {
          'id': 'tips-1',
          'informasi_id': 'informasi-tips',
          'title': 'Latihan Fisik Minimal 1 Minggu Sebelumnya',
          'description':
              'Lakukan latihan kardio ringan seperti jogging, naik turun tangga, dan peregangan otot kaki agar tubuh siap menghadapi tanjakan panjang.',
          'urutan': 1,
        },
        {
          'id': 'tips-2',
          'informasi_id': 'informasi-tips',
          'title': 'Packing Efisien & Tahan Air',
          'description':
              'Bungkus pakaian ganti, sleeping bag, dan barang elektronik menggunakan dry bag atau plastik tebal untuk mengantisipasi hujan mendadak.',
          'urutan': 2,
        },
        {
          'id': 'tips-3',
          'informasi_id': 'informasi-tips',
          'title': 'Jaga Hidrasi dan Asupan Energi',
          'description':
              'Minum air sedikit demi sedikit secara teratur dan bawa camilan berkalori tinggi seperti kurma, kacang, atau cokelat untuk menjaga stamina di jalur.',
          'urutan': 3,
        },
      ],
    },
    'informasi-umum': {
      'kategori': 'umum',
      'image_url': 'assets/images/umum-banner.png',
      'urutan': 3,
      'created_at': '2026-11-01T08:00:00.000Z',
      'updated_at': '2026-11-01T08:00:00.000Z',
      'informasi_content': [
        {
          'id': 'umum-1',
          'informasi_id': 'informasi-umum',
          'title': 'Profil Kawasan Gunung Puntang',
          'description':
              'Gunung Puntang terletak di Kecamatan Cimaung, Kabupaten Bandung, Jawa Barat dengan ketinggian Puncak Mega sekitar 2.223 mdpl dan dikenal kaya nilai sejarah serta hutan pinus yang sejuk.',
          'urutan': 1,
        },
        {
          'id': 'umum-2',
          'informasi_id': 'informasi-umum',
          'title': 'Jalur Pendakian Resmi',
          'description':
              'Terdapat dua jalur utama yang dapat dipesan melalui HikePass, yaitu Jalur Panorama dan Jalur Cinyiruan dengan estimasi waktu tempuh 4 hingga 6 jam menuju puncak.',
          'urutan': 2,
        },
        {
          'id': 'umum-3',
          'informasi_id': 'informasi-umum',
          'title': 'Fasilitas Basecamp & Kontak Darurat',
          'description':
              'Area basecamp menyediakan lahan parkir, mushola, toilet, warung logistik, serta pos petugas jaga 24 jam yang terhubung dengan fitur Laporan di aplikasi.',
          'urutan': 3,
        },
      ],
    },
  };
}
