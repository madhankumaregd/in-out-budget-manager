import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:google_sign_in/google_sign_in.dart';
import '../firebase_options.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// True when the latest sign-up or first-time social sign-in created a new account.
  bool lastSignInCreatedNewAccount = false;

  Stream<User?> get authStateChanges => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  Future<UserCredential> signInWithEmailAndPassword(
    String email,
    String password,
  ) async {
    lastSignInCreatedNewAccount = false;
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    await credential.user?.getIdToken(true);
    return credential;
  }

  Future<T> _runWithAuthTokenRetry<T>(
    User user,
    Future<T> Function() action,
  ) async {
    await user.getIdToken(true);
    try {
      return await action();
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied' || e.code == 'unauthenticated') {
        // Wait briefly for Firestore SDK to propagate the newly refreshed ID token.
        await Future.delayed(const Duration(milliseconds: 250));
        await user.getIdToken(true);
        return await action();
      }
      rethrow;
    }
  }

  Future<bool> _isEmailOrUidAdmin(String cleanEmail, String uid) async {
    if (cleanEmail.isNotEmpty &&
        cleanEmail == 'egdmadhankumar@gmail.com') {
      return true;
    }
    final cleanUid = uid.toLowerCase().trim();
    try {
      final docRef = _firestore.collection('adminConfig').doc('settings');
      DocumentSnapshot<Map<String, dynamic>> adminSnap;
      try {
        adminSnap = await docRef.get(const GetOptions(source: Source.server));
      } on FirebaseException catch (e) {
        if (e.code == 'unavailable') {
          adminSnap = await docRef.get();
        } else {
          rethrow;
        }
      }
      if (adminSnap.exists) {
        final data = adminSnap.data();
        final emails = (data?['adminEmails'] as List?)
                ?.map((e) => e.toString().toLowerCase().trim())
                .where((e) => e.isNotEmpty)
                .toList() ??
            [];
        final primary =
            data?['primaryAdmin']?.toString().toLowerCase().trim() ?? '';
        return (cleanEmail.isNotEmpty &&
                (emails.contains(cleanEmail) || primary == cleanEmail)) ||
            (cleanUid.isNotEmpty &&
                (emails.contains(cleanUid) || primary == cleanUid));
      }
    } catch (_) {}
    return false;
  }

  Future<DocumentSnapshot<Map<String, dynamic>>> _getUserDocFresh(
    DocumentReference<Map<String, dynamic>> docRef,
  ) async {
    try {
      return await docRef.get(const GetOptions(source: Source.server));
    } on FirebaseException catch (e) {
      if (e.code == 'unavailable') {
        return await docRef.get();
      }
      rethrow;
    }
  }

  GoogleSignIn _createGoogleSignIn({bool includeServerClientId = true}) {
    final isIos = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    return GoogleSignIn(
      clientId: isIos ? DefaultFirebaseOptions.iosGoogleClientId : null,
      serverClientId:
          includeServerClientId ? DefaultFirebaseOptions.webGoogleClientId : null,
      scopes: const ['email'],
    );
  }

  Future<UserCredential?> signInWithGoogle() async {
    lastSignInCreatedNewAccount = false;
    UserCredential? userCredential;
    final isIos = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

    GoogleSignInAccount? googleUser;
    GoogleSignIn googleSignIn = _createGoogleSignIn();

    if (isIos) {
      // On iOS, let any missing GIDClientID / URL-scheme configuration error surface cleanly.
      googleUser = await googleSignIn.signIn();
    } else {
      try {
        googleUser = await googleSignIn.signIn();
      } catch (_) {
        // Fallback on Android debug builds without explicit serverClientId if needed
        googleSignIn = _createGoogleSignIn(includeServerClientId: false);
        googleUser = await googleSignIn.signIn();
      }
    }

    if (googleUser == null) return null; // User dismissed/cancelled account picker

    final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
    final OAuthCredential credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );
    userCredential = await _auth.signInWithCredential(credential);

    final user = userCredential.user;
    if (user != null) {
      try {
        await _runWithAuthTokenRetry(user, () async {
          final docRef = _firestore.collection('users').doc(user.uid);
          final docSnap = await _getUserDocFresh(docRef);

          final cleanEmail = user.email?.toLowerCase().trim() ?? '';
          final isEmailAdmin = user.emailVerified &&
              await _isEmailOrUidAdmin(cleanEmail, user.uid);

          if (!docSnap.exists) {
            await docRef.set({
              'email': user.email,
              'displayName':
                  user.displayName ?? user.email?.split('@').first ?? 'User',
              'currency': 'INR',
              'currencySymbol': '₹',
              'status': 'active',
              'disabled': false,
              'role': isEmailAdmin ? 'admin' : 'user',
              'createdAt': Timestamp.now(),
            });
            lastSignInCreatedNewAccount = true;
          } else if (isEmailAdmin && docSnap.data()?['role'] != 'admin') {
            await docRef.set({'role': 'admin'}, SetOptions(merge: true));
          } else if (!isEmailAdmin && docSnap.data()?['role'] == 'admin') {
            await docRef.set({'role': 'user'}, SetOptions(merge: true));
          }
        });
      } catch (_) {
        // Fail closed so a failed Firestore check never leaves FirebaseAuth signed in.
        await signOut();
        rethrow;
      }
    }

    return userCredential;
  }

  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
    String? displayName,
  }) async {
    lastSignInCreatedNewAccount = false;
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final user = credential.user;
    if (user != null) {
      try {
        if (displayName != null && displayName.isNotEmpty) {
          await user.updateDisplayName(displayName);
        }

        await _runWithAuthTokenRetry(user, () async {
          final cleanEmail = user.email?.toLowerCase().trim() ?? '';
          final isEmailAdmin = user.emailVerified &&
              await _isEmailOrUidAdmin(cleanEmail, user.uid);

          // Initialize user document in Firestore (Same structure as website)
          await _firestore.collection('users').doc(user.uid).set({
            'email': user.email,
            'displayName':
                displayName ?? user.email?.split('@').first ?? 'User',
            'currency': 'INR',
            'currencySymbol': '₹',
            'status': 'active',
            'disabled': false,
            'role': isEmailAdmin ? 'admin' : 'user',
            'createdAt': Timestamp.now(),
          });
        });

        lastSignInCreatedNewAccount = true;
        // Send email verification
        await user.sendEmailVerification();
      } catch (_) {
        await signOut();
        rethrow;
      }
    }

    return credential;
  }

  Future<void> sendPasswordResetEmail(String email) async {
    final cleanEmail = email.toLowerCase().trim();
    if (cleanEmail.isEmpty) throw Exception('Please enter your email address');

    // Restrict reset email if user is disabled
    try {
      final snap = await _firestore
          .collection('users')
          .where('email', isEqualTo: cleanEmail)
          .limit(1)
          .get();
      if (snap.docs.isNotEmpty) {
        final data = snap.docs.first.data();
        if (data['status'] == 'disabled' || data['disabled'] == true) {
          throw Exception('Your ID is restricted');
        }
      }
    } on Exception catch (e) {
      if (e.toString().contains('Your ID is restricted')) rethrow;
    }

    await _auth.sendPasswordResetEmail(email: cleanEmail);
  }

  Future<void> reloadUser() async {
    await _auth.currentUser?.reload();
  }

  Future<void> signOut() async {
    try {
      await _createGoogleSignIn(includeServerClientId: false).signOut();
    } catch (_) {}
    await _auth.signOut();
  }
}
