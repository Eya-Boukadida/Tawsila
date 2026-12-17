import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../../core/utils/async_value_x.dart';

/// Authentification e-mail / mot de passe (F-01, F-02, F-05).
class AuthRepository {
  AuthRepository(this._auth);

  final FirebaseAuth _auth;

  static const _timeout = Duration(seconds: 20);

  /// Codes indiquant que le compte en cache n'existe plus / n'est plus valide.
  static const _staleSessionCodes = {
    'user-not-found',
    'user-token-expired',
    'invalid-user-token',
    'user-disabled',
  };

  /// Flux d'état d'authentification. À la première session détectée, on
  /// vérifie auprès du serveur que le compte existe encore ; sinon on
  /// déconnecte (évite une session fantôme : PERMISSION_DENIED partout).
  Stream<User?> authStateChanges() async* {
    var checked = false;
    await for (final user in _auth.authStateChanges()) {
      if (user != null && !checked) {
        checked = true;
        try {
          await user.reload().timeout(const Duration(seconds: 8));
        } on FirebaseAuthException catch (e) {
          if (_staleSessionCodes.contains(e.code)) {
            debugPrint('AUTH: session obsolète (${e.code}) → déconnexion');
            await _auth.signOut(); // émet null à l'itération suivante
            continue;
          }
        } catch (_) {
          // Réseau indisponible : on garde la session, elle sera revérifiée
          // plus tard.
        }
      }
      yield user;
    }
  }

  User? get currentUser => _auth.currentUser;

  Future<void> signIn(String email, String password) => _guard(
    () => _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    ),
  );

  Future<void> register(String email, String password) => _guard(
    () => _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    ),
  );

  Future<void> sendPasswordReset(String email) => _guard(() async {
    await _auth.setLanguageCode('fr');
    await _auth.sendPasswordResetEmail(email: email.trim());
    return null;
  });

  Future<void> signOut() => _auth.signOut();

  /// Vrai si le compte possède la revendication `admin` (F-24).
  Future<bool> isAdmin() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    final token = await user.getIdTokenResult(true);
    return token.claims?['admin'] == true;
  }

  Future<void> _guard(Future<Object?> Function() action) async {
    try {
      await action().timeout(_timeout);
    } catch (e, st) {
      // Diagnostic : affiche le vrai code d'erreur (visible dans `flutter run`).
      debugPrint('AUTH ERROR: $e\n$st');
      throw AppException.from(e);
    }
  }
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(firebaseAuthProvider)),
);

final authStateProvider = StreamProvider<User?>(
  (ref) => ref.watch(authRepositoryProvider).authStateChanges(),
);

final currentUidProvider = Provider<String?>(
  (ref) => ref.watch(authStateProvider).dataOrNull?.uid,
);

final isAdminProvider = FutureProvider<bool>((ref) async {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return false;
  try {
    return await ref.watch(authRepositoryProvider).isAdmin();
  } catch (_) {
    return false;
  }
});