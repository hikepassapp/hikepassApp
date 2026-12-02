import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../services/auth_service.dart';
import '../../../services/error_handling_service.dart';
import '../../../utils/validators.dart';

class LoginController extends GetxController {
  late final AuthService _authService;
  late final ErrorHandlingService _errorService;

  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final newPasswordController = TextEditingController();
  final confirmNewPasswordController = TextEditingController();
  final resetOtpController = TextEditingController();

  // Observable States
  final isPasswordVisible = false.obs;
  final isNewPasswordVisible = false.obs;
  final isConfirmNewPasswordVisible = false.obs;
  final rememberMe = false.obs;
  final isLoginLoading = false.obs;
  final isResetLoading = false.obs;

  // Timer (dipertahankan untuk kompatibilitas view)
  final resetOtpCountdown = 0.obs;
  final canResendResetOtp = false.obs;
  Timer? _resetOtpTimer;

  // Password validation for reset
  final hasMinLengthNewPassword = false.obs;
  final hasUpperCaseNewPassword = false.obs;
  final hasLowerCaseNewPassword = false.obs;
  final hasNumberNewPassword = false.obs;

  // User type (pendaki/pengelola)
  final userType = ''.obs;

  @override
  void onInit() {
    super.onInit();
    _authService = Get.find<AuthService>();
    _errorService = Get.find<ErrorHandlingService>();
    if (Get.arguments != null && Get.arguments['userType'] != null) {
      userType.value = Get.arguments['userType'];
    }
    newPasswordController.addListener(validateNewPassword);
  }

