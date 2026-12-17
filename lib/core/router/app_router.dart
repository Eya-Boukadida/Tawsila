import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/data/admin_repository.dart';
import '../../features/admin/presentation/admin_audit_logs_screen.dart';
import '../../features/admin/presentation/admin_dashboard_screen.dart';
import '../../features/admin/presentation/admin_reports_screen.dart';
import '../../features/auth/data/auth_repository.dart';
import '../../features/auth/presentation/forgot_password_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/onboarding_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/auth/presentation/suspended_screen.dart';
import '../../features/bookings/presentation/booking_details_screen.dart';
import '../../features/bookings/presentation/my_bookings_screen.dart';
import '../../features/departure/presentation/confirm_departure_screen.dart';
import '../../features/departure/presentation/departure_code_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/profile/data/profile_repository.dart';
import '../../features/profile/presentation/about_screen.dart';
import '../../features/profile/presentation/driver_profile_screen.dart';
import '../../features/profile/presentation/edit_profile_screen.dart';
import '../../features/profile/presentation/edit_vehicle_screen.dart';
import '../../features/profile/presentation/help_center_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/profile/presentation/settings_screen.dart';
import '../../features/reports/domain/report.dart';
import '../../features/reports/presentation/report_screen.dart';
import '../../features/reviews/presentation/review_screen.dart';
import '../../features/rides/data/ride_repository.dart';
import '../../features/rides/presentation/home_screen.dart';
import '../../features/rides/presentation/manage_ride_screen.dart';
import '../../features/rides/presentation/my_rides_screen.dart';
import '../../features/rides/presentation/publish_ride_screen.dart';
import '../../features/rides/presentation/ride_details_screen.dart';
import '../../features/rides/presentation/search_results_screen.dart';
import '../../features/rides/presentation/search_screen.dart';
import '../../features/shell/main_shell.dart';
import 'onboarding_flag.dart';

/// Chemins de l'application (arborescence du cahier des charges, §7).
class Routes {
  Routes._();

  static const splash = '/splash';
  static const onboarding = '/onboarding';
  static const login = '/login';
  static const register = '/register';
  static const forgotPassword = '/forgot-password';
  static const completeProfile = '/complete-profile';
  static const suspended = '/suspended';

  static const home = '/home';
  static const myRides = '/my-rides';
  static const bookings = '/bookings';
  static const profile = '/profile';

  static const search = '/search';
  static const searchForm = '/search-form';
  static const publish = '/publish';
  static const notifications = '/notifications';
  static const editProfile = '/profile/edit';
  static const editVehicle = '/profile/vehicle';
  static const settings = '/settings';
  static const help = '/help';
  static const about = '/about';
  static const adminDashboard = '/admin';
  static const adminReports = '/admin/reports';
  static const adminAudit = '/admin/audit';

  static String ride(String id) => '/rides/$id';
  static String editRide(String id) => '/rides/$id/edit';
  static String manageRide(String id) => '/my-rides/$id';
  static String driverProfile(String uid) => '/drivers/$uid';
  static String booking(String id) => '/bookings/$id';
  static String departureCode(String bookingId) => '/bookings/$bookingId/code';
  static String confirmDeparture(String bookingId) => '/confirm/$bookingId';

  static String report({
    required ReportTargetType type,
    required String id,
    required String label,
  }) => Uri(
    path: '/report',
    queryParameters: {'type': type.name, 'id': id, 'label': label},
  ).toString();

  static String review({
    required String rideId,
    required String targetId,
    required String targetName,
  }) => Uri(
    path: '/review',
    queryParameters: {
      'rideId': rideId,
      'targetId': targetId,
      'name': targetName,
    },
  ).toString();

  static String searchResults(RideSearch s) =>
      Uri(path: search, queryParameters: s.toQuery()).toString();
}

const _publicRoutes = {
  Routes.onboarding,
  Routes.login,
  Routes.register,
  Routes.forgotPassword,
};

const _adminAllowedPrefixes = {
  Routes.adminDashboard,
  Routes.settings,
  Routes.help,
  Routes.about,
};

bool _isAdminAllowedPath(String loc) {
  if (_adminAllowedPrefixes.contains(loc)) return true;
  if (loc.startsWith('${Routes.adminDashboard}/')) return true;
  if (loc.startsWith('/drivers/')) return true;
  if (loc.startsWith('/rides/') && !loc.endsWith('/edit')) return true;
  return false;
}

/// Notifie go_router quand la session, le rôle admin, la suspension ou le
/// profil change.
class _RouterRefresh extends ChangeNotifier {
  _RouterRefresh(Ref ref) {
    ref.listen(authStateProvider, (_, _) => notifyListeners());
    ref.listen(isAdminProvider, (_, _) => notifyListeners());
    ref.listen(mySuspensionProvider, (_, _) => notifyListeners());
    ref.listen(currentProfileProvider, (_, _) => notifyListeners());
    ref.listen(onboardingSeenProvider, (_, _) => notifyListeners());
  }
}

