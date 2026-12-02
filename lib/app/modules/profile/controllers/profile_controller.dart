import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import '../../../config/firebase_config.dart';
import '../../../services/auth_service.dart';
import '../../../services/cloudinary_service.dart';
import '../../../services/error_handling_service.dart';
import '../../../services/image_optimization_service.dart';
import '../../../utils/validators.dart';

class ProfileController extends GetxController {
  late final AuthService _authService;
  late final ErrorHandlingService _errorService;
  final FirebaseFirestore _firestore = FirebaseConfig.firestore;
  final ImagePicker _picker = ImagePicker();

  var isLoading = true.obs;
  var isEditing = false.obs;
  var isUploadingAvatar = false.obs;

  // Text Controllers for Edit Profile
  final nikController = TextEditingController();
  final namaLengkapController = TextEditingController();
  final kontakController = TextEditingController();
  final alamatController = TextEditingController();
  final usernameController = TextEditingController();
  final emailController = TextEditingController();

  // Text Controllers for Change Password
  final currentPasswordController = TextEditingController();
  final newPasswordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  // Password visibility states for Change Password
  var isCurrentPasswordVisible = false.obs;
  var isNewPasswordVisible = false.obs;
  var isConfirmPasswordVisible = false.obs;

  // Password validation states for Change Password
  var hasMinLengthChangePassword = false.obs;
  var hasUpperCaseChangePassword = false.obs;
  var hasLowerCaseChangePassword = false.obs;
  var hasNumberChangePassword = false.obs;

  // Loading state for Change Password
  var isChangePasswordLoading = false.obs;

  // User data
  var userId = ''.obs;
  var nik = ''.obs;
  var namaLengkap = ''.obs;
  var kontak = ''.obs;
  var countryCode = '+62'.obs;
  var tanggalLahir = ''.obs;
  var jenisKelamin = 'Laki-laki'.obs;
  var alamat = ''.obs;
  var username = ''.obs;
  var email = ''.obs;
  var avatarUrl = ''.obs;

  var termsAccepted = false.obs;
  var privacyPolicyAccepted = false.obs;
  var aboutTicketViewed = false.obs;

  @override
  void onInit() {
    super.onInit();
    _authService = Get.find<AuthService>();
    _errorService = Get.find<ErrorHandlingService>();
    loadUserProfile();
  }

  @override
  void onClose() {
    nikController.dispose();
    namaLengkapController.dispose();
    kontakController.dispose();
    alamatController.dispose();
    usernameController.dispose();
    emailController.dispose();
    currentPasswordController.dispose();
    newPasswordController.dispose();
    confirmPasswordController.dispose();
    super.onClose();
  }

  // Load user profile from Firestore
  Future<void> loadUserProfile() async {
    try {
      isLoading.value = true;

      debugPrint('=== Loading User Profile ===');

      final currentUser = _authService.currentUser;
      if (currentUser == null) {
        debugPrint('No user logged in');
        return;
      }

      userId.value = currentUser.uid;
      debugPrint('User ID: ${userId.value}');

      final userProfile = await _authService.getUserProfile();
      if (userProfile != null) {
        debugPrint('User Profile: $userProfile');

        email.value = (userProfile['email'] ?? currentUser.email ?? '')
            .toString();
        namaLengkap.value = (userProfile['full_name'] ?? '').toString();
        kontak.value = (userProfile['phone_number'] ?? '').toString();
        avatarUrl.value = (userProfile['avatar_url'] ?? '').toString();
        username.value = email.value.contains('@')
            ? email.value.split('@')[0]
            : '';

        emailController.text = email.value;
        namaLengkapController.text = namaLengkap.value;
        kontakController.text = kontak.value;
        usernameController.text = username.value;
      } else {
        email.value = currentUser.email ?? '';
        emailController.text = email.value;
      }

      final pendakiProfile = await _authService.getPendakiProfile();
      if (pendakiProfile != null) {
        debugPrint('Pendaki Profile: $pendakiProfile');

        nik.value = (pendakiProfile['nik'] ?? '').toString();
        alamat.value = (pendakiProfile['full_address'] ?? '').toString();
        jenisKelamin.value = (pendakiProfile['gender'] ?? 'Laki-laki')
            .toString();

        nikController.text = nik.value;
        alamatController.text = alamat.value;

        if (pendakiProfile['birth_date'] != null) {
          tanggalLahir.value = pendakiProfile['birth_date'].toString();
        }
      }

      debugPrint('=== Profile Loaded Successfully ===');
    } catch (e) {
      debugPrint('Error loading profile: $e');
      Get.snackbar(
        'Error',
        'Gagal memuat profil. Silakan coba lagi.',
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
      );
    } finally {
      isLoading.value = false;
    }
  }

