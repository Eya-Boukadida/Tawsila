import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/governorates.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/async_value_x.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/location_picker.dart';
import '../../../core/widgets/state_views.dart';
import '../../notifications/presentation/notifications_screen.dart';
import '../../profile/data/profile_repository.dart';
import '../data/ride_repository.dart';
import 'widgets/ride_card.dart';

enum _DateMode { any, today, tomorrow, custom }

/// Écran 5 — Accueil « Tawsila Clair » : bandeau cobalt compact, recherche
/// sans vignettes, prochains départs avant les axes populaires, puis la
/// notice de confiance.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  PlaceSelection? _from;
  PlaceSelection? _to;
  _DateMode _mode = _DateMode.any;
  DateTime? _customDate;
  String? _error;
  bool _initialisedFromProfile = false;

  static const _popular = [
    ('tunis', 'sousse'),
    ('tunis', 'sfax'),
    ('sousse', 'monastir'),
    ('tunis', 'bizerte'),
    ('sfax', 'gabes'),
    ('tunis', 'nabeul'),
    ('kairouan', 'tunis'),
    ('medenine', 'sfax'),
  ];

  DateTime? get _date {
    final now = DateTime.now();
    return switch (_mode) {
      _DateMode.any => null,
      _DateMode.today => now,
      _DateMode.tomorrow => now.add(const Duration(days: 1)),
      _DateMode.custom => _customDate,
    };
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _customDate ?? now,
      firstDate: DayMath.dateOnly(now),
      lastDate: now.add(const Duration(days: 90)),
      helpText: 'Date du voyage',
    );
    if (picked != null && mounted) {
      setState(() {
        _customDate = picked;
        _mode = _DateMode.custom;
      });
    }
  }

  void _swap() => setState(() {
    final tmp = _from;
    _from = _to;
    _to = tmp;
  });

  void _search() {
    if (_from == null || _to == null) {
      setState(() => _error = 'Choisissez un départ et une arrivée.');
      return;
    }
    if (_from!.governorateId == _to!.governorateId &&
        _from!.city != null &&
        _from!.city == _to!.city) {
      setState(() => _error = 'Le départ et l’arrivée sont identiques.');
      return;
    }
    setState(() => _error = null);
    context.push(
      Routes.searchResults(
        RideSearch(
          fromGovernorate: _from!.governorateId,
          toGovernorate: _to!.governorateId,
          fromCity: _from!.city,
          toCity: _to!.city,
          date: _date,
        ),
      ),
    );
  }

  Future<void> _pickPlace({required bool departure}) async {
    final current = departure ? _from : _to;
    final result = await showPlacePicker(
      context,
      title: departure ? 'Départ' : 'Arrivée',
      initial: current,
      allowAnyCity: true,
    );
    if (result != null && mounted) {
      setState(() {
        if (departure) {
          _from = result;
        } else {
          _to = result;
        }
        _error = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentProfileProvider).dataOrNull;
    if (!_initialisedFromProfile && profile != null) {
      _initialisedFromProfile = true;
      if (profile.governorate.isNotEmpty) {
        _from = PlaceSelection(governorateId: profile.governorate);
      }
    }
    final upcoming = ref.watch(upcomingRidesProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: _top(
              firstName: profile?.firstName,
              unreadCount: unreadCount,
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            sliver: SliverToBoxAdapter(
              child: _sectionHeader(
                title: 'Prochains départs',
                count: upcoming.dataOrNull?.length,
              ),
            ),
          ),
          ...upcoming.when<List<Widget>>(
            loading: () => [
              const SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    children: [
                      RideCardSkeleton(),
                      SizedBox(height: 10),
                      RideCardSkeleton(),
                    ],
                  ),
                ),
              ),
            ],
            error: (e, _) => [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: InlineMessage(message: AppException.from(e).message),
                ),
              ),
            ],
            data: (rides) => rides.isEmpty
                ? [
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: InlineMessage(
                          type: InlineMessageType.info,
                          message:
                              'Aucun trajet publié pour le moment. Soyez le '
                              'premier à proposer vos places libres !',
                        ),
                      ),
                    ),
                  ]
                : [
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      sliver: SliverList.separated(
                        itemCount: rides.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, i) => RideCard(
                          ride: rides[i],
                          onTap: () => context.push(Routes.ride(rides[i].id)),
                        ),
                      ),
                    ),
                  ],
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
            sliver: SliverToBoxAdapter(child: _popularRoutes()),
          ),
          const SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 14, 16, 110),
            sliver: SliverToBoxAdapter(child: TrustNotice(compact: true)),
          ),
        ],
      ),
    );
  }

  Widget _top({String? firstName, int unreadCount = 0}) {
    final top = MediaQuery.paddingOf(context).top;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: top + 120,
          child: const _HeroBackdrop(),
        ),
        Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(20, top + 6, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: _Brand(firstName: firstName)),
                      const SizedBox(width: 10),
                      _PublishPill(onTap: () => context.push(Routes.publish)),
                      const SizedBox(width: 8),
                      _HeaderActionButton(
                        icon: Icons.notifications_outlined,
                        badge: unreadCount,
                        tooltip: 'Notifications',
                        onTap: () => context.push(Routes.notifications),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Où allez-vous ?',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: Colors.white,
                      fontSize: 24,
                      letterSpacing: -0.5,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: _searchCard(context),
            ),
          ],
        ),
      ],
    );
  }

  Widget _searchCard(BuildContext context) {
    final surface = AppColors.surfaceOf(context);
    final border = AppColors.borderOf(context);
    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryDeep.withValues(alpha: 0.10),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    _PlaceRow(
                      icon: Icons.trip_origin_rounded,
                      iconColor: AppColors.primaryInkOf(context),
                      label: 'Départ',
                      value: _from?.label,
                      onTap: () => _pickPlace(departure: true),
                    ),
                    Divider(height: 1, color: border),
                    _PlaceRow(
                      icon: Icons.location_on_rounded,
                      iconColor: AppColors.accent,
                      label: 'Arrivée',
                      value: _to?.label,
                      onTap: () => _pickPlace(departure: false),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _SwapButton(onTap: _swap),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _dateChip('Toutes dates', _DateMode.any),
                      _dateChip('Aujourd’hui', _DateMode.today),
                      _dateChip('Demain', _DateMode.tomorrow),
                      _calChip(),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            InlineMessage(message: _error!),
          ],
          const SizedBox(height: 10),
          PrimaryButton(
            label: 'Rechercher un trajet',
            icon: Icons.search_rounded,
            onPressed: _search,
          ),
        ],
      ),
    );
  }

  Widget _dateChip(String label, _DateMode mode) => _Pill(
    label: label,
    selected: _mode == mode,
    onTap: () => setState(() => _mode = mode),
  );

  Widget _calChip() {
    final custom = _mode == _DateMode.custom && _customDate != null
        ? Fmt.date(_customDate!)
        : 'Choisir…';
    return _Pill(
      label: custom,
      selected: _mode == _DateMode.custom,
      icon: Icons.calendar_month_rounded,
      onTap: _pickDate,
    );
  }

  Widget _sectionHeader({required String title, int? count}) {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 10),
      child: Row(
        children: [
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          if (count != null && count > 0) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
              decoration: BoxDecoration(
                color: AppColors.primaryTintOf(context),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  color: AppColors.primaryInkOf(context),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  fontFeatures: AppTheme.tabularFigures,
                ),
              ),
            ),
          ],
          const Spacer(),
          Flexible(
            child: TextButton.icon(
              onPressed: () => context.push(Routes.searchForm),
              icon: const Icon(Icons.tune_rounded, size: 16),
              label: const Text(
                'Recherche avancée',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 48),
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _popularRoutes() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Axes populaires',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < _popular.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                _axisChip(_popular[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _axisChip((String, String) axis) {
    final (a, b) = axis;
    return _AxisChip(
      from: governorateName(a),
      to: governorateName(b),
      onTap: () {
        setState(() {
          _from = PlaceSelection(governorateId: a);
          _to = PlaceSelection(governorateId: b);
          _error = null;
        });
        _search();
      },
    );
  }
}

