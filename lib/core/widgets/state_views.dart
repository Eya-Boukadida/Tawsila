import 'package:flutter/material.dart';

import '../errors/app_exception.dart';
import '../theme/app_colors.dart';
import 'governorate_image.dart';

/// États standard d'un écran : chargement, squelette animé, vide et erreur (NFR-10).
class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.message, this.useSkeleton = false});

  final String? message;
  final bool useSkeleton;

  @override
  Widget build(BuildContext context) {
    if (useSkeleton) {
      return RideListSkeleton(message: message);
    }
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.primaryTintOf(context),
              shape: BoxShape.circle,
            ),
            padding: const EdgeInsets.all(14),
            child: const CircularProgressIndicator(strokeWidth: 3),
          ),
          if (message != null) ...[
            const SizedBox(height: 14),
            Text(message!, style: Theme.of(context).textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}

/// Squelette de chargement animé (Écran 23).
class SkeletonBox extends StatefulWidget {
  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 12,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final baseColor = isDark
        ? AppColors.darkSurfaceSubtle
        : const Color(0xFFE8EEF7);
    final highlightColor = isDark
        ? AppColors.darkBorder
        : const Color(0xFFF3F6FB);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: Color.lerp(baseColor, highlightColor, _controller.value),
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        );
      },
    );
  }
}

class RideCardSkeleton extends StatelessWidget {
  const RideCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SkeletonBox(width: 82, height: 82, radius: 12),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SkeletonBox(width: 64, height: 22, radius: 999),
                      Spacer(),
                      SkeletonBox(width: 52, height: 18, radius: 6),
                    ],
                  ),
                  SizedBox(height: 10),
                  SkeletonBox(height: 16, radius: 6),
                  SizedBox(height: 8),
                  SkeletonBox(width: 120, height: 12, radius: 6),
                  SizedBox(height: 12),
                  Row(
                    children: [
                      SkeletonBox(width: 24, height: 24, radius: 12),
                      SizedBox(width: 8),
                      Expanded(child: SkeletonBox(height: 12, radius: 6)),
                      SizedBox(width: 16),
                      SkeletonBox(width: 40, height: 16, radius: 6),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RideListSkeleton extends StatelessWidget {
  const RideListSkeleton({super.key, this.message, this.count = 3});

  final String? message;
  final int count;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
      itemCount: count + (message != null ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        if (message != null && index == 0) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 10),
                Text(message!, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          );
        }
        return const RideCardSkeleton();
      },
    );
  }
}

class EmptyView extends StatelessWidget {
  const EmptyView({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.governorateId,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? governorateId;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (governorateId != null) ...[
              Stack(
                alignment: Alignment.bottomRight,
                children: [
                  GovernorateImage(
                    governorateId: governorateId,
                    height: 150,
                    width: 240,
                    radius: 16,
                    showLabel: true,
                  ),
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.surfaceOf(context),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.14),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                      child: Icon(
                        icon,
                        size: 22,
                        color: AppColors.primaryInkOf(context),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ] else ...[
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: AppColors.primaryTintOf(context),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 42,
                  color: AppColors.primaryInkOf(context),
                ),
              ),
              const SizedBox(height: 20),
            ],
            Text(title, textAlign: TextAlign.center, style: t.titleLarge),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: t.bodyMedium?.copyWith(color: AppColors.mutedOf(context)),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: onAction,
                icon: const Icon(Icons.arrow_forward_rounded),
                label: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, this.onRetry});

  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final e = AppException.from(error);
    return EmptyView(
      icon: e.isNetwork ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
      title: e.isNetwork ? 'Connexion perdue' : 'Oups…',
      message: e.message,
      actionLabel: onRetry == null ? null : 'Réessayer',
      onAction: onRetry,
    );
  }
}

/// Petit bloc d'erreur à insérer dans une liste ou un formulaire.
class InlineMessage extends StatelessWidget {
  const InlineMessage({
    super.key,
    required this.message,
    this.type = InlineMessageType.error,
    this.icon,
  });

  final String message;
  final InlineMessageType type;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, defaultIcon) = switch (type) {
      InlineMessageType.error => (
        AppColors.dangerBgOf(context),
        AppColors.dangerTextOf(context),
        Icons.error_outline_rounded,
      ),
      InlineMessageType.info => (
        AppColors.primaryTintOf(context),
        AppColors.primaryInkOf(context),
        Icons.info_outline_rounded,
      ),
      InlineMessageType.success => (
        AppColors.successBgOf(context),
        AppColors.successTextOf(context),
        Icons.check_circle_outline_rounded,
      ),
      InlineMessageType.warning => (
        AppColors.warningBgOf(context),
        AppColors.warningTextOf(context),
        Icons.warning_amber_rounded,
      ),
    };
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon ?? defaultIcon, color: fg, size: 18),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: fg,
                fontSize: 13,
                height: 1.4,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum InlineMessageType { error, info, success, warning }
