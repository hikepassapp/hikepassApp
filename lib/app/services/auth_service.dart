import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import '../config/firebase_config.dart';

class AuthService extends GetxService {
  final FirebaseAuth _auth = FirebaseConfig.auth;
  final FirebaseFirestore _firestore = FirebaseConfig.firestore;
  StreamSubscription<User?>? _authSub;

  // Check if user is logged in
  bool get isLoggedIn => _auth.currentUser != null;

  // Get current user
  User? get currentUser => _auth.currentUser;

  @override
  void onInit() {
    super.onInit();
    _authSub = _auth.authStateChanges().listen((user) {
      if (user != null) {
        print('User signed in: ${user.email}');
      } else {
        print('User signed out');
        const publicRoutes = {
          '',
          '/',
          '/landing-screen',
          '/role-selection',
          '/login',
          '/login-password',
          '/login-reset-password',
          '/register',
          '/register-password',
          '/register-otp',
        };
        if (!publicRoutes.contains(Get.currentRoute)) {
          Get.offAllNamed('/landing-screen');
        }
      }
    });
  }

  @override
  void onClose() {
    _authSub?.cancel();
    super.onClose();
  }

  // Get user profile from Firestore users/{uid}
  Future<Map<String, dynamic>?> getUserProfile() async {
    try {
      final uid = _auth.currentUser?.uid;
      if (uid == null) return null;

      final doc = await _firestore.collection('users').doc(uid).get();
      if (!doc.exists) return null;

      return {'id': doc.id, ...?doc.data()};
    } catch (e) {
      print('Error getting user profile: $e');
      return null;
    }
  }

  // Get pendaki specific profile from nested map inside users/{uid}
  Future<Map<String, dynamic>?> getPendakiProfile() async {
    try {
      final uid = _auth.currentUser?.uid;
      if (uid == null) return null;

      final doc = await _firestore.collection('users').doc(uid).get();
      if (!doc.exists) return null;

      final data = doc.data();
      if (data == null) return null;

      final nested = data['pendaki_profile'];
      if (nested is Map) {
        return {'id': uid, ...Map<String, dynamic>.from(nested)};
      }

      return {'id': uid, ...data};
    } catch (e) {
      print('Error getting pendaki profile: $e');
      return null;
    }
  }

  // Register new user with Firebase Auth + create Firestore users/{uid} document
  Future<UserCredential> signUpWithEmail({
    required String email,
    required String password,
    required String fullName,
    required String userType,
    String? phoneNumber,
  }) async {
    try {
      print('=== Starting SignUp ===');
      print('Email: $email');
      print('User Type: $userType');

      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final user = credential.user;
      if (user != null) {
        await user.updateDisplayName(fullName);
        final now = DateTime.now().toIso8601String();

        await _firestore.collection('users').doc(user.uid).set({
          'id': user.uid,
          'email': email,
          'full_name': fullName,
          'phone_number': phoneNumber ?? '',
          'user_type': userType,
          'avatar_url': '',
          'created_at': now,
          'updated_at': now,
          'pendaki_profile': {
            'id': user.uid,
            'full_name': fullName,
            'phone_number': phoneNumber ?? '',
            'nik': '',
            'birth_date': null,
            'gender': 'Laki-laki',
            'full_address': '',
            'updated_at': now,
          },
        }, SetOptions(merge: true));

        print('=== User Profile Created in Firestore Successfully ===');
      }

      return credential;
    } catch (e) {
      print('=== SignUp Error ===');
      print('Error: $e');
      rethrow;
    }
  }

  // Update pendaki profile inside users/{uid}
  Future<void> updatePendakiProfile({
    required String nik,
    required String emergencyContact,
    required String emergencyPhone,
    String? bloodType,
    String? healthConditions,
    String? hikingExperience,
  }) async {
    try {
      final uid = _auth.currentUser?.uid;
      if (uid == null) throw Exception('User not logged in');

      final now = DateTime.now().toIso8601String();
      await _firestore.collection('users').doc(uid).set({
        'updated_at': now,
        'pendaki_profile': {
          'nik': nik,
          'emergency_contact': emergencyContact,
          'emergency_phone': emergencyPhone,
          'blood_type': bloodType,
          'health_conditions': healthConditions,
          'hiking_experience': hikingExperience,
          'updated_at': now,
        },
      }, SetOptions(merge: true));
    } catch (e) {
      print('Error updating pendaki profile: $e');
      rethrow;
    }
  }

  // Login with email and password
  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    return _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  // Reauthenticate current user with password (required before password change)
  Future<void> reauthenticateWithPassword({
    required String email,
    required String password,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('User not logged in');

    final credential = EmailAuthProvider.credential(
      email: email,
      password: password,
    );
    await user.reauthenticateWithCredential(credential);
  }

  // Send email verification link (Firebase Auth native)
  Future<void> sendEmailVerification() async {
    final user = _auth.currentUser;
    if (user != null && !user.emailVerified) {
      await user.sendEmailVerification();
    }
  }

  // Reset password (send reset link email via Firebase Auth)
  Future<void> resetPassword({required String email}) async {
    await _auth.sendPasswordResetEmail(email: email);
  }

  // Update password
  Future<void> updatePassword({required String newPassword}) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('User not logged in');
    await user.updatePassword(newPassword);
  }

  // Logout
  Future<void> signOut() async {
    await _auth.signOut();
  }

  // Listen to auth state changes
  Stream<User?> get authStateChanges => _auth.authStateChanges();
}
