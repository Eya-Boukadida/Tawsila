import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/state_views.dart';
import '../data/auth_repository.dart';
import 'widgets/auth_scaffold.dart';

/// Réinitialisation du mot de passe par e-mail (F-05).
///
/// Deux étapes dans un même écran : saisie de l'adresse, puis confirmation
/// rassurante avec renvoi différé. La logique Firebase reste inchangée
/// (`AuthRepository.sendPasswordReset`).
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  /// Délai anti-spam avant de pouvoir renvoyer un e-mail.
  static const _resendDelay = 30;

  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();

  bool _loading = false;
  bool _sent = false;
  AppException? _error;
  Timer? _cooldown;
  int _secondsLeft = 0;

  @override
  void dispose() {
    _cooldown?.cancel();
    _email.dispose();
    super.dispose();
  }

  bool get _canResend => !_loading && _secondsLeft == 0;

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    await _send();
  }

  Future<void> _send() async {
    if (_loading || (_sent && _secondsLeft > 0)) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).sendPasswordReset(_email.text);
      if (!mounted) return;
      HapticFeedback.lightImpact();
      setState(() => _sent = true);
      _startCooldown();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _startCooldown() {
    _cooldown?.cancel();
    setState(() => _secondsLeft = _resendDelay);
    _cooldown = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _secondsLeft--;
        if (_secondsLeft <= 0) timer.cancel();
      });
    });
  }

  /// Messages dédiés sans modifier la logique d'authentification.
  AppException _friendlyError(Object error) {
    final ex = AppException.from(error);
    switch (ex.code) {
      case 'user-not-found':
        return const AppException(
          'Aucun compte n’est associé à cette adresse e-mail. Vérifiez-la ou '
          'créez un compte.',
          code: 'user-not-found',
        );
      case 'invalid-email':
        return const AppException(
          'Cette adresse e-mail n’est pas valide. Vérifiez-la puis réessayez.',
          code: 'invalid-email',
        );
      case 'too-many-requests':
        return const AppException(
          'Trop de demandes en peu de temps. Patientez quelques minutes avant '
          'de réessayer.',
          code: 'too-many-requests',
        );
      case 'network-request-failed':
      case 'unavailable':
      case 'deadline-exceeded':
        return const AppException(
          'Connexion impossible. Vérifiez votre réseau, puis réessayez.',
          isNetwork: true,
          code: 'network-request-failed',
        );
    }
    if (ex.isNetwork) {
      return const AppException(
        'Connexion impossible. Vérifiez votre réseau, puis réessayez.',
        isNetwork: true,
        code: 'network-request-failed',
      );
    }
    return ex;
  }

  void _backToLogin() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(Routes.login);
    }
  }

  void _editEmail() {
    setState(() {
      _sent = false;
      _error = null;
    });
    _cooldown?.cancel();
    _secondsLeft = 0;
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      showBack: true,
      title: _sent ? 'Vérifiez vos e-mails' : 'Mot de passe oublié',
      subtitle: _sent
          ? 'Votre lien de réinitialisation est en route.'
          : 'Recevez un lien sécurisé pour choisir un nouveau mot de passe.',
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.035),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        ),
        child: _sent ? _buildSuccess(context) : _buildForm(context),
      ),
    );
  }

  // ---------------------------------------------------------------- Formulaire

  Widget _buildForm(BuildContext context) {
    final theme = Theme.of(context);
    final muted = AppColors.mutedOf(context);

    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _GradientBadge(
                icon: Icons.lock_reset_rounded,
                colors: [AppColors.primary, AppColors.primaryDark],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Un lien sécurisé, en un instant',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Saisissez l’adresse e-mail associée à votre compte '
                      'Tawsila.',
                      style: TextStyle(fontSize: 13, height: 1.4, color: muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          if (_error != null) ...[
            InlineMessage(
              message: _error!.message,
              icon: _error!.isNetwork ? Icons.wifi_off_rounded : null,
            ),
            const SizedBox(height: 16),
          ],
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.email],
            autocorrect: false,
            validator: Validators.email,
            onFieldSubmitted: (_) => _submit(),
            decoration: const InputDecoration(
              labelText: 'Adresse e-mail',
              hintText: 'vous@exemple.tn',
              prefixIcon: Icon(Icons.alternate_email_rounded),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(Icons.shield_outlined, size: 15, color: muted),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'Lien à usage unique et à durée limitée, pour votre '
                  'sécurité.',
                  style: TextStyle(fontSize: 12, height: 1.35, color: muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          PrimaryButton(
            label: 'Envoyer le lien de réinitialisation',
            icon: Icons.send_rounded,
            loading: _loading,
            onPressed: _submit,
          ),
          const SizedBox(height: 18),
          Divider(height: 1, color: AppColors.borderOf(context)),
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: _loading ? null : _backToLogin,
            icon: const Icon(Icons.arrow_back_rounded, size: 17),
            label: const Text('Retour à la connexion'),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------------------- Confirmation

  Widget _buildSuccess(BuildContext context) {
    final theme = Theme.of(context);
    final muted = AppColors.mutedOf(context);
    final email = _email.text.trim();

    return Column(
      key: const ValueKey('success'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.82, end: 1),
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutBack,
            builder: (_, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: const _SuccessBadge(),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'E-mail envoyé !',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 8),
        Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: 'Si un compte est associé à '),
              TextSpan(
                text: email,
                style: TextStyle(
                  color: AppColors.textOf(context),
                  fontWeight: FontWeight.w700,
                ),
              ),
              const TextSpan(
                text:
                    ', vous recevrez un lien pour réinitialiser votre mot de '
                    'passe.',
              ),
            ],
          ),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13.5, height: 1.5, color: muted),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.surfaceSubtleOf(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borderOf(context)),
          ),
          child: const Column(
            children: [
              _StepRow(
                number: '1',
                text: 'Ouvrez l’e-mail envoyé par Tawsila.',
              ),
              SizedBox(height: 12),
              _StepRow(
                number: '2',
                text: 'Cliquez sur le lien de réinitialisation.',
              ),
              SizedBox(height: 12),
              _StepRow(
                number: '3',
                text: 'Choisissez votre nouveau mot de passe.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const InlineMessage(
          type: InlineMessageType.info,
          icon: Icons.inbox_outlined,
          message:
              'Rien reçu ? Vérifiez vos courriers indésirables ou le dossier '
              '« Spam » : l’e-mail peut prendre une minute.',
        ),
        if (_error != null) ...[
          const SizedBox(height: 14),
          InlineMessage(
            message: _error!.message,
            icon: _error!.isNetwork ? Icons.wifi_off_rounded : null,
          ),
        ],
        const SizedBox(height: 20),
        PrimaryButton(
          label: 'Retour à la connexion',
          icon: Icons.login_rounded,
          onPressed: _loading ? null : _backToLogin,
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _canResend ? _send : null,
          icon: _loading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.refresh_rounded, size: 19),
          label: Text(
            _secondsLeft > 0
                ? 'Renvoyer dans 0:${_secondsLeft.toString().padLeft(2, '0')}'
                : 'Renvoyer le lien',
          ),
        ),
        const SizedBox(height: 4),
        TextButton.icon(
          onPressed: _loading ? null : _editEmail,
          icon: const Icon(Icons.edit_outlined, size: 16),
          label: const Text('Modifier l’adresse e-mail'),
        ),
      ],
    );
  }
}

