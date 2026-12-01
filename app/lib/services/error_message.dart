import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../core/domain_exception.dart';

String describeError(Object error) {
  if (error is DomainException) return error.message;
  if (error is GoogleSignInException) {
    switch (error.code) {
      case GoogleSignInExceptionCode.canceled:
        return 'Cancelaste el ingreso con Google.';
      case GoogleSignInExceptionCode.clientConfigurationError:
      case GoogleSignInExceptionCode.providerConfigurationError:
        final detail = error.description?.trim();
        final suffix = (detail == null || detail.isEmpty) ? '' : ' $detail';
        return 'Google Sign-In no está bien configurado. Revisá el SHA-1 de la app y el cliente OAuth web.$suffix';
      case GoogleSignInExceptionCode.interrupted:
      case GoogleSignInExceptionCode.uiUnavailable:
        return 'No se pudo abrir el selector de Google. Intentá de nuevo.';
      case GoogleSignInExceptionCode.userMismatch:
        return 'La cuenta de Google no coincide con la sesión actual.';
      case GoogleSignInExceptionCode.unknownError:
        return error.description ?? 'No se pudo iniciar sesión con Google.';
    }
  }
  if (error is FirebaseAuthException) {
    return switch (error.code) {
      'network-request-failed' => 'Sin conexión. Revisá la red e intentá de nuevo.',
      'user-disabled' => 'Esta cuenta está deshabilitada.',
      'account-exists-with-different-credential' =>
        'Ese correo ya está registrado con otro método.',
      'invalid-credential' =>
        'Google no pudo validar la sesión. Revisá el SHA-1 y el cliente OAuth.',
      'popup-blocked' => 'El navegador bloqueó la ventana de Google.',
      _ => error.message ?? 'No se pudo iniciar sesión (${error.code}).',
    };
  }
  if (error is FirebaseException) {
    return switch (error.code) {
      'permission-denied' => 'No tenés permiso para hacer eso.',
      'unavailable' => 'Firestore no está disponible. Intentá de nuevo.',
      'unauthenticated' => 'La sesión expiró. Volvé a entrar.',
      'failed-precondition' =>
        error.message ?? 'Falta un índice de Firestore para esta consulta.',
      _ => error.message ?? 'Error de Firebase (${error.code}).',
    };
  }
  return 'Ocurrió un error inesperado.';
}