  void setGender(String gender) {
    jenisKelamin.value = gender;
  }

  void acceptTerms() {
    termsAccepted.value = true;
  }

  void viewTerms() {}

  void acceptPrivacyPolicy() {
    privacyPolicyAccepted.value = true;
  }

  void viewPrivacyPolicy() {}

  void markAboutTicketAsViewed() {
    aboutTicketViewed.value = true;
  }

  void viewAboutTicket() {}

  // Update profile in Firestore
  Future<bool> updateProfile() async {
    try {
      nik.value = nikController.text.trim();
      namaLengkap.value = namaLengkapController.text.trim();
      kontak.value = kontakController.text.trim();
      alamat.value = alamatController.text.trim();

      final nikError = Validators.validateNIK(nik.value);
      if (nikError != null) {
        Get.snackbar(
          'Validasi Gagal',
          nikError,
          backgroundColor: Colors.red[100],
          colorText: Colors.red[900],
        );
        return false;
      }

      final nameError = Validators.validateName(namaLengkap.value);
      if (nameError != null) {
        Get.snackbar(
          'Validasi Gagal',
          nameError,
          backgroundColor: Colors.red[100],
          colorText: Colors.red[900],
        );
        return false;
      }

      final phoneError = Validators.validatePhoneNumber(kontak.value);
      if (phoneError != null) {
        Get.snackbar(
          'Validasi Gagal',
          phoneError,
          backgroundColor: Colors.red[100],
          colorText: Colors.red[900],
        );
        return false;
      }

      final addressError = Validators.validateAddress(alamat.value);
      if (addressError != null) {
        Get.snackbar(
          'Validasi Gagal',
          addressError,
          backgroundColor: Colors.red[100],
          colorText: Colors.red[900],
        );
        return false;
      }

      if (jenisKelamin.value.isEmpty) {
        Get.snackbar(
          'Validasi Gagal',
          'Pilih jenis kelamin',
          backgroundColor: Colors.red[100],
          colorText: Colors.red[900],
        );
        return false;
      }

      final uid = _authService.currentUser?.uid;
      if (uid == null) {
        throw Exception('User not logged in');
      }

      final now = DateTime.now().toIso8601String();

      await _errorService.retryOperation(
        operation: () => _firestore.collection('users').doc(uid).set({
          'full_name': namaLengkap.value,
          'phone_number': kontak.value,
          'updated_at': now,
          'pendaki_profile': {
            'id': uid,
            'nik': nik.value,
            'full_name': namaLengkap.value,
            'phone_number': kontak.value,
            'gender': jenisKelamin.value,
            'full_address': alamat.value,
            'updated_at': now,
          },
        }, SetOptions(merge: true)),
        maxRetries: 3,
      );

      debugPrint('=== Profile Updated Successfully in Firestore ===');
      return true;
    } catch (e) {
      debugPrint('=== Update Profile Error ===');
      debugPrint('Error: $e');

      _errorService.handleError(e);
      Get.snackbar(
        'Error',
        'Gagal memperbarui profil. Silakan coba lagi.',
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
      );

      return false;
    }
  }