/// Pastille illustrée en dégradé pour l'introduction du formulaire.
class _GradientBadge extends StatelessWidget {
  const _GradientBadge({required this.icon, required this.colors});

  final IconData icon;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 54,
      height: 54,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        borderRadius: BorderRadius.circular(17),
        boxShadow: [
          BoxShadow(
            color: colors.first.withValues(alpha: 0.28),
            blurRadius: 16,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: 26),
    );
  }
}

/// Grand sceau de réussite, avec halo doux et coche.
class _SuccessBadge extends StatelessWidget {
  const _SuccessBadge();

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    return Container(
      width: 92,
      height: 92,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isDark
            ? AppColors.successDarkBg
            : AppColors.successLight.withValues(alpha: 0.7),
      ),
      child: Container(
        width: 68,
        height: 68,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF34D399), AppColors.success],
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.success.withValues(alpha: 0.35),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: const Icon(
          Icons.mark_email_read_rounded,
          color: Colors.white,
          size: 32,
        ),
      ),
    );
  }
}

/// Ligne numérotée de la liste « prochaines étapes ».
class _StepRow extends StatelessWidget {
  const _StepRow({required this.number, required this.text});

  final String number;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.primaryTintOf(context),
            shape: BoxShape.circle,
          ),
          child: Text(
            number,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                height: 1.35,
                color: AppColors.textOf(context),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
