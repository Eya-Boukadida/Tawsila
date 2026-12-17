import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tawsila/core/theme/app_theme.dart';
import 'package:tawsila/features/auth/data/auth_repository.dart';
import 'package:tawsila/features/auth/presentation/forgot_password_screen.dart';

class _FakeAuthRepository implements AuthRepository {
  int calls = 0;
  Object? failWith;

  @override
  Future<void> sendPasswordReset(String email) async {
    calls++;
    if (failWith != null) throw failWith!;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _app(Widget child, ThemeData theme, Size size) => ProviderScope(
  child: MaterialApp(
    theme: theme,
    home: MediaQuery(
      data: MediaQueryData(size: size),
      child: child,
    ),
  ),
);

void main() {
  testWidgets('formulaire : validation, envoi et confirmation', (tester) async {
    final repo = _FakeAuthRepository();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(repo)],
        child: _app(
          const ForgotPasswordScreen(),
          AppTheme.light(),
          const Size(390, 844),
        ),
      ),
    );
    expect(find.text('Mot de passe oublié'), findsOneWidget);
    expect(find.text('Envoyer le lien de réinitialisation'), findsOneWidget);
    expect(find.text('Retour à la connexion'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'pas-un-email');
    await tester.ensureVisible(find.text('Envoyer le lien de réinitialisation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Envoyer le lien de réinitialisation'));
    await tester.pump();
    expect(find.text('Adresse e-mail invalide.'), findsOneWidget);
    expect(repo.calls, 0);

    await tester.enterText(find.byType(TextFormField), 'eya@exemple.tn');
    await tester.ensureVisible(find.text('Envoyer le lien de réinitialisation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Envoyer le lien de réinitialisation'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(repo.calls, 1);
    expect(find.text('E-mail envoyé !'), findsOneWidget);
    expect(find.textContaining('eya@exemple.tn'), findsWidgets);
    expect(find.text('Modifier l’adresse e-mail'), findsOneWidget);
    expect(find.textContaining('Renvoyer dans 0:'), findsOneWidget);

    // Retour au formulaire : l'adresse est conservée.
    await tester.ensureVisible(find.text('Modifier l’adresse e-mail'));
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    await tester.tap(find.text('Modifier l’adresse e-mail'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Envoyer le lien de réinitialisation'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('erreur compte inexistant affichée clairement', (tester) async {
    final repo = _FakeAuthRepository()
      ..failWith = FirebaseAuthException(code: 'user-not-found');
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const ForgotPasswordScreen(),
        ),
      ),
    );
    await tester.enterText(find.byType(TextFormField), 'inconnu@exemple.tn');
    await tester.tap(find.text('Envoyer le lien de réinitialisation'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Aucun compte'), findsOneWidget);
    expect(find.text('Mot de passe oublié'), findsOneWidget);
  });

  testWidgets('aucun débordement sur tablette, clair et sombre', (tester) async {
    final errors = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = previous);

    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      await tester.binding.setSurfaceSize(const Size(1024, 1366));
      await tester.pumpWidget(_app(const ForgotPasswordScreen(), theme, const Size(1024, 1366)));
      await tester.pump();
      expect(find.text('Mot de passe oublié'), findsOneWidget);
    }
    await tester.binding.setSurfaceSize(null);
    expect(errors, isEmpty);
  });
}
