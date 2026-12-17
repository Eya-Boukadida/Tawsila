import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tawsila/core/theme/app_theme.dart';
import 'package:tawsila/core/widgets/common.dart';
import 'package:tawsila/core/widgets/location_picker.dart';
import 'package:tawsila/core/widgets/state_views.dart';
import 'package:tawsila/core/widgets/status_chip.dart';
import 'package:tawsila/features/rides/domain/ride.dart';

Widget _wrap(Widget child, {required Brightness brightness, double scale = 1}) {
  return MaterialApp(
    theme: brightness == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
    home: MediaQuery(
      data: MediaQueryData(
        size: const Size(360, 800),
        textScaler: TextScaler.linear(scale),
      ),
      child: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    ),
  );
}

Widget _sample() => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    const SectionTitle('Trajets à venir'),
    const SectionCard(
      title: 'Détails',
      child: Column(
        children: [
          InfoRow(
            icon: Icons.place_rounded,
            label: 'Départ',
            value: 'Tunis, Bab Saadoun',
          ),
          InfoRow(icon: Icons.schedule_rounded, label: 'Heure', value: '07:30'),
        ],
      ),
    ),
    const SizedBox(height: 12),
    PlaceField(
      label: 'Départ',
      icon: Icons.trip_origin_rounded,
      value: const PlaceSelection(governorateId: 'tunis', city: 'Tunis'),
      onChanged: (_) {},
    ),
    const SizedBox(height: 12),
    Wrap(
      spacing: 8,
      children: [
        StatusChip.ride(RideDisplayStatus.open),
        StatusChip.ride(RideDisplayStatus.full),
        StatusChip.ride(RideDisplayStatus.cancelled),
      ],
    ),
    const SizedBox(height: 12),
    const InlineMessage(
      message: 'Vérifiez votre itinéraire avant de publier.',
      type: InlineMessageType.info,
    ),
    const SizedBox(height: 12),
    const TrustNotice(compact: true),
  ],
);

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('composants partagés stables en ${brightness.name} à 200 %', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(_sample(), brightness: brightness, scale: 2),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Trajets à venir'), findsOneWidget);
      expect(find.text('Tunis, Bab Saadoun'), findsOneWidget);
    });

    testWidgets('squelette de liste stable en ${brightness.name}', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const SizedBox(height: 600, child: RideListSkeleton()),
          brightness: brightness,
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    });
  }
}