/// Bandeau cobalt : dégradé, motif zellige à 8 % et arche décorative.
class _HeroBackdrop extends StatelessWidget {
  const _HeroBackdrop();

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: AppColors.heroOf(context)),
        child: const Stack(
          fit: StackFit.expand,
          children: [
            ExcludeSemantics(
              child: IgnorePointer(
                child: CustomPaint(painter: _ZelligePainter()),
              ),
            ),
            ExcludeSemantics(child: IgnorePointer(child: _Arch())),
          ],
        ),
      ),
    );
  }
}

class _ZelligePainter extends CustomPainter {
  const _ZelligePainter();

  static const _star = [
    Offset(40, 4),
    Offset(46, 20),
    Offset(62, 14),
    Offset(56, 30),
    Offset(72, 36),
    Offset(56, 42),
    Offset(62, 58),
    Offset(46, 52),
    Offset(40, 68),
    Offset(34, 52),
    Offset(18, 58),
    Offset(24, 42),
    Offset(8, 36),
    Offset(24, 30),
    Offset(18, 14),
    Offset(34, 20),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.08);

    for (double y = 0; y < size.height + 80; y += 80) {
      for (double x = 0; x < size.width + 80; x += 80) {
        final path = Path();
        for (var i = 0; i < _star.length; i++) {
          final p = _star[i] + Offset(x, y);
          if (i == 0) {
            path.moveTo(p.dx, p.dy);
          } else {
            path.lineTo(p.dx, p.dy);
          }
        }
        path.close();
        canvas.drawPath(path, paint);
        canvas.drawRect(Rect.fromLTWH(x + 4, y + 4, 8, 8), paint);
        canvas.drawRect(Rect.fromLTWH(x + 68, y + 68, 8, 8), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ZelligePainter oldDelegate) => false;
}

class _Arch extends StatelessWidget {
  const _Arch();

  @override
  Widget build(BuildContext context) {
    final line = AppColors.sand.withValues(alpha: 0.20);
    return Align(
      alignment: Alignment.bottomRight,
      child: Transform.translate(
        offset: const Offset(52, 84),
        child: SizedBox(
          width: 236,
          height: 300,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: line, width: 1.5),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(130),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 0),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: AppColors.sand.withValues(alpha: 0.14),
                  ),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(110),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({this.firstName});

  final String? firstName;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Image.asset(
            'assets/images/logo.png',
            fit: BoxFit.contain,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) =>
                const Icon(Icons.directions_car_rounded, size: 18),
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Tawsila',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white,
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 14,
                  height: 16 / 14,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                ),
              ),
              Text(
                firstName == null ? 'Asslema 👋' : 'Asslema $firstName 👋',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  height: 15 / 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PublishPill extends StatelessWidget {
  const _PublishPill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.textScalerOf(context).scale(13) > 20;
    return Semantics(
      button: true,
      label: 'Publier un trajet',
      excludeSemantics: true,
      child: Material(
        color: Colors.white.withValues(alpha: 0.14),
        shape: StadiumBorder(
          side: BorderSide(color: Colors.white.withValues(alpha: 0.26)),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40, minWidth: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.add_rounded, size: 16, color: Colors.white),
                  if (!compact) ...[
                    const SizedBox(width: 6),
                    const Text(
                      'Publier',
                      maxLines: 1,
                      style: TextStyle(
                        color: Colors.white,
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ligne compacte de lieu (46 dp) ouvrant la feuille de sélection.
class _PlaceRow extends StatelessWidget {
  const _PlaceRow({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final empty = value == null;
    return Semantics(
      button: true,
      label: '$label, ${empty ? 'à choisir' : value}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 46),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Icon(icon, size: 19, color: iconColor),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 12,
                          height: 15 / 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.mutedOf(context),
                        ),
                      ),
                      Text(
                        empty ? 'Choisir une ville' : value!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          height: 20 / 15,
                          fontWeight: empty ? FontWeight.w500 : FontWeight.w600,
                          color: empty
                              ? AppColors.mutedOf(context)
                              : AppColors.textOf(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SwapButton extends StatelessWidget {
  const _SwapButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Inverser',
      child: Material(
        color: AppColors.surfaceSubtleOf(context),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(
              Icons.swap_vert_rounded,
              size: 18,
              color: AppColors.primaryInkOf(context),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pastille de date : 34 dp visuels, cible tactile 48 dp.
class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final fg = selected
        ? AppColors.primaryInkOf(context)
        : AppColors.mutedOf(context);
    return Semantics(
      button: true,
      selected: selected,
      child: Padding(
        padding: const EdgeInsets.only(right: 6),
        child: Material(
          color: selected
              ? AppColors.primaryTintOf(context)
              : AppColors.surfaceOf(context),
          shape: StadiumBorder(
            side: selected
                ? BorderSide.none
                : BorderSide(color: AppColors.borderOf(context)),
          ),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Center(
                child: Container(
                  constraints: const BoxConstraints(minHeight: 34),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  alignment: Alignment.center,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[
                        Icon(icon, size: 16, color: fg),
                        const SizedBox(width: 5),
                      ],
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: fg,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AxisChip extends StatelessWidget {
  const _AxisChip({required this.from, required this.to, required this.onTap});

  final String from;
  final String to;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Trajets de $from à $to',
      excludeSemantics: true,
      child: Material(
        color: AppColors.surfaceOf(context),
        shape: StadiumBorder(
          side: BorderSide(color: AppColors.borderOf(context)),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Center(
              child: Container(
                constraints: const BoxConstraints(minHeight: 40),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                alignment: Alignment.center,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.route_rounded,
                      size: 15,
                      color: AppColors.primaryInkOf(context),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      from,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textOf(context),
                      ),
                    ),
                    Text(
                      ' → ',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppColors.mutedOf(context),
                      ),
                    ),
                    Text(
                      to,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textOf(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderActionButton extends StatelessWidget {
  const _HeaderActionButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: Colors.white.withValues(alpha: 0.14),
          shape: CircleBorder(
            side: BorderSide(color: Colors.white.withValues(alpha: 0.26)),
          ),
          child: IconButton(
            tooltip: tooltip,
            onPressed: onTap,
            icon: Icon(icon, color: Colors.white, size: 21),
          ),
        ),
        if (badge > 0)
          Positioned(
            right: -2,
            top: -3,
            child: Container(
              constraints: const BoxConstraints(minWidth: 18),
              height: 18,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: AppColors.accentText,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AppColors.primaryDark, width: 2),
              ),
              alignment: Alignment.center,
              child: Text(
                badge > 9 ? '9+' : '$badge',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  height: 1,
                  fontWeight: FontWeight.w700,
                  fontFeatures: AppTheme.tabularFigures,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