  // Pick image from gallery
  Future<void> pickImageFromGallery() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (image != null) {
        await uploadAvatar(File(image.path));
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
      Get.snackbar(
        'Error',
        'Gagal memilih gambar',
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
      );
    }
  }

  // Take photo with camera
  Future<void> takePhotoWithCamera() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (image != null) {
        await uploadAvatar(File(image.path));
      }
    } catch (e) {
      debugPrint('Error taking photo: $e');
      Get.snackbar(
        'Error',
        'Gagal mengambil foto',
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
      );
    }
  }

  // Upload avatar to Cloudinary (Free Tier) and save URL to Firestore
  Future<void> uploadAvatar(File imageFile) async {
    try {
      isUploadingAvatar.value = true;

      final uid = _authService.currentUser?.uid;
      if (uid == null) throw Exception('User not logged in');

      debugPrint('=== Uploading Avatar to Cloudinary ===');

      final fileSize = await imageFile.length();
      final validationError = Validators.validateImageFile(
        imageFile.path,
        fileSize,
      );
      if (validationError != null) {
        Get.snackbar(
          'Error',
          validationError,
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.red[100],
          colorText: Colors.red[900],
        );
        return;
      }

      debugPrint('Optimizing image...');
      final optimizedImage = await ImageOptimizationService.optimizeImage(
        imageFile: imageFile,
      );
      if (optimizedImage == null) {
        Get.snackbar(
          'Error',
          'Gagal mengoptimalkan gambar',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.red[100],
          colorText: Colors.red[900],
        );
        return;
      }

      final publicUrl = await _errorService.retryOperation(
        operation: () => CloudinaryService.uploadImage(
          optimizedImage,
          folder: 'avatars',
        ),
        maxRetries: 3,
      );

      debugPrint('Avatar URL: $publicUrl');

      await _errorService.retryOperation(
        operation: () => _firestore.collection('users').doc(uid).set({
          'avatar_url': publicUrl,
          'updated_at': DateTime.now().toIso8601String(),
        }, SetOptions(merge: true)),
        maxRetries: 3,
      );

      avatarUrl.value = publicUrl;

      debugPrint('=== Avatar Uploaded Successfully ===');

      Get.snackbar(
        'Sukses',
        'Foto profil berhasil diperbarui',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.green[100],
        colorText: Colors.green[900],
      );
    } catch (e) {
      debugPrint('=== Upload Avatar Error ===');
      debugPrint('Error: $e');

      _errorService.handleError(e);
      Get.snackbar(
        'Error',
        'Gagal mengupload foto profil. Silakan coba lagi.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
      );
    } finally {
      isUploadingAvatar.value = false;
    }
  }

  // Show image picker options
  void showImagePickerOptions() {
    debugPrint('=== Show Image Picker Options Called ===');
    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Pilih Foto Profil',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            ListTile(
              leading: const Icon(
                Icons.photo_library,
                color: Color(0xFF26A69A),
              ),
              title: const Text('Pilih dari Galeri'),
              onTap: () async {
                Get.back();
                await Future.delayed(const Duration(milliseconds: 300));
                pickImageFromGallery();
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt, color: Color(0xFF26A69A)),
              title: const Text('Ambil Foto'),
              onTap: () async {
                Get.back();
                await Future.delayed(const Duration(milliseconds: 300));
                takePhotoWithCamera();
              },
            ),
            if (avatarUrl.value.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text(
                  'Hapus Foto',
                  style: TextStyle(color: Colors.red),
                ),
                onTap: () async {
                  Get.back();
                  await Future.delayed(const Duration(milliseconds: 300));
                  removeAvatar();
                },
              ),
          ],
        ),
      ),
      isDismissible: true,
      enableDrag: true,
      isScrollControlled: false,
    );
  }

  // Remove avatar reference in Firestore
  Future<void> removeAvatar() async {
    try {
      isUploadingAvatar.value = true;

      final uid = _authService.currentUser?.uid;
      if (uid == null) throw Exception('User not logged in');

      debugPrint('=== Removing Avatar ===');

      await _firestore.collection('users').doc(uid).set({
        'avatar_url': '',
        'updated_at': DateTime.now().toIso8601String(),
      }, SetOptions(merge: true));

      avatarUrl.value = '';

      debugPrint('=== Avatar Removed Successfully ===');

      Get.snackbar(
        'Sukses',
        'Foto profil berhasil dihapus',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.green[100],
        colorText: Colors.green[900],
      );
    } catch (e) {
      debugPrint('=== Remove Avatar Error ===');
      debugPrint('Error: $e');
      Get.snackbar(
        'Error',
        'Gagal menghapus foto profil',
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
      );
    } finally {
      isUploadingAvatar.value = false;
    }
  }

  // Toggle password visibility for Change Password
  void toggleCurrentPasswordVisibility() {
    isCurrentPasswordVisible.value = !isCurrentPasswordVisible.value;
  }

  void toggleNewPasswordVisibility() {
    isNewPasswordVisible.value = !isNewPasswordVisible.value;
  }

  void toggleConfirmPasswordVisibility() {
    isConfirmPasswordVisible.value = !isConfirmPasswordVisible.value;
  }

  // Validate password requirements for Change Password
  void validateChangePassword() {
    final password = newPasswordController.text;
    hasMinLengthChangePassword.value = password.length >= 8;
    hasUpperCaseChangePassword.value = password.contains(RegExp(r'[A-Z]'));
    hasLowerCaseChangePassword.value = password.contains(RegExp(r'[a-z]'));
    hasNumberChangePassword.value = password.contains(RegExp(r'[0-9]'));
  }

  // Change password
  Future<void> changePassword() async {
    try {
      if (currentPasswordController.text.trim().isEmpty) {
        Get.snackbar(
          'Error',
          'Password lama harus diisi',
          backgroundColor: Colors.red[100],
          colorText: Colors.red[900],
          icon: Icon(Icons.error, color: Colors.red[900]),
        );
        return;
      }

      if (newPasswordController.text.trim().isEmpty) {
        Get.snackbar(
          'Error',
          'Password baru harus diisi',
          backgroundColor: Colors.red[100],
          colorText: Colors.red[900],
          icon: Icon(Icons.error, color: Colors.red[900]),
        );
        return;
      }

      if (confirmPasswordController.text.trim().isEmpty) {
        Get.snackbar(
          'Error',
          'Konfirmasi password harus diisi',
          backgroundColor: Colors.red[100],
          colorText: Colors.red[900],
          icon: Icon(Icons.error, color: Colors.red[900]),
        );
        return;
      }

      if (!hasMinLengthChangePassword.value ||
          !hasUpperCaseChangePassword.value ||
          !hasLowerCaseChangePassword.value ||
          !hasNumberChangePassword.value) {
        Get.snackbar(
          'Error',
          'Password baru harus memenuhi semua persyaratan',
          backgroundColor: Colors.red[100],
          colorText: Colors.red[900],
          icon: Icon(Icons.error, color: Colors.red[900]),
        );
        return;
      }

      if (newPasswordController.text.trim() !=
          confirmPasswordController.text.trim()) {
        Get.snackbar(
          'Error',
          'Password baru dan konfirmasi password tidak cocok',
          backgroundColor: Colors.red[100],
          colorText: Colors.red[900],
          icon: Icon(Icons.error, color: Colors.red[900]),
        );
        return;
      }

      if (currentPasswordController.text.trim() ==
          newPasswordController.text.trim()) {
        Get.snackbar(
          'Error',
          'Password baru harus berbeda dari password lama',
          backgroundColor: Colors.red[100],
          colorText: Colors.red[900],
          icon: Icon(Icons.error, color: Colors.red[900]),
        );
        return;
      }

      isChangePasswordLoading.value = true;

      try {
        await _authService.reauthenticateWithPassword(
          email: email.value,
          password: currentPasswordController.text.trim(),
        );
      } catch (e) {
        debugPrint('Reauthentication error: $e');
        Get.snackbar(
          'Error',
          'Password lama salah',
          backgroundColor: Colors.red[100],
          colorText: Colors.red[900],
          icon: Icon(Icons.error, color: Colors.red[900]),
        );
        isChangePasswordLoading.value = false;
        return;
      }

      await _authService.updatePassword(
        newPassword: newPasswordController.text.trim(),
      );

      currentPasswordController.clear();
      newPasswordController.clear();
      confirmPasswordController.clear();

      hasMinLengthChangePassword.value = false;
      hasUpperCaseChangePassword.value = false;
      hasLowerCaseChangePassword.value = false;
      hasNumberChangePassword.value = false;

      Get.back();

      Get.snackbar(
        'Berhasil',
        'Password berhasil diubah',
        backgroundColor: Colors.green[100],
        colorText: Colors.green[900],
        duration: const Duration(seconds: 3),
        icon: Icon(Icons.check_circle, color: Colors.green[900]),
      );
    } catch (e) {
      debugPrint('Change password error: $e');
      Get.snackbar(
        'Error',
        'Gagal mengubah password. Silakan coba lagi.',
        backgroundColor: Colors.red[100],
        colorText: Colors.red[900],
        icon: Icon(Icons.error, color: Colors.red[900]),
      );
    } finally {
      isChangePasswordLoading.value = false;
    }
  }

  // Logout
  void logout() {
    Get.defaultDialog(
      title: 'Konfirmasi',
      middleText: 'Apakah Anda yakin ingin keluar?',
      textConfirm: 'Ya',
      textCancel: 'Tidak',
      confirmTextColor: Colors.white,
      buttonColor: const Color(0xFF26A69A),
      onConfirm: () async {
        try {
          await _authService.signOut();
          Get.back();
          Get.offAllNamed('/landing-screen');

          Get.snackbar(
            'Berhasil',
            'Anda telah keluar dari akun',
            backgroundColor: Colors.green[100],
            colorText: Colors.green[900],
            duration: const Duration(seconds: 2),
          );
        } catch (e) {
          debugPrint('Logout error: $e');
          Get.back();
          Get.snackbar(
            'Error',
            'Gagal logout. Silakan coba lagi.',
            backgroundColor: Colors.red[100],
            colorText: Colors.red[900],
          );
        }
      },
    );
  }
}
