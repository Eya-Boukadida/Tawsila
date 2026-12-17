import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/data/governorates.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/async_value_x.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/governorate_image.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../profile/data/profile_repository.dart';
import '../../../profile/data/vehicle_repository.dart';
import '../../../reviews/data/review_repository.dart';
import '../../../reviews/domain/review.dart';
import '../../domain/ride.dart';

/// Carte de trajet « Tawsila Clair » : vignette 82 dp, horaire et prix en
/// chiffres tabulaires, meta compacte, pied conducteur / véhicule (F-13).
///
/// Variantes : `showStatus` affiche la pastille d'état (gestion), `footer`
/// ajoute un bloc d'actions sous la carte.
class RideCard extends ConsumerWidget {
  const RideCard({
    super.key,
    required this.ride,
    required this.onTap,
    this.showStatus = false,
    this.footer,
  });

  final Ride ride;
  final VoidCallback onTap;
  final bool showStatus;
  final Widget? footer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(publicProfileProvider(ride.driverId)).dataOrNull;
    final vehicle = ref.watch(vehicleProvider(ride.driverId)).dataOrNull;
    final reviews =
        ref.watch(userReviewsProvider(ride.driverId)).dataOrNull ??
        const <Review>[];
    final rating = RatingSummary.from(reviews);

    final driverName = profile?.displayName ?? ride.driverName;
    final driverPhoto = (profile?.photoData.isNotEmpty ?? false)
        ? profile!.photoData
        : ride.driverPhoto;
    final vehicleText = (vehicle != null && vehicle.title.isNotEmpty)
        ? vehicle.title
        : ride.vehicleLabel;
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 19;

    final price = _Price(priceTnd: ride.priceTnd);

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        if (!largeText)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _times(context)),
              const SizedBox(width: 8),
              price,
            ],
          )
        else
          _times(context),
        const SizedBox(height: 2),
        Text(
          '${_city(ride.fromCity, ride.fromGovernorate)} → '
          '${_city(ride.toCity, ride.toGovernorate)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14,
            height: 19 / 14,
            fontWeight: FontWeight.w600,
            color: AppColors.textOf(context),
          ),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 5,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              Fmt.relativeDay(ride.departureAt),
              style: TextStyle(
                fontSize: 12,
                height: 16 / 12,
                color: AppColors.mutedOf(context),
              ),
            ),
            _Dot(color: AppColors.mutedOf(context)),
            _metaStatus(context),
          ],
        ),
        if (largeText) ...[
          const SizedBox(height: 6),
          Align(alignment: Alignment.centerRight, child: price),
        ],
      ],
    );

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GovernorateImage(
                    governorateId: ride.toGovernorate,
                    width: 82,
                    height: 82,
                    radius: 12,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 82),
                      child: info,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                margin: const EdgeInsets.only(top: 0),
                padding: const EdgeInsets.only(top: 8),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: AppColors.borderOf(context)),
                  ),
                ),
                child: _Foot(
                  ride: ride,
                  driverName: driverName,
                  driverPhoto: driverPhoto,
                  vehicleText: vehicleText,
                  rating: rating,
                  largeText: largeText,
                ),
              ),
              if (footer != null) ...[const SizedBox(height: 10), footer!],
            ],
          ),
        ),
      ),
    );
  }

  Widget _times(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          Fmt.time(ride.departureAt),
          maxLines: 1,
          style: TextStyle(
            fontFamily: AppTheme.fontFamilyBody,
            fontSize: 16,
            height: 20 / 16,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
            fontFeatures: AppTheme.tabularFigures,
            color: AppColors.textOf(context),
          ),
        ),
      ],
    );
  }

  Widget _metaStatus(BuildContext context) {
    final status = ride.displayStatus();
    if (status == RideDisplayStatus.open) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.event_seat_rounded,
            size: 13,
            color: AppColors.successTextOf(context),
          ),
          const SizedBox(width: 3),
          Text(
            Fmt.seats(ride.seatsAvailable),
            style: TextStyle(
              fontSize: 12,
              height: 16 / 12,
              fontWeight: FontWeight.w600,
              fontFeatures: AppTheme.tabularFigures,
              color: AppColors.successTextOf(context),
            ),
          ),
        ],
      );
    }
    if (status == RideDisplayStatus.full && !showStatus) {
      return _NeutralChip(
        label: 'Complet',
        background: AppColors.neutralBgOf(context),
        foreground: AppColors.neutralTextOf(context),
      );
    }
    return StatusChip.ride(status);
  }

  String _city(String city, String governorate) =>
      city.isNotEmpty ? city : governorateName(governorate);
}

class _Price extends StatelessWidget {
  const _Price({required this.priceTnd});

  final double priceTnd;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          Fmt.tnd(priceTnd),
          maxLines: 1,
          style: TextStyle(
            fontFamily: AppTheme.fontFamilyBody,
            fontSize: 17,
            height: 20 / 17,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
            fontFeatures: AppTheme.tabularFigures,
            color: AppColors.textOf(context),
          ),
        ),
        Text(
          'par place',
          maxLines: 1,
          style: TextStyle(
            fontSize: 12,
            height: 16 / 12,
            color: AppColors.mutedOf(context),
          ),
        ),
      ],
    );
  }
}

class _Foot extends StatelessWidget {
  const _Foot({
    required this.ride,
    required this.driverName,
    required this.driverPhoto,
    required this.vehicleText,
    required this.rating,
    required this.largeText,
  });

  final Ride ride;
  final String driverName;
  final String driverPhoto;
  final String vehicleText;
  final RatingSummary rating;
  final bool largeText;

  @override
  Widget build(BuildContext context) {
    final driver = InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: () => context.push(Routes.driverProfile(ride.driverId)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InitialsAvatar(name: driverName, photoData: driverPhoto, size: 28),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              driverName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                height: 18 / 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textOf(context),
              ),
            ),
          ),
          const SizedBox(width: 7),
          const Icon(Icons.star_rounded, size: 13, color: AppColors.warning),
          const SizedBox(width: 3),
          Text(
            rating.count == 0
                ? 'Nouveau'
                : rating.average.toStringAsFixed(1).replaceAll('.', ','),
            maxLines: 1,
            style: TextStyle(
              fontSize: 12,
              height: 16 / 12,
              fontFeatures: AppTheme.tabularFigures,
              color: AppColors.mutedOf(context),
            ),
          ),
        ],
      ),
    );

    final vehicle = vehicleText.isEmpty
        ? null
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.directions_car_outlined,
                size: 13,
                color: AppColors.mutedOf(context),
              ),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  vehicleText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    height: 16 / 12,
                    color: AppColors.mutedOf(context),
                  ),
                ),
              ),
            ],
          );

    if (largeText) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          driver,
          if (vehicle != null) ...[const SizedBox(height: 4), vehicle],
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: driver),
        if (vehicle != null) ...[
          const SizedBox(width: 8),
          Flexible(child: vehicle),
        ],
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 3,
      height: 3,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _NeutralChip extends StatelessWidget {
  const _NeutralChip({
    required this.label,
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          height: 16 / 12,
          fontWeight: FontWeight.w600,
          color: foreground,
        ),
      ),
    );
  }
}
