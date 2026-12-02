import 'dart:async';
import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class ErrorHandlingService extends GetxService {
  // Connection status
  final isOnline = true.obs;
  Timer? _connectivityTimer;

  @override
  void onInit() {
    super.onInit();
    _initConnectivityMonitoring();
  }

  @override
  void onClose() {
    _connectivityTimer?.cancel();
    super.onClose();
  }

  // Monitor internet connectivity
  void _initConnectivityMonitoring() {
    _connectivityTimer = Timer.periodic(const Duration(seconds: 10), (
      timer,
    ) async {
      final wasOnline = isOnline.value;
      isOnline.value = await checkConnectivity();

      if (wasOnline && !isOnline.value) {
        _showOfflineSnackbar();
      } else if (!wasOnline && isOnline.value) {
        _showOnlineSnackbar();
      }
    });
  }

  // Check internet connectivity
  Future<bool> checkConnectivity() async {
    try {
      final result = await InternetAddress.lookup(
        'google.com',
      ).timeout(const Duration(seconds: 5));
      return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
    } on SocketException catch (_) {
      return false;
    } on TimeoutException catch (_) {
      return false;
    } catch (_) {
      return false;
    }
  }

  void _showOfflineSnackbar() {
    Get.snackbar(
      'Tidak Ada Koneksi',
      'Anda sedang offline. Beberapa fitur mungkin tidak tersedia.',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: Colors.orange[100],
      colorText: Colors.orange[900],
      icon: const Icon(Icons.wifi_off, color: Colors.orange),
      duration: const Duration(seconds: 5),
      isDismissible: true,
    );
  }

  void _showOnlineSnackbar() {
    Get.snackbar(
      'Koneksi Tersambung',
      'Anda kembali online',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: Colors.green[100],
      colorText: Colors.green[900],
      icon: const Icon(Icons.wifi, color: Colors.green),
      duration: const Duration(seconds: 2),
    );
  }

  // Retry mechanism for operations
  Future<T> retryOperation<T>({
    required Future<T> Function() operation,
    int maxRetries = 3,
    Duration retryDelay = const Duration(seconds: 2),
    String? operationName,
  }) async {
    int attemptCount = 0;

    while (attemptCount < maxRetries) {
      try {
        return await operation();
      } catch (e) {
        // Jangan retry untuk error validasi/autentikasi yang pasti gagal lagi
        if (e is FirebaseAuthException &&
            const {
              'invalid-credential',
              'wrong-password',
              'user-not-found',
              'email-already-in-use',
              'weak-password',
              'invalid-email',
              'user-disabled',
            }.contains(e.code)) {
          rethrow;
        }

        attemptCount++;

        if (attemptCount >= maxRetries) {
          handleError(e, operationName: operationName);
          rethrow;
        }

        await Future.delayed(retryDelay);

        Get.snackbar(
          'Mencoba Lagi...',
          'Percobaan $attemptCount dari $maxRetries',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.blue[100],
          colorText: Colors.blue[900],
          duration: const Duration(seconds: 2),
        );
      }
    }

    throw Exception('Max retries reached');
  }

  // Handle errors with user-friendly messages
  void handleError(dynamic error, {String? operationName}) {
    String title = 'Error';
    String message = 'Terjadi kesalahan. Silakan coba lagi.';
    Color backgroundColor = Colors.red[100]!;
    Color textColor = Colors.red[900]!;

    _logError(error, operationName);

    if (error is SocketException) {
      title = 'Tidak Ada Koneksi';
      message = 'Periksa koneksi internet Anda dan coba lagi.';
      backgroundColor = Colors.orange[100]!;
      textColor = Colors.orange[900]!;
    } else if (error is TimeoutException) {
      title = 'Timeout';
      message = 'Operasi memakan waktu terlalu lama. Silakan coba lagi.';
    } else if (error is FirebaseAuthException) {
      final authError = _handleFirebaseAuthException(error);
      title = authError['title']!;
      message = authError['message']!;
    } else if (error is FirebaseException) {
      final firestoreError = _handleFirebaseException(error);
      title = firestoreError['title']!;
      message = firestoreError['message']!;
    }

    Get.snackbar(
      title,
      message,
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: backgroundColor,
      colorText: textColor,
      duration: const Duration(seconds: 5),
      icon: Icon(Icons.error_outline, color: textColor),
      mainButton: TextButton(
        onPressed: () => Get.back(),
        child: const Text('OK'),
      ),
    );
  }

  // Handle Firebase Auth exceptions
  Map<String, String> _handleFirebaseAuthException(
    FirebaseAuthException error,
  ) {
    String title = 'Error Autentikasi';
    String message = error.message ?? 'Terjadi kesalahan autentikasi';

    switch (error.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        title = 'Login Gagal';
        message = 'Email atau password salah';
        break;
      case 'email-already-in-use':
        title = 'Email Sudah Terdaftar';
        message =
            'Email ini sudah digunakan. Silakan login atau gunakan email lain';
        break;
      case 'weak-password':
        title = 'Password Terlalu Lemah';
        message = 'Password harus minimal 8 karakter dan cukup kuat';
        break;
      case 'invalid-email':
        title = 'Format Email Salah';
        message = 'Format email tidak valid';
        break;
      case 'user-disabled':
        title = 'Akun Dinonaktifkan';
        message = 'Akun ini telah dinonaktifkan';
        break;
      case 'too-many-requests':
        title = 'Terlalu Banyak Percobaan';
        message = 'Mohon tunggu beberapa saat sebelum mencoba lagi';
        break;
      case 'requires-recent-login':
        title = 'Sesi Berakhir';
        message = 'Silakan login kembali untuk melanjutkan operasi ini';
        break;
      case 'network-request-failed':
        title = 'Tidak Ada Koneksi';
        message = 'Periksa koneksi internet Anda dan coba lagi';
        break;
    }

    return {'title': title, 'message': message};
  }

  // Handle Cloud Firestore / Firebase exceptions
  Map<String, String> _handleFirebaseException(FirebaseException error) {
    String title = 'Error Database';
    String message = error.message ?? 'Terjadi kesalahan saat memproses data';

    switch (error.code) {
      case 'permission-denied':
        title = 'Akses Ditolak';
        message = 'Anda tidak memiliki izin untuk mengakses data ini';
        break;
      case 'not-found':
        title = 'Data Tidak Ditemukan';
        message = 'Data yang dicari tidak tersedia';
        break;
      case 'already-exists':
        title = 'Data Duplikat';
        message = 'Data yang Anda masukkan sudah ada';
        break;
      case 'unavailable':
        title = 'Layanan Tidak Tersedia';
        message = 'Koneksi ke server terganggu. Silakan coba lagi';
        break;
      case 'deadline-exceeded':
        title = 'Timeout';
        message = 'Permintaan terlalu lama diproses. Silakan coba lagi';
        break;
      case 'failed-precondition':
        title = 'Konfigurasi Index Diperlukan';
        message = 'Query memerlukan composite index di Firebase Console';
        break;
    }

    return {'title': title, 'message': message};
  }

  void _logError(dynamic error, String? operationName) {
    final timestamp = DateTime.now().toIso8601String();
    final operation = operationName ?? 'Unknown';

    print('========== ERROR LOG ==========');
    print('Timestamp: $timestamp');
    print('Operation: $operation');
    print('Error Type: ${error.runtimeType}');
    print('Error Message: $error');
    print('===============================');
  }

  // Show loading with timeout
  Future<T?> withLoadingTimeout<T>({
    required Future<T> Function() operation,
    Duration timeout = const Duration(seconds: 30),
    String? operationName,
  }) async {
    try {
      return await operation().timeout(
        timeout,
        onTimeout: () {
          throw TimeoutException('Operation timed out', timeout);
        },
      );
    } catch (e) {
      handleError(e, operationName: operationName);
      return null;
    }
  }
}
