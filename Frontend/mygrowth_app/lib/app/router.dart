import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/auth/auth_controller.dart';
import '../core/models/daily_diet_models.dart';
import '../core/utils/app_date.dart';
import '../core/widgets/app_back_button.dart';
import '../features/activities/fasting_screen.dart';
import '../features/bible/bible_reader_screen.dart';
import '../features/admin/admin_access_screen.dart';
import '../features/admin/admin_activities_screen.dart';
import '../features/admin/admin_announcements_screen.dart';
import '../features/admin/admin_connect_links_screen.dart';
import '../features/connect/connect_screen.dart';
import '../features/admin/admin_analytics_screen.dart';
import '../features/admin/admin_audit_logs_screen.dart';
import '../features/admin/admin_dashboard_screen.dart';
import '../features/admin/admin_daily_diet_screen.dart';
import '../features/admin/admin_materials_screen.dart';
import '../features/admin/admin_members_screen.dart';
import '../features/admin/admin_member_detail_screen.dart';
import '../features/admin/admin_more_screen.dart';
import '../features/admin/admin_monthly_plans_screen.dart';
import '../features/admin/admin_prayer_partners_screen.dart';
import '../features/admin/admin_programmes_screen.dart';
import '../features/admin/admin_reports_screen.dart';
import '../features/admin/admin_report_detail_screen.dart';
import '../features/admin/admin_settings_screen.dart';
import '../features/admin/admin_weekly_plans_screen.dart';
import '../features/admin/admin_shape_space_screen.dart';
import '../features/admin/programme_edit_screen.dart';
import '../features/announcements/announcements_screen.dart';
import '../features/auth/email_verification_screen.dart';
import '../features/auth/forgot_password_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/profile_completion_screen.dart';
import '../features/auth/register_screen.dart';
import '../features/auth/reset_password_screen.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/goals/goals_screen.dart';
import '../features/daily_diet/daily_diet_screen.dart';
import '../features/daily_diet/daily_devotion_screen.dart';
import '../features/daily_diet/daily_diet_section_screen.dart';
import '../features/daily_diet/reading_book_screen.dart';
import '../features/daily_diet/reading_audio_screen.dart';
import '../features/daily_diet/book_reader_screen.dart';
import '../features/materials/material_detail_screen.dart';
import '../features/materials/materials_screen.dart';
import '../features/more/member_home_screen.dart';
import '../features/music/music_library_screen.dart';
import '../features/more/ministry_programmes_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/notifications/reminders_screen.dart';
import '../features/shape_space/shape_space_screen.dart';
import '../features/assistant/ai_assistant_screen.dart';
import '../features/prayer_partners/prayer_partners_screen.dart';
import '../features/prayer_partners/prayer_room_screen.dart';
import '../features/partnerships/ministry_partnership_screen.dart';
import '../features/partnerships/giving_screen.dart';
import '../features/admin/admin_ministry_partnerships_screen.dart';
import '../features/admin/admin_ministry_platform_screen.dart';
import '../features/admin/admin_giving_reports_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/subscription/subscription_screen.dart';
import '../features/programme/bible_reading_screen.dart';
import '../features/programme/growth_plan_screen.dart';
import '../features/progress/progress_screen.dart';
import '../features/reflections/reflections_screen.dart';
import '../features/reports/report_detail_screen.dart';
import '../features/reports/report_form_screen.dart';
import '../features/reports/reports_screen.dart';
import '../app/area_shell.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

/// Listens to auth state changes so GoRouter can re-evaluate redirects.
class _AuthStateNotifier extends ChangeNotifier {
  _AuthStateNotifier(this._ref) {
    _sub = _ref.listen<AuthState>(authControllerProvider, (_, _) {
      notifyListeners();
    });
  }

  final Ref _ref;
  late final ProviderSubscription _sub;

  @override
  void dispose() {
    _sub.close();
    super.dispose();
  }
}

