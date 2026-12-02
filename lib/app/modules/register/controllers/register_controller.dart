// lib/app/modules/register/controllers/register_controller.dart

import 'dart:async';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../config/firebase_config.dart';
import '../../../services/auth_service.dart';
import '../../../services/error_handling_service.dart';
import '../../../utils/validators.dart';

class RegisterController extends GetxController {
  late final AuthService _authService;
  late final ErrorHandlingService _errorService;

  // Text Controllers
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();
  final otpController = TextEditingController();
  final nikController = TextEditingController();
  final namaLengkapController = TextEditingController();
  final teleponController = TextEditingController();
  final tanggalLahirController = TextEditingController();
  final alamatController = TextEditingController();

  // Observable variables
  final isLoading = false.obs;
  final obscurePassword = true.obs;
  final obscureConfirmPassword = true.obs;
  final selectedGender = ''.obs;
  final userType = 'pendaki'.obs;
  final agreeToTerms = false.obs;

  // Timer (dipertahankan untuk kompatibilitas view)
  final otpCountdown = 0.obs;
  final canResendOtp = false.obs;
  Timer? _otpTimer;

  // Password validation
  final hasMinLength = false.obs;
  final hasUpperCase = false.obs;
  final hasLowerCase = false.obs;
  final hasNumber = false.obs;

  @override
  void onInit() {
    super.onInit();
    _authService = Get.find<AuthService>();
    _errorService = Get.find<ErrorHandlingService>();
    passwordController.addListener(validatePassword);
  }

  @override
  void onClose() {
    _otpTimer?.cancel();
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    otpController.dispose();
    nikController.dispose();
    namaLengkapController.dispose();
    teleponController.dispose();
    tanggalLahirController.dispose();
    alamatController.dispose();
    super.onClose();
  }

  void togglePasswordVisibility() {
    obscurePassword.value = !obscurePassword.value;
  }

  void toggleConfirmPasswordVisibility() {
    obscureConfirmPassword.value = !obscureConfirmPassword.value;
  }

  void setGender(String gender) {
    selectedGender.value = gender;
  }

  void toggleAgreeToTerms() {
    agreeToTerms.value = !agreeToTerms.value;
  }

  void setUserType(String type) {
    userType.value = type;
  }