final _rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh(ref);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: Routes.splash,
    refreshListenable: refresh,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      // Pages accessibles connecté ou non (conditions d'utilisation).
      if (loc == Routes.about) return null;
      final auth = ref.read(authStateProvider);

      // 1. Session en cours de vérification → écran de démarrage.
      if (auth.isLoading && !auth.hasValue) return Routes.splash;
      final user = auth.value;

      // 2. Non connecté.
      if (user == null) {
        if (_publicRoutes.contains(loc)) return null;
        final seen = ref.read(onboardingSeenProvider);
        return seen ? Routes.login : Routes.onboarding;
      }

      // 3. Vérification du rôle administrateur et de l'état de suspension.
      final adminAsync = ref.read(isAdminProvider);
      if (adminAsync.isLoading && !adminAsync.hasValue) {
        return loc == Routes.splash ? null : Routes.splash;
      }
      final isAdmin = adminAsync.value ?? false;

      if (isAdmin) {
        return _isAdminAllowedPath(loc) ? null : Routes.adminDashboard;
      }

      final suspAsync = ref.read(mySuspensionProvider);
      if (suspAsync.isLoading && !suspAsync.hasValue) {
        return loc == Routes.splash ? null : Routes.splash;
      }
      final isSuspended = suspAsync.value?.suspended ?? false;
      if (isSuspended) {
        return loc == Routes.suspended ? null : Routes.suspended;
      }

      // 4. Connecté et actif : le profil doit être complet (F-03).
      final profile = ref.read(currentProfileProvider);
      if (profile.isLoading && !profile.hasValue) {
        return loc == Routes.splash ? null : Routes.splash;
      }
      final complete = profile.value?.isComplete ?? false;
      if (!complete) {
        return loc == Routes.completeProfile ? null : Routes.completeProfile;
      }

      if (loc == Routes.splash ||
          loc == Routes.completeProfile ||
          loc == Routes.suspended ||
          loc.startsWith(Routes.adminDashboard) ||
          _publicRoutes.contains(loc)) {
        return Routes.home;
      }
      return null;
    },
    routes: [
      GoRoute(
        path: Routes.splash,
        builder: (_, _) => const SplashScreen(),
      ),
      GoRoute(
        path: Routes.onboarding,
        builder: (_, _) => const OnboardingScreen(),
      ),
      GoRoute(path: Routes.login, builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: Routes.register,
        builder: (_, _) => const RegisterScreen(),
      ),
      GoRoute(
        path: Routes.forgotPassword,
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: Routes.completeProfile,
        builder: (_, _) => const EditProfileScreen(isOnboarding: true),
      ),
      GoRoute(
        path: Routes.suspended,
        builder: (_, _) => const SuspendedScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => MainShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.home,
                builder: (_, _) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.myRides,
                builder: (_, _) => const MyRidesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.bookings,
                builder: (_, _) => const MyBookingsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.profile,
                builder: (_, _) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: Routes.search,
        builder: (_, state) {
          final search = RideSearch.fromQuery(state.uri.queryParameters);
          return SearchResultsScreen(search: search);
        },
      ),
      GoRoute(
        path: Routes.publish,
        builder: (_, _) => const PublishRideScreen(),
      ),
      GoRoute(
        path: '/rides/:id',
        builder: (_, state) =>
            RideDetailsScreen(rideId: state.pathParameters['id']!),
        routes: [
          GoRoute(
            path: 'edit',
            builder: (_, state) =>
                PublishRideScreen(editRideId: state.pathParameters['id']),
          ),
        ],
      ),
      GoRoute(
        path: '/my-rides/:id',
        builder: (_, state) =>
            ManageRideScreen(rideId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/bookings/:id',
        builder: (_, state) =>
            BookingDetailsScreen(bookingId: state.pathParameters['id']!),
        routes: [
          GoRoute(
            path: 'code',
            builder: (_, state) =>
                DepartureCodeScreen(bookingId: state.pathParameters['id']!),
          ),
        ],
      ),
      GoRoute(
        path: '/confirm/:bookingId',
        builder: (_, state) => ConfirmDepartureScreen(
          bookingId: state.pathParameters['bookingId']!,
        ),
      ),
      GoRoute(
        path: '/report',
        builder: (_, state) {
          final q = state.uri.queryParameters;
          return ReportScreen(
            targetType: q['type'] == 'ride'
                ? ReportTargetType.ride
                : ReportTargetType.user,
            targetId: q['id'] ?? '',
            targetLabel: q['label'] ?? '',
          );
        },
      ),
      GoRoute(
        path: '/review',
        builder: (_, state) {
          final q = state.uri.queryParameters;
          return ReviewScreen(
            rideId: q['rideId'] ?? '',
            targetUserId: q['targetId'] ?? '',
            targetName: q['name'] ?? '',
          );
        },
      ),
      GoRoute(
        path: Routes.searchForm,
        builder: (_, _) => const SearchScreen(),
      ),
      GoRoute(
        path: Routes.notifications,
        builder: (_, _) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/drivers/:uid',
        builder: (_, state) =>
            DriverProfileScreen(driverId: state.pathParameters['uid']!),
      ),
      GoRoute(
        path: Routes.editProfile,
        builder: (_, _) => const EditProfileScreen(),
      ),
      GoRoute(
        path: Routes.editVehicle,
        builder: (_, _) => const EditVehicleScreen(),
      ),
      GoRoute(
        path: Routes.settings,
        builder: (_, _) => const SettingsScreen(),
      ),
      GoRoute(
        path: Routes.help,
        builder: (_, _) => const HelpCenterScreen(),
      ),
      GoRoute(path: Routes.about, builder: (_, _) => const AboutScreen()),
      GoRoute(
        path: Routes.adminDashboard,
        builder: (_, _) => const AdminDashboardScreen(),
      ),
      GoRoute(
        path: Routes.adminReports,
        builder: (_, _) => const AdminReportsScreen(),
      ),
      GoRoute(
        path: Routes.adminAudit,
        builder: (_, _) => const AdminAuditLogsScreen(),
      ),
    ],
    errorBuilder: (_, state) => _NotFoundScreen(path: state.uri.toString()),
  );
});

class _NotFoundScreen extends StatelessWidget {
  const _NotFoundScreen({required this.path});

  final String path;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.explore_off_rounded, size: 56),
              const SizedBox(height: 12),
              const Text(
                'Page introuvable',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => context.go(Routes.home),
                child: const Text('Retour à l’accueil'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