final goRouterProvider = Provider<GoRouter>((ref) {
  final authNotifier = _AuthStateNotifier(ref);
  ref.onDispose(authNotifier.dispose);

  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/',
    debugLogDiagnostics: kDebugMode,
    refreshListenable: authNotifier,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final path = state.uri.path;
      final isGuestRoute =
          path == '/giving' || path == '/upcoming' || path == '/live';
      final onAuthPage =
          path == '/login' ||
          path == '/register' ||
          path == '/forgot-password' ||
          path == '/verify-email' ||
          path.startsWith('/reset-password');

      // A cached user is already signed in while the network revalidates the
      // session. Only a cold start with no cached identity waits on `/`.
      if (auth.status == AuthStatus.initial ||
          (auth.status == AuthStatus.loading && auth.user == null)) {
        if (onAuthPage || isGuestRoute) return null;
        return path == '/' ? null : '/';
      }

      final user = auth.user;
      if (!auth.isAuthenticated && user == null) {
        return (onAuthPage || isGuestRoute) ? null : '/login';
      }
      if (user == null) return null;

      if (onAuthPage || path == '/') {
        return user.canUseAdminArea ? '/admin' : '/home';
      }
      if (path == '/login' || path == '/register') {
        return user.canUseAdminArea ? '/admin' : '/home';
      }

      // Guard the admin area: backend enforces this too; this is UX only.
      if (path.startsWith('/admin')) {
        if (!user.isAdmin) return '/home';
        if (path.startsWith('/admin/access') && !user.isMainAdmin) {
          return '/admin';
        }
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/',
        pageBuilder: (_, _) => _fade(
          const MaterialPage(
            child: Scaffold(body: Center(child: CircularProgressIndicator())),
          ),
        ),
      ),
      GoRoute(
        path: '/login',
        pageBuilder: (_, _) => _fade(const MaterialPage(child: LoginScreen())),
      ),
      GoRoute(
        path: '/register',
        pageBuilder: (_, _) =>
            _fade(const MaterialPage(child: RegisterScreen())),
      ),
      GoRoute(
        path: '/verify-email',
        pageBuilder: (_, state) => _fade(
          MaterialPage(
            child: EmailVerificationScreen(
              email: state.uri.queryParameters['email'] ?? '',
              token: state.uri.queryParameters['token'],
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/forgot-password',
        pageBuilder: (_, _) =>
            _fade(const MaterialPage(child: ForgotPasswordScreen())),
      ),
      GoRoute(
        path: '/reset-password',
        pageBuilder: (_, state) => _fade(
          MaterialPage(
            child: ResetPasswordScreen(
              token: state.uri.queryParameters['token'] ?? '',
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/setup-profile',
        pageBuilder: (_, _) =>
            _fade(const MaterialPage(child: ProfileCompletionScreen())),
      ),

      // -------------------------------------------------- member shell
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AreaShell(
          title: _memberShellTitle(shell.currentIndex, state.uri.path),
          destinations: memberBottomDestinations,
          area: AppArea.member,
          child: shell,
        ),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                pageBuilder: (_, _) =>
                    const NoTransitionPage(child: MemberHomeScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/diet',
                pageBuilder: (_, state) => NoTransitionPage(
                  child: DailyDietScreen(
                    initialSectionKey: state.uri.queryParameters['section'],
                  ),
                ),
              ),
              GoRoute(
                path: '/plan',
                pageBuilder: (_, _) => const NoTransitionPage(
                  child: GrowthPlanScreen(showAppBar: false),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            initialLocation: '/bible',
            routes: [
              GoRoute(
                path: '/bible',
                pageBuilder: (_, state) => NoTransitionPage(
                  child: BibleReaderScreen(
                    initialBook: state.uri.queryParameters['book'],
                    initialChapter: int.tryParse(
                      state.uri.queryParameters['chapter'] ?? '',
                    ),
                    showAppBar: false,
                  ),
                ),
              ),
              GoRoute(
                path: '/bible-reading',
                pageBuilder: (_, _) =>
                    const NoTransitionPage(child: BibleReadingScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/assistant',
                pageBuilder: (_, _) => const NoTransitionPage(
                  child: AiAssistantScreen(showAppBar: false),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                pageBuilder: (_, _) =>
                    const NoTransitionPage(child: ProfileScreen()),
              ),
            ],
          ),
        ],
      ),

      // ------------------------------------------ member full-screen routes
      GoRoute(
        path: '/dashboard',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) => _fade(
          MaterialPage(
            child: _MemberPage(title: 'Dashboard', child: DashboardScreen()),
          ),
        ),
      ),
      GoRoute(
        path: '/music',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) =>
            _fade(const MaterialPage(child: MusicLibraryScreen())),
      ),
      GoRoute(
        path: '/reading/book',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, state) => _fade(
          MaterialPage(
            child: ReadingBookScreen(
              title: state.uri.queryParameters['title'] ?? 'Book',
              author: state.uri.queryParameters['author'] ?? '',
              coverAsset: state.uri.queryParameters['cover'],
              backCoverAsset: state.uri.queryParameters['backCover'],
              fileUrl: state.uri.queryParameters['url'] ?? '',
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/reading/audio',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, state) => _fade(
          MaterialPage(
            child: ReadingAudioScreen(
              title: state.uri.queryParameters['title'] ?? 'Audio message',
              url: state.uri.queryParameters['url'] ?? '',
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/reading/document',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, state) => _fade(
          MaterialPage(
            child: BookReaderScreen(
              title: state.uri.queryParameters['title'] ?? 'Book',
              url: state.uri.queryParameters['url'] ?? '',
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/progress',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) => _fade(
          const MaterialPage(
            child: _MemberPage(title: 'My Progress', child: ProgressScreen()),
          ),
        ),
      ),
      GoRoute(
        path: '/devotion',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) =>
            _fade(const MaterialPage(child: DailyDevotionScreen())),
      ),
      GoRoute(
        path: '/subscription',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, state) => _fade(
          MaterialPage(
            child: _MemberPage(
              title: 'Monthly access',
              child: SubscriptionScreen(
                paymentReference: state.uri.queryParameters['paymentReference'],
              ),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/giving',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) => _fade(const MaterialPage(child: GivingScreen())),
      ),
      GoRoute(
        path: '/partnership',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) =>
            _fade(const MaterialPage(child: MinistryPartnershipScreen())),
      ),
      GoRoute(
        path: '/upcoming',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) =>
            _fade(const MaterialPage(child: MinistryProgrammesScreen())),
      ),
      GoRoute(
        path: '/live',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) =>
            _fade(const MaterialPage(child: LiveServiceScreen())),
      ),
      GoRoute(
        path: '/admin/ministry-partnerships',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) =>
            _fade(const MaterialPage(child: AdminMinistryPartnershipsScreen())),
      ),
      GoRoute(
        path: '/admin/ministry-platform',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) =>
            _fade(const MaterialPage(child: AdminMinistryPlatformScreen())),
      ),
      GoRoute(
        path: '/admin/giving-reports',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) =>
            _fade(const MaterialPage(child: AdminGivingReportsScreen())),
      ),
      GoRoute(
        path: '/prayer',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) =>
            _fade(const MaterialPage(child: PrayerRoomScreen())),
      ),
      GoRoute(
        path: '/shape-space',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) =>
            _fade(const MaterialPage(child: ShapeSpaceScreen())),
      ),
      GoRoute(
        path: '/reminders',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) =>
            _fade(const MaterialPage(child: RemindersScreen())),
      ),
      GoRoute(
        path: '/materials',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) =>
            _fade(const MaterialPage(child: MaterialsScreen())),
        routes: [
          GoRoute(
            path: ':id',
            pageBuilder: (_, state) => _fade(
              MaterialPage(
                child: MaterialDetailScreen(
                  materialId: state.pathParameters['id']!,
                ),
              ),
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/goals',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) => _fade(const MaterialPage(child: GoalsScreen())),
      ),
      GoRoute(
        path: '/fasting',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) =>
            _fade(const MaterialPage(child: FastingScreen())),
      ),
      GoRoute(
        path: '/daily-diet/section/:id',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, state) => _fade(
          MaterialPage(
            child: DailyDietSectionScreen(
              sectionId: state.pathParameters['id']!,
              dateISO:
                  state.uri.queryParameters['date'] ??
                  dailyDietDateISO(appToday()),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/prayer/partners',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) =>
            _fade(const MaterialPage(child: PrayerPartnersScreen())),
      ),
      GoRoute(
        path: '/reports',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) =>
            _fade(const MaterialPage(child: ReportsScreen())),
        routes: [
          GoRoute(
            path: 'new/:type',
            pageBuilder: (_, state) => _fade(
              MaterialPage(
                child: ReportFormScreen(type: state.pathParameters['type']!),
              ),
            ),
          ),
          GoRoute(
            path: 'edit/:id',
            pageBuilder: (_, state) => _fade(
              MaterialPage(
                child: ReportFormScreen(reportId: state.pathParameters['id']!),
              ),
            ),
          ),
          GoRoute(
            path: ':id',
            pageBuilder: (_, state) => _fade(
              MaterialPage(
                child: ReportDetailScreen(
                  reportId: state.pathParameters['id']!,
                ),
              ),
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/reflections',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) =>
            _fade(const MaterialPage(child: ReflectionsScreen())),
      ),
      GoRoute(
        path: '/announcements',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) =>
            _fade(const MaterialPage(child: AnnouncementsScreen())),
      ),
      GoRoute(
        path: '/connect',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) =>
            _fade(const MaterialPage(child: ConnectScreen())),
      ),
      GoRoute(
        path: '/notifications',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) =>
            _fade(const MaterialPage(child: NotificationsScreen())),
      ),

      // ---------------------------------------------------- admin shell
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AreaShell(
          title: _adminShellTitle(shell.currentIndex),
          destinations: adminBottomDestinations,
          area: AppArea.admin,
          child: shell,
        ),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin',
                pageBuilder: (_, _) =>
                    const NoTransitionPage(child: AdminMoreScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/members',
                pageBuilder: (_, _) =>
                    const NoTransitionPage(child: AdminMembersScreen()),
                routes: [
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: rootNavigatorKey,
                    pageBuilder: (_, state) => _fade(
                      MaterialPage(
                        child: _AdminPage(
                          title: 'Member profile',
                          child: AdminMemberDetailScreen(
                            memberId: state.pathParameters['id']!,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/reports',
                pageBuilder: (_, _) =>
                    const NoTransitionPage(child: AdminReportsScreen()),
                routes: [
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: rootNavigatorKey,
                    pageBuilder: (_, state) => _fade(
                      MaterialPage(
                        child: _AdminPage(
                          title: 'Report',
                          child: AdminReportDetailScreen(
                            reportId: state.pathParameters['id']!,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),

      GoRoute(
        path: '/admin/dashboard',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) => _fade(
          MaterialPage(
            child: _AdminPage(
              title: 'Dashboard',
              child: AdminDashboardScreen(),
            ),
          ),
        ),
      ),

      // ----------------------------------------- admin full-screen routes
      GoRoute(
        path: '/admin/access',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) => _fade(
          const MaterialPage(
            child: _AdminPage(
              title: 'Admin access',
              child: AdminAccessScreen(),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/admin/shape-space',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) =>
            _fade(const MaterialPage(child: AdminShapeSpaceScreen())),
      ),
      GoRoute(
        path: '/admin/programmes',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) => _fade(
          const MaterialPage(
            child: _AdminPage(
              title: 'Programmes',
              child: AdminProgrammesScreen(),
            ),
          ),
        ),
        routes: [
          GoRoute(
            path: 'edit/:id',
            pageBuilder: (_, state) => _fade(
              MaterialPage(
                child: _AdminPage(
                  title: 'Edit programme',
                  child: ProgrammeEditScreen(
                    programmeId: state.pathParameters['id'],
                  ),
                ),
              ),
            ),
          ),
          GoRoute(
            path: 'new',
            pageBuilder: (_, _) => _fade(
              const MaterialPage(
                child: _AdminPage(
                  title: 'New programme',
                  child: ProgrammeEditScreen(),
                ),
              ),
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/admin/monthly-plans',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) => _fade(
          const MaterialPage(
            child: _AdminPage(
              title: 'Monthly plans',
              child: AdminMonthlyPlansScreen(),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/admin/weekly-plans',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) => _fade(
          const MaterialPage(
            child: _AdminPage(
              title: 'Weekly plans',
              child: AdminWeeklyPlansScreen(),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/admin/materials',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) => _fade(
          const MaterialPage(
            child: _AdminPage(
              title: 'Materials',
              child: AdminMaterialsScreen(),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/admin/daily-diet',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) => _fade(
          const MaterialPage(
            child: _AdminPage(
              title: 'Daily Diet',
              child: AdminDailyDietScreen(),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/admin/activities',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) => _fade(
          const MaterialPage(
            child: _AdminPage(
              title: 'Activities',
              child: AdminActivitiesScreen(),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/admin/prayer-partners',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) => _fade(
          const MaterialPage(
            child: _AdminPage(
              title: 'Prayer partners',
              child: AdminPrayerPartnersScreen(),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/admin/announcements',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) => _fade(
          const MaterialPage(
            child: _AdminPage(
              title: 'Announcements',
              child: AdminAnnouncementsScreen(),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/admin/connect-links',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) => _fade(
          const MaterialPage(
            child: _AdminPage(
              title: 'Connect with me links',
              child: AdminConnectLinksScreen(),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/admin/analytics',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) => _fade(
          const MaterialPage(
            child: _AdminPage(
              title: 'Analytics',
              child: AdminAnalyticsScreen(),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/admin/audit-logs',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) => _fade(
          const MaterialPage(
            child: _AdminPage(
              title: 'Audit log',
              child: AdminAuditLogsScreen(),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/admin/settings',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, _) => _fade(
          const MaterialPage(
            child: _AdminPage(title: 'Settings', child: AdminSettingsScreen()),
          ),
        ),
      ),
    ],
    errorBuilder: (context, state) => _NotFoundScreen(location: state.uri.path),
  );
  ref.onDispose(router.dispose);
  return router;
});

CustomTransitionPage<void> _fade(MaterialPage page) {
  return CustomTransitionPage<void>(
    key: page.key,
    // AppChrome paints the shared wallpaper once behind the whole navigator,
    // so pages stay transparent and the photo is never double-washed.
    child: page.child,
    transitionDuration: const Duration(milliseconds: 200),
    reverseTransitionDuration: const Duration(milliseconds: 160),
    transitionsBuilder: (_, animation, _, child) => FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
      child: child,
    ),
  );
}

/// Scaffold + app bar for the member full-screen routes.
///
/// The member dashboard sits on the root navigator (outside the member
/// shell), so it needs its own frame. The leading control pops when there is
/// something to return to, otherwise it falls back to the Home tab.
class _MemberPage extends StatelessWidget {
  const _MemberPage({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: 'Back',
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
      ),
      body: child,
    );
  }
}

/// Scaffold + app bar for the admin full-screen routes.
///
/// Those routes sit on the root navigator (outside the admin shell), so they
/// need their own frame. The leading control pops when there is something to
/// return to, otherwise it falls back to the admin "More" tab.
class _AdminPage extends StatelessWidget {
  const _AdminPage({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: 'Back',
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/admin');
            }
          },
        ),
      ),
      body: child,
    );
  }
}

String _memberShellTitle(int index, String location) {
  if (location == '/plan') return 'Diet Plan';
  return switch (index) {
    0 => 'Home',
    1 => "Today's Diet",
    2 => 'Bible',
    3 => 'AI Assistance',
    4 => 'Profile',
    _ => 'Home',
  };
}

String _adminShellTitle(int index) => switch (index) {
  0 => 'Home',
  1 => 'Members',
  2 => 'Reports & Reviews',
  _ => 'Home',
};

class _NotFoundScreen extends StatelessWidget {
  const _NotFoundScreen({required this.location});

  final String location;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('Page not found'),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.explore_outlined,
                size: 48,
                color: Color(0xFF7A8494),
              ),
              const SizedBox(height: 16),
              Text(
                'We couldn’t find “$location”.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.go('/home'),
                child: const Text('Go to Home'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
