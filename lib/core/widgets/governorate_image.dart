import 'package:flutter/material.dart';

import '../data/governorates.dart';
import '../theme/app_colors.dart';

/// Image d'un gouvernorat avec fondu lors du changement de sélection et
/// image de secours si le fichier est absent ou illisible.
class GovernorateImage extends StatelessWidget {
  const GovernorateImage({
    super.key,
    required this.governorateId,
    this.height,
    this.width,
    this.radius = 16,
    this.showLabel = false,
    this.label,
    this.sublabel,
  });

  final String? governorateId;
  final double? height;
  final double? width;
  final double radius;
  final bool showLabel;
  final String? label;
  final String? sublabel;

  @override
  Widget build(BuildContext context) {
    final gov = governorateById(governorateId);
    final child = gov == null
        ? const _Placeholder(key: ValueKey('empty'))
        : Image.asset(
            gov.imageAsset,
            key: ValueKey(gov.id),
            fit: BoxFit.cover,
            width: width ?? double.infinity,
            height: height,
            gaplessPlayback: true,
            cacheWidth: 900,
            semanticLabel: 'Illustration de ${gov.name}',
            errorBuilder: (_, _, _) => _Fallback(name: gov.name),
          );

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        height: height,
        width: width ?? double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              switchInCurve: Curves.easeOut,
              child: child,
            ),
            if (showLabel && gov != null) ...[
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.22),
                      Colors.black.withValues(alpha: 0.72),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 10,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label ?? gov.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        shadows: [Shadow(blurRadius: 8, color: Colors.black54)],
                      ),
                    ),
                    if ((sublabel ?? gov.tagline).isNotEmpty)
                      Text(
                        sublabel ?? gov.tagline,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          shadows: [
                            Shadow(blurRadius: 8, color: Colors.black54),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primaryTintOf(context), AppColors.sandOf(context)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Icon(
          Icons.landscape_rounded,
          size: 40,
          color: AppColors.primaryInkOf(context),
        ),
      ),
    );
  }
}

class _Fallback extends StatelessWidget {
  const _Fallback({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: AppColors.heroGradient),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.location_city_rounded, color: Colors.white70),
          const SizedBox(height: 4),
          Text(
            name,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Deux images côte à côte (départ → arrivée) avec un badge central.
class RouteImages extends StatelessWidget {
  const RouteImages({
    super.key,
    required this.fromGovernorateId,
    required this.toGovernorateId,
    this.fromCity,
    this.toCity,
    this.height = 140,
  });

  final String? fromGovernorateId;
  final String? toGovernorateId;
  final String? fromCity;
  final String? toCity;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Stack(
        children: [
          Row(
            children: [
              Expanded(
                child: GovernorateImage(
                  governorateId: fromGovernorateId,
                  height: height,
                  showLabel: true,
                  label: fromCity,
                  sublabel: fromGovernorateId == null
                      ? null
                      : governorateName(fromGovernorateId!),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: GovernorateImage(
                  governorateId: toGovernorateId,
                  height: height,
                  showLabel: true,
                  label: toCity,
                  sublabel: toGovernorateId == null
                      ? null
                      : governorateName(toGovernorateId!),
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.center,
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.surfaceOf(context),
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.borderOf(context)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.16),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: Icon(
                Icons.arrow_forward_rounded,
                color: AppColors.primaryInkOf(context),
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