  void startResetOtpTimer() {
    resetOtpCountdown.value = 60;
    canResendResetOtp.value = false;
    _resetOtpTimer?.cancel();
    _resetOtpTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (resetOtpCountdown.value > 0) {
        resetOtpCountdown.value--;
      } else {
        canResendResetOtp.value = true;
        timer.cancel();
      }
    });
  }

  void toggleNewPasswordVisibility() {
    isNewPasswordVisible.value = !isNewPasswordVisible.value;
  }

  void toggleConfirmNewPasswordVisibility() {
    isConfirmNewPasswordVisible.value = !isConfirmNewPasswordVisible.value;
  }

  void validateNewPassword() {
    final password = newPasswordController.text;
    hasMinLengthNewPassword.value = password.length >= 8;
    hasUpperCaseNewPassword.value = password.contains(RegExp(r'[A-Z]'));
    hasLowerCaseNewPassword.value = password.contains(RegExp(r'[a-z]'));
    hasNumberNewPassword.value = password.contains(RegExp(r'[0-9]'));
  }

  bool get isNewPasswordStrong {
    return hasMinLengthNewPassword.value &&
        hasUpperCaseNewPassword.value &&
        hasLowerCaseNewPassword.value &&
        hasNumberNewPassword.value;
  }

  // Kirim link reset password bawaan Firebase Auth
  void navigateToResetPassword() {
    final email = emailController.text.trim();

    if (email.isEmpty || !GetUtils.isEmail(email)) {
      Get.snackbar(
        'Error',
        'Mohon masukkan email yang valid terlebih dahulu.',
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
      );
      return;
    }

    showResetPasswordDialog();
  }

  // Send Firebase Auth password reset link email
  Future<void> resetPassword() async {
    final email = emailController.text.trim();

    if (email.isEmpty) {
      Get.snackbar(
        'Error',
        'Mohon masukkan email terlebih dahulu.',
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
      );
      return;
    }

    if (!GetUtils.isEmail(email)) {
      Get.snackbar(
        'Error',
        'Format email tidak valid.',
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
      );
      return;
    }

    try {
      isResetLoading.value = true;

      await _authService.resetPassword(email: email);

      if (Get.isDialogOpen ?? false) {
        Get.back();
      }

      Get.snackbar(
        'Berhasil',
        'Link reset password telah dikirim ke $email! Silakan cek inbox atau folder spam Anda.',
        backgroundColor: Colors.green[100],
        colorText: Colors.green[900],
        duration: const Duration(seconds: 5),
      );
    } on FirebaseAuthException catch (e) {
      String errorMessage = 'Gagal mengirim email reset password.';

      if (e.code == 'user-not-found') {
        errorMessage = 'Email tidak terdaftar.';
      } else if (e.code == 'too-many-requests') {
        errorMessage = 'Terlalu banyak permintaan. Tunggu beberapa saat.';
      } else if (e.code == 'invalid-email') {
        errorMessage = 'Format email tidak valid.';
      }

      Get.snackbar(
        'Error',
        errorMessage,
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
        duration: const Duration(seconds: 4),
      );
    } catch (e) {
      Get.snackbar(
        'Error',
        'Terjadi kesalahan. Silakan coba lagi.',
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
      );
      debugPrint('Reset password error: ${e.toString()}');
    } finally {
      isResetLoading.value = false;
    }
  }

  // Dipertahankan untuk kompatibilitas view reset password; menggunakan link reset Firebase Auth
  Future<void> resetPasswordDirect() async {
    await resetPassword();
  }

  Future<void> verifyOtpAndResetPassword() async {
    await resetPassword();
  }

  void showResetPasswordDialog() {
    Get.dialog(
      AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Reset Password',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Kami akan mengirim link reset password ke email:',
              style: TextStyle(fontSize: 14, color: Colors.grey[600]),
            ),
            const SizedBox(height: 12),
            Text(
              emailController.text.trim(),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Color(0xFF26A69A),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Pastikan email Anda benar dan cek inbox atau folder spam.',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[500],
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: Text('Batal', style: TextStyle(color: Colors.grey[600])),
          ),
          Obx(
            () => ElevatedButton(
              onPressed: isResetLoading.value ? null : resetPassword,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF26A69A),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: isResetLoading.value
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : const Text(
                      'Kirim',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  void togglePasswordVisibility() {
    isPasswordVisible.value = !isPasswordVisible.value;
  }

  void toggleRememberMe() {
    rememberMe.value = !rememberMe.value;
  }

  // Step 1: Validate email and navigate to password step
  Future<void> checkEmail() async {
    final email = emailController.text.trim();
    if (email.isEmpty) {
      Get.snackbar(
        'Error',
        'Mohon masukkan email.',
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
      );
      return;
    }

    if (!GetUtils.isEmail(email)) {
      Get.snackbar(
        'Error',
        'Format email tidak valid.',
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
      );
      return;
    }

    try {
      await Future.delayed(const Duration(milliseconds: 400));
      Get.toNamed('/login-password');
    } catch (e) {
      Get.snackbar(
        'Error',
        'Terjadi kesalahan. Silakan coba lagi.',
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
      );
    }
  }

  // Step 2: Login with Firebase Auth
  Future<void> login() async {
    final email = emailController.text.trim();
    final password = passwordController.text.trim();

    final emailError = Validators.validateEmail(email);
    if (emailError != null) {
      Get.snackbar(
        'Validasi Gagal',
        emailError,
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
      );
      return;
    }

    if (password.isEmpty) {
      Get.snackbar(
        'Error',
        'Mohon masukkan password.',
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
      );
      return;
    }

    try {
      isLoginLoading.value = true;

      debugPrint('=== LOGIN ATTEMPT ===');
      debugPrint('Email: $email');

      final response = await _errorService.retryOperation(
        operation: () =>
            _authService.signInWithEmail(email: email, password: password),
        maxRetries: 3,
      );

      debugPrint('Login Response UID: ${response.user?.uid}');

      if (response.user != null) {
        Get.snackbar(
          'Berhasil',
          'Login berhasil! Selamat datang.',
          backgroundColor: Colors.green[100],
          colorText: Colors.green[900],
        );

        await Future.delayed(const Duration(milliseconds: 600));
        Get.offAllNamed('/bottom-navigation');
      }
    } catch (e) {
      debugPrint('=== LOGIN ERROR ===');
      debugPrint('Error: $e');

      _errorService.handleError(e);
    } finally {
      isLoginLoading.value = false;
    }
  }

  @override
  void onClose() {
    _resetOtpTimer?.cancel();
    emailController.dispose();
    passwordController.dispose();
    newPasswordController.dispose();
    confirmNewPasswordController.dispose();
    resetOtpController.dispose();
    super.onClose();
  }
}
