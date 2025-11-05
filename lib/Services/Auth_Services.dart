import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class Auth_Service extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  User? get currentUser => _auth.currentUser;
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  Future<String?> signUp({
    required String email,
    required String password,
    required String name,
    required String mobileNumber,
  }) async {
    try {
      debugPrint('Creating Firebase user...');
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final user = userCredential.user!;
      final uid = user.uid;
      debugPrint('User created: $uid');
      final userDoc = _firestore.collection('users').doc(uid);
      await userDoc.set({
        'uid': uid,
        'name': name.isNotEmpty ? name : email.split('@')[0], // fallback
        'email': email,
        'mobileNumber': mobileNumber,
        'profileImage': '',
        'isOnline': true,
        'lastSeen': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      debugPrint('Firestore user data added successfully');
      notifyListeners();
      return null;
    } on FirebaseAuthException catch (e) {
      debugPrint('FirebaseAuth error: ${e.code} - ${e.message}');
      if (e.code == 'email-already-in-use') {
        return 'This email is already registered.';
      }
      return e.message ?? 'Sign up failed';
    } catch (e, st) {
      debugPrint('Unexpected error in signUp: $e\n$st');
      return 'Unexpected error during sign up';
    }
  }

  Future<String?> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final userCred = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      final uid = userCred.user!.uid;
      final userDoc = _firestore.collection('users').doc(uid);
      final snapshot = await userDoc.get();
      if (!snapshot.exists) {
        debugPrint('No Firestore entry found for $uid — creating one.');
        await userDoc.set({
          'uid': uid,
          'email': email,
          'name': email.split('@')[0],
          'isOnline': true,
          'lastSeen': FieldValue.serverTimestamp(),
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else {
        await userDoc.update({
          'isOnline': true,
          'lastSeen': FieldValue.serverTimestamp(),
        });
      }

      debugPrint('ser logged in successfully.');
      notifyListeners();
      return null;
    } on FirebaseAuthException catch (e) {
      debugPrint('FirebaseAuth error: ${e.code} - ${e.message}');
      return e.message ?? 'Sign in failed';
    } catch (e, st) {
      debugPrint('Error in signIn: $e\n$st');
      return 'Unexpected sign-in error';
    }
  }

  Future<void> signOut() async {
    try {
      final user = _auth.currentUser;
      if (user != null) {
        await _firestore.collection('users').doc(user.uid).update({
          'isOnline': false,
          'lastSeen': FieldValue.serverTimestamp(),
        });
      }
      await _auth.signOut();
      debugPrint('User signed out.');
      notifyListeners();
    } catch (e) {
      debugPrint('Sign out error: $e');
    }
  }
}