  void startOtpTimer() {
    otpCountdown.value = 45;
    canResendOtp.value = false;
    _otpTimer?.cancel();
    _otpTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (otpCountdown.value > 0) {
        otpCountdown.value--;
      } else {
        canResendOtp.value = true;
        timer.cancel();
      }
    });
  }

  void validatePassword() {
    final password = passwordController.text;
    hasMinLength.value = password.length >= 8;
    hasUpperCase.value = password.contains(RegExp(r'[A-Z]'));
    hasLowerCase.value = password.contains(RegExp(r'[a-z]'));
    hasNumber.value = password.contains(RegExp(r'[0-9]'));
  }

  bool get isPasswordStrong {
    return hasMinLength.value &&
        hasUpperCase.value &&
        hasLowerCase.value &&
        hasNumber.value;
  }

  // Step 1: Register Email
  Future<void> registerEmail() async {
    final email = emailController.text.trim();

    if (email.isEmpty) {
      Get.snackbar(
        'Error',
        'Mohon masukkan email.',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
      );
      return;
    }

    final emailError = Validators.validateEmail(email);
    if (emailError != null) {
      Get.snackbar(
        'Validasi Gagal',
        emailError,
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
      );
      return;
    }

    try {
      isLoading.value = true;

      // Best-effort check di Firestore; Firebase Auth juga otomatis memvalidasi duplikat saat signUp
      try {
        final existing = await FirebaseConfig.firestore
            .collection('users')
            .where('email', isEqualTo: email)
            .limit(1)
            .get();

        if (existing.docs.isNotEmpty) {
          isLoading.value = false;
          Get.snackbar(
            'Error',
            'Email sudah terdaftar. Silakan gunakan email lain atau login.',
            snackPosition: SnackPosition.BOTTOM,
            backgroundColor: Colors.red[100],
            colorText: Colors.red[900],
            duration: const Duration(seconds: 3),
          );
          return;
        }
      } catch (e) {
        debugPrint('Skip pre-check email (akan dicek Firebase Auth): $e');
      }

      isLoading.value = false;
      Get.toNamed('/register-password');
    } catch (e) {
      isLoading.value = false;
      _errorService.handleError(e);
      debugPrint('Email check error: ${e.toString()}');
    }
  }

  // Step 2: Save Password and Create Account with Firebase Auth
  Future<void> savePassword() async {
    final password = passwordController.text.trim();
    final confirmPassword = confirmPasswordController.text.trim();

    if (password.isEmpty || confirmPassword.isEmpty) {
      Get.snackbar(
        'Error',
        'Password tidak boleh kosong',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
      );
      return;
    }

    final passwordError = Validators.validatePassword(password);
    if (passwordError != null) {
      Get.snackbar(
        'Validasi Gagal',
        passwordError,
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
      );
      return;
    }

    if (password != confirmPassword) {
      Get.snackbar(
        'Error',
        'Password tidak sama',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
      );
      return;
    }

    try {
      isLoading.value = true;

      final response = await _errorService.retryOperation(
        operation: () => _authService.signUpWithEmail(
          email: emailController.text.trim(),
          password: password,
          fullName: namaLengkapController.text.trim().isNotEmpty
              ? namaLengkapController.text.trim()
              : 'User',
          userType: userType.value,
          phoneNumber: teleponController.text.trim().isNotEmpty
              ? teleponController.text.trim()
              : null,
        ),
        maxRetries: 3,
      );

      if (response.user != null) {
        // Kirim link verifikasi email bawaan Firebase Auth (opsional/non-blocking)
        try {
          await _authService.sendEmailVerification();
        } catch (e) {
          debugPrint('Info: sendEmailVerification dilewati: $e');
        }

        Get.snackbar(
          'Berhasil',
          'Akun berhasil dibuat! Silakan lengkapi data diri Anda.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.green[100],
          colorText: Colors.green[900],
          duration: const Duration(seconds: 3),
        );

        if (userType.value == 'pendaki') {
          Get.toNamed('/register-fill-data');
        } else {
          Get.offAllNamed('/bottom-navigation');
        }
      }
    } on FirebaseAuthException catch (e) {
      final errorMessage = _handleAuthError(e);
      Get.snackbar(
        'Error',
        errorMessage,
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
        duration: const Duration(seconds: 4),
      );
    } on FirebaseException catch (e) {
      Get.snackbar(
        'Error',
        e.message ?? 'Terjadi kesalahan database.',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
        duration: const Duration(seconds: 4),
      );
    } on SocketException catch (_) {
      Get.snackbar(
        'Error',
        'Tidak ada koneksi internet. Periksa koneksi Anda dan coba lagi.',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
        duration: const Duration(seconds: 4),
      );
    } on TimeoutException catch (_) {
      Get.snackbar(
        'Error',
        'Koneksi timeout. Silakan coba lagi.',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
        duration: const Duration(seconds: 4),
      );
    } catch (e) {
      Get.snackbar(
        'Error',
        'Terjadi kesalahan tidak terduga. Silakan coba lagi.',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
        duration: const Duration(seconds: 4),
      );
      debugPrint('Register error: ${e.toString()}');
    } finally {
      isLoading.value = false;
    }
  }

  // Fallback untuk kompatibilitas route /register-otp jika pernah dibuka
  Future<void> verifyOTP() async {
    if (userType.value == 'pendaki') {
      Get.toNamed('/register-fill-data');
    } else {
      Get.offAllNamed('/bottom-navigation');
    }
  }

  Future<void> resendOTP() async {
    try {
      isLoading.value = true;
      await _authService.sendEmailVerification();
      Get.snackbar(
        'Berhasil',
        'Link verifikasi telah dikirim ulang ke email Anda.',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.green[100],
        colorText: Colors.green[900],
        duration: const Duration(seconds: 3),
      );
      startOtpTimer();
    } catch (e) {
      Get.snackbar(
        'Error',
        'Gagal mengirim ulang email verifikasi.',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
      );
    } finally {
      isLoading.value = false;
    }
  }

  // Step 3: Save Pendaki Personal Data to Firestore
  Future<void> savePersonalData() async {
    final nikError = Validators.validateNIK(nikController.text.trim());
    if (nikError != null) {
      Get.snackbar(
        'Validasi Gagal',
        nikError,
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
      );
      return;
    }

    final nameError = Validators.validateName(
      namaLengkapController.text.trim(),
    );
    if (nameError != null) {
      Get.snackbar(
        'Validasi Gagal',
        nameError,
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
      );
      return;
    }

    final phoneError = Validators.validatePhoneNumber(
      teleponController.text.trim(),
    );
    if (phoneError != null) {
      Get.snackbar(
        'Validasi Gagal',
        phoneError,
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
      );
      return;
    }

    if (tanggalLahirController.text.isEmpty) {
      Get.snackbar(
        'Error',
        'Tanggal lahir tidak boleh kosong',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
      );
      return;
    }

    if (selectedGender.value.isEmpty) {
      Get.snackbar(
        'Error',
        'Jenis kelamin tidak boleh kosong',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
      );
      return;
    }

    final addressError = Validators.validateAddress(
      alamatController.text.trim(),
    );
    if (addressError != null) {
      Get.snackbar(
        'Validasi Gagal',
        addressError,
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
      );
      return;
    }

    try {
      isLoading.value = true;

      final uid = _authService.currentUser?.uid;
      if (uid == null) {
        throw Exception('User not authenticated');
      }

      // Convert date format from "DD / MM / YYYY" to "YYYY-MM-DD"
      String? birthDate;
      if (tanggalLahirController.text.isNotEmpty) {
        try {
          final parts = tanggalLahirController.text.trim().split('/');
          if (parts.length == 3) {
            final day = parts[0].trim().padLeft(2, '0');
            final month = parts[1].trim().padLeft(2, '0');
            final year = parts[2].trim();
            birthDate = '$year-$month-$day';
          }
        } catch (e) {
          debugPrint('Error parsing date: $e');
        }
      }

      final now = DateTime.now().toIso8601String();
      final fullName = namaLengkapController.text.trim();
      final phone = teleponController.text.trim();

      await _errorService.retryOperation(
        operation: () => FirebaseConfig.firestore.collection('users').doc(uid).set({
          'id': uid,
          'email': _authService.currentUser?.email ?? emailController.text.trim(),
          'full_name': fullName,
          'phone_number': phone,
          'user_type': userType.value,
          'updated_at': now,
          'pendaki_profile': {
            'id': uid,
            'full_name': fullName,
            'nik': nikController.text.trim(),
            'phone_number': phone,
            'birth_date': birthDate,
            'gender': selectedGender.value,
            'full_address': alamatController.text.trim(),
            'updated_at': now,
          },
        }, SetOptions(merge: true)),
        maxRetries: 3,
      );

      emailController.clear();
      passwordController.clear();
      confirmPasswordController.clear();
      nikController.clear();
      namaLengkapController.clear();
      teleponController.clear();
      alamatController.clear();
      tanggalLahirController.clear();
      selectedGender.value = '';

      isLoading.value = false;

      Get.snackbar(
        'Registrasi Berhasil!',
        'Selamat datang di HikePass!',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.green[100],
        colorText: Colors.green[900],
        duration: const Duration(seconds: 3),
        margin: const EdgeInsets.all(16),
      );

      await Future.delayed(const Duration(milliseconds: 1000));
      Get.offAllNamed('/bottom-navigation');
    } catch (e) {
      _errorService.handleError(e);
      Get.snackbar(
        'Error',
        'Terjadi kesalahan saat menyimpan data. Silakan coba lagi.',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
        duration: const Duration(seconds: 4),
      );
      debugPrint('Save personal data error: ${e.toString()}');
      isLoading.value = false;
    }
  }

  String _handleAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'Email sudah terdaftar. Silakan gunakan email lain atau login.';
      case 'invalid-email':
        return 'Format email tidak valid.';
      case 'weak-password':
        return 'Password terlalu lemah. Gunakan kombinasi huruf besar, kecil, dan angka.';
      case 'network-request-failed':
        return 'Masalah koneksi jaringan. Periksa internet Anda.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan. Tunggu beberapa saat.';
      default:
        return e.message ?? 'Terjadi kesalahan autentikasi.';
    }
  }

  Future<void> selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(primary: Color(0xFF059669)),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      tanggalLahirController.text =
          '${picked.day.toString().padLeft(2, '0')} / ${picked.month.toString().padLeft(2, '0')} / ${picked.year}';
    }
  }
}
