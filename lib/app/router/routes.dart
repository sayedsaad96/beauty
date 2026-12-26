import 'dart:async';

import 'package:beauty/app/router/guards.dart';
import 'package:beauty/app/router/shells/business_shell.dart';
import 'package:beauty/app/router/shells/client_shell.dart';
import 'package:beauty/app/router/shells/model_shell.dart';
import 'package:beauty/app/router/shells/tab_placeholder_screen.dart';
import 'package:beauty/core/env/env.dart';
import 'package:beauty/core/links/attribution_token_store.dart';
import 'package:beauty/core/links/deep_link_handler.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/features/account/preferences/presentation/preferences_screen.dart';
import 'package:beauty/features/account/recovery/presentation/ownership_recovery_screen.dart';
import 'package:beauty/features/account/presentation/account_deletion_screen.dart';
import 'package:beauty/features/account/presentation/account_hub_screen.dart';
import 'package:beauty/features/account/presentation/data_export_screen.dart';
import 'package:beauty/features/account/presentation/edit_profile_screen.dart';
import 'package:beauty/features/account/presentation/help_support_screen.dart';
import 'package:beauty/features/account/presentation/legal_documents_hub_screen.dart';
import 'package:beauty/features/account/presentation/phone_change_screen.dart';
import 'package:beauty/features/auth/domain/auth_models.dart';
import 'package:beauty/features/auth/presentation/phone_auth_screen.dart';
import 'package:beauty/features/booking/data/booking_draft_store.dart';
import 'package:beauty/features/booking/home_visit_safety/presentation/home_visit_safety_card.dart';
import 'package:beauty/features/booking/presentation/booking_wizard_screen.dart';
import 'package:beauty/features/booking/rebook/presentation/rebook_banner.dart';
import 'package:beauty/features/booking_admin/presentation/business_booking_detail_screen.dart';
import 'package:beauty/features/booking_admin/presentation/business_bookings_screen.dart';
import 'package:beauty/features/brand_onboarding/presentation/brand_onboarding_screen.dart';
import 'package:beauty/features/brand_profile/presentation/brand_profile_screen.dart';
import 'package:beauty/features/brand_settings/presentation/activity_log_screen.dart';
import 'package:beauty/features/brand_settings/presentation/brand_settings_screen.dart';
import 'package:beauty/features/brand_settings/presentation/business_more_hub_screen.dart';
import 'package:beauty/features/branches/presentation/branches_screen.dart';
import 'package:beauty/features/business_dashboard/presentation/today_dashboard_screen.dart';
import 'package:beauty/features/calendar/presentation/business_calendar_screen.dart';
import 'package:beauty/features/catalog/presentation/catalog_screen.dart';
import 'package:beauty/features/client_bookings/presentation/client_booking_detail_screen.dart';
import 'package:beauty/features/client_bookings/presentation/client_bookings_screen.dart';
import 'package:beauty/features/collab_business/applications/presentation/business_applications_screen.dart';
import 'package:beauty/features/collab_business/castings/domain/casting_models.dart';
import 'package:beauty/features/collab_business/castings/presentation/business_castings_screen.dart';
import 'package:beauty/features/collab_business/castings/presentation/casting_editor_screen.dart';
import 'package:beauty/features/collab_business/directory/presentation/business_model_profile_screen.dart';
import 'package:beauty/features/collab_business/directory/presentation/model_directory_screen.dart';
import 'package:beauty/features/collab_business/hub/presentation/business_collab_hub_screen.dart';
import 'package:beauty/features/collab_business/rebook/presentation/rebook_collab_screen.dart';
import 'package:beauty/features/collab_business/sessions/presentation/business_session_detail_screen.dart';
import 'package:beauty/features/collab_business/sessions/presentation/business_sessions_screen.dart';
import 'package:beauty/features/collab_shared/agreement/presentation/agreement_detail_view.dart';
import 'package:beauty/features/commission/presentation/commission_ledger_screen.dart';
import 'package:beauty/features/crm/presentation/crm_screen.dart';
import 'package:beauty/features/discovery/home/presentation/home_screen.dart';
import 'package:beauty/features/insights/presentation/business_insights_screen.dart';
import 'package:beauty/features/loyalty/presentation/loyalty_offers_screen.dart';
import 'package:beauty/features/manual_booking/presentation/manual_booking_screen.dart';
import 'package:beauty/features/referrals/presentation/referral_program_screen.dart';
import 'package:beauty/features/model/applications/presentation/model_applications_screen.dart';
import 'package:beauty/features/model/castings/presentation/model_casting_detail_screen.dart';
import 'package:beauty/features/model/castings/presentation/model_opportunities_screen.dart';
import 'package:beauty/features/model/collaborations/presentation/model_agreement_detail_screen.dart';
import 'package:beauty/features/model/collaborations/presentation/model_collaborations_screen.dart';
import 'package:beauty/features/model/onboarding/presentation/model_onboarding_screen.dart';
import 'package:beauty/features/model/profile/presentation/model_open_call_screen.dart';
import 'package:beauty/features/model/profile/presentation/model_portfolio_screen.dart';
import 'package:beauty/features/model/profile/presentation/model_profile_screen.dart';
import 'package:beauty/features/notifications/presentation/notifications_inbox_screen.dart';
import 'package:beauty/features/onboarding/presentation/client_profile_onboarding_screen.dart';
import 'package:beauty/features/plans/presentation/plan_status_screen.dart';
import 'package:beauty/features/plans/subscriptions_p1/presentation/paid_subscription_shell_screen.dart';
import 'package:beauty/features/portfolio_manage/presentation/portfolio_manage_screen.dart';
import 'package:beauty/features/portfolio_view/presentation/look_detail_screen.dart';
import 'package:beauty/features/resources/presentation/resources_screen.dart';
import 'package:beauty/features/reviews/presentation/report_review_dialog.dart';
import 'package:beauty/features/reviews/presentation/submit_service_review_sheet.dart';
import 'package:beauty/features/reviews_manage/presentation/reviews_manage_screen.dart';
import 'package:beauty/features/safety/presentation/appeal_screen.dart';
import 'package:beauty/features/safety/presentation/blocked_accounts_screen.dart';
import 'package:beauty/features/safety/presentation/my_reports_screen.dart';
import 'package:beauty/features/safety/presentation/report_sheet.dart';
import 'package:beauty/features/safety/presentation/safety_center_screen.dart';
import 'package:beauty/features/saves/presentation/saves_screen.dart';
import 'package:beauty/features/search/presentation/explore_screen.dart';
import 'package:beauty/features/share_links/presentation/share_link_screen.dart';
import 'package:beauty/features/team/presentation/team_screen.dart';
import 'package:beauty/features/verification/presentation/verification_flow_screen.dart';
import 'package:beauty/features/onboarding/presentation/splash_screen.dart';
import 'package:beauty/features/onboarding/presentation/welcome_screen.dart';
import 'package:beauty/features/role_switch/domain/capabilities.dart';
import 'package:beauty/features/role_switch/presentation/capabilities_provider.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

abstract final class AppRoutes {
  static const splash = '/splash';
  static const welcome = '/welcome';
  static const authPhone = '/auth/phone';
  static const onboardingProfile = '/onboarding/profile';
  static const onboardingBrand = '/onboarding/brand';
  static const onboardingModel = '/onboarding/model';
  static const restricted = '/restricted';
  static const designSystem = '/design-system';

  // Client / Guest shell
  static const clientHome = '/home';
  static const clientExplore = '/explore';
  static const clientBookings = '/bookings';
  static const clientSaves = '/saves';
  static const clientAccount = '/account';
  static const accountProfile = '/account/profile';
  static const accountPhone = '/account/phone';
  static const accountDeletion = '/account/deletion';
  static const accountExport = '/account/export';
  static const accountHelp = '/account/help';
  static const accountLegal = '/account/legal';

  // Makeup Artist shell
  static const muaHome = '/mua/home';
  static const muaCalendar = '/mua/calendar';
  static const muaPortfolio = '/mua/portfolio';
  static const muaCollabs = '/mua/collabs';
  static const muaMore = '/mua/more';

  // Beauty Center shell
  static const centerHome = '/center/home';
  static const centerCalendar = '/center/calendar';
  static const centerBranches = '/center/branches';
  static const centerCollabs = '/center/collabs';
  static const centerMore = '/center/more';

  // Business shared routes
  static const businessSettings = '/business/settings';
  static const businessShareLink = '/business/share-link';
  static const businessCatalog = '/business/catalog';
  static const businessResources = '/business/resources';
  static const businessTeam = '/business/team';
  static const businessPortfolio = '/business/portfolio';
  static const businessPlan = '/business/plan';
  static const businessBranches = '/business/branches';
  static const businessManualBooking = '/business/manual-booking';
  static const businessBookings = '/business/bookings';
  static const businessCrm = '/business/crm';
  static const businessReviews = '/business/reviews';
  static const businessInsights = '/business/insights';
  static const businessActivity = '/business/activity';
  static const businessDirectory = '/business/directory';
  static const businessCastings = '/business/castings';
  static const businessApplications = '/business/applications';
  static const businessSessions = '/business/sessions';
  static const businessRebookCollab = '/business/rebook-collab';

  // Model shell
  static const modelOpportunities = '/model/opportunities';
  static const modelApplications = '/model/applications';
  static const modelPortfolio = '/model/portfolio';
  static const modelCollabs = '/model/collabs';
  static const modelProfile = '/model/profile';

  static String homeForExperience(AppExperience experience) =>
      switch (experience) {
        AppExperience.guest || AppExperience.client => clientHome,
        AppExperience.makeupArtist => muaHome,
        AppExperience.beautyCenter => centerHome,
        AppExperience.model => modelOpportunities,
      };
}

String _restrictedLocation(RouteGuardOutcome outcome, String returnTo) => Uri(
  path: AppRoutes.restricted,
  queryParameters: {'reason': outcome.name, 'returnTo': returnTo},
).toString();

RouteGuardOutcome _parseReason(String? name) {
  for (final value in RouteGuardOutcome.values) {
    if (value.name == name) return value;
  }
  return RouteGuardOutcome.restrictedNotAllowed;
}

GoRouter createAppRouter({
  required Env env,
  required WidgetRef ref,
  Map<String, WidgetBuilder> devRoutes = const {},
  String initialLocation = AppRoutes.clientHome,
  VoidCallback? onSystemExit,
}) {
  final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');
  final clientBranchKeys = List.generate(
    5,
    (i) => GlobalKey<NavigatorState>(debugLabel: 'client-tab-$i'),
  );
  final muaBranchKeys = List.generate(
    5,
    (i) => GlobalKey<NavigatorState>(debugLabel: 'mua-tab-$i'),
  );
  final centerBranchKeys = List.generate(
    5,
    (i) => GlobalKey<NavigatorState>(debugLabel: 'center-tab-$i'),
  );
  final modelBranchKeys = List.generate(
    5,
    (i) => GlobalKey<NavigatorState>(debugLabel: 'model-tab-$i'),
  );

  final allowDevCatalog =
      env.flavor == 'dev' && devRoutes.containsKey(AppRoutes.designSystem);

  Widget buildAccountHub(BuildContext context) => AccountHubScreen(
    onSignIn: () => context.push(
      Uri(
        path: AppRoutes.authPhone,
        queryParameters: {'returnTo': GoRouterState.of(context).uri.toString()},
      ).toString(),
    ),
    onExperienceSelected: (selection) =>
        context.go(AppRoutes.homeForExperience(selection.experience)),
    onAddBrand: () => context.push(AppRoutes.onboardingBrand),
    onAddModel: () => context.push(AppRoutes.onboardingModel),
    onSignedOut: () => context.go(AppRoutes.clientHome),
    onOpenSection: (section) {
      final path = switch (section) {
        'profile' => AppRoutes.accountProfile,
        'phone' => AppRoutes.accountPhone,
        'deletion' => AppRoutes.accountDeletion,
        'export' => AppRoutes.accountExport,
        'help' => AppRoutes.accountHelp,
        'legal' => AppRoutes.accountLegal,
        'notifications' => '/notifications',
        'privacy' => '/account/preferences',
        'safety' => '/account/safety',
        _ => null,
      };
      if (path != null) context.push(path);
    },
    onOpenDevCatalog: allowDevCatalog
        ? () => context.push(AppRoutes.designSystem)
        : null,
  );

  Widget buildBusinessMore(BuildContext context, bool isBeautyCenter) {
    final caps =
        ref.read(userCapabilitiesProvider).asData?.value ??
        UserCapabilities.guest;
    final matching = caps.brandMemberships.where(
      (m) => m.isBeautyCenter == isBeautyCenter,
    );
    final brandId = matching.isNotEmpty
        ? matching.first.brandId
        : (caps.brandMemberships.isNotEmpty
              ? caps.brandMemberships.first.brandId
              : '');
    if (brandId.isEmpty) return buildAccountHub(context);
    return BusinessMoreHubScreen(
      brandId: brandId,
      onOpenSettings: () =>
          context.push('${AppRoutes.businessSettings}?brandId=$brandId'),
      onOpenShareLink: () =>
          context.push('${AppRoutes.businessShareLink}?brandId=$brandId'),
      onOpenCatalog: () =>
          context.push('${AppRoutes.businessCatalog}?brandId=$brandId'),
      onOpenBranches: () =>
          context.push('${AppRoutes.businessBranches}?brandId=$brandId'),
      onOpenResources: () =>
          context.push('${AppRoutes.businessResources}?brandId=$brandId'),
      onOpenTeam: () =>
          context.push('${AppRoutes.businessTeam}?brandId=$brandId'),
      onOpenPortfolio: () =>
          context.push('${AppRoutes.businessPortfolio}?brandId=$brandId'),
      onOpenPlan: () =>
          context.push('${AppRoutes.businessPlan}?brandId=$brandId'),
      onOpenBookings: () =>
          context.push('${AppRoutes.businessBookings}?brandId=$brandId'),
      onOpenCrm: () =>
          context.push('${AppRoutes.businessCrm}?brandId=$brandId'),
      onOpenReviews: () =>
          context.push('${AppRoutes.businessReviews}?brandId=$brandId'),
      onOpenInsights: () =>
          context.push('${AppRoutes.businessInsights}?brandId=$brandId'),
      onOpenActivity: () =>
          context.push('${AppRoutes.businessActivity}?brandId=$brandId'),
      onOpenTrust: () => context.go(
        isBeautyCenter ? AppRoutes.centerCollabs : AppRoutes.muaCollabs,
      ),
      onOpenAccount: () => context.push(AppRoutes.clientAccount),
    );
  }

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: initialLocation,
    redirect: (context, state) {
      final location = state.uri.toString();
      if (state.uri.path == AppRoutes.restricted) return null;
      final capabilities =
          ref.read(userCapabilitiesProvider).asData?.value ??
          UserCapabilities.guest;
      final decision = evaluateRouteGuard(location, capabilities);
      if (decision != RouteGuardOutcome.allow) {
        return _restrictedLocation(decision, location);
      }
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) =>
            SplashScreen(onContinue: () => context.go(AppRoutes.welcome)),
      ),
      GoRoute(
        path: AppRoutes.welcome,
        builder: (context, state) => WelcomeScreen(
          onBrowseAsGuest: () => context.go(AppRoutes.clientHome),
          onSignIn: () => context.push(AppRoutes.authPhone),
        ),
      ),
      GoRoute(
        path: AppRoutes.authPhone,
        builder: (context, state) {
          final returnTo = state.uri.queryParameters['returnTo'];
          return PhoneAuthScreen(
            returnTo: returnTo,
            onBack: () {
              if (returnTo != null && returnTo.startsWith('/book/')) {
                unawaited(
                  ref
                      .read(bookingDraftStoreProvider)
                      .clear()
                      .catchError((_) {}),
                );
              }
              if (context.canPop()) {
                context.pop();
              } else {
                context.go(AppRoutes.clientHome);
              }
            },
            onExistingUserSignedIn: (target) {
              ref.invalidate(userCapabilitiesProvider);
              context.go(target ?? AppRoutes.clientHome);
            },
            onNeedsOnboarding: (status, target) {
              final uri = Uri(
                path: AppRoutes.onboardingProfile,
                queryParameters: {'returnTo': ?target},
              );
              context.go(uri.toString(), extra: status);
            },
          );
        },
      ),
      GoRoute(
        path: AppRoutes.onboardingProfile,
        builder: (context, state) {
          final status = state.extra is AccountOnboardingStatus
              ? state.extra as AccountOnboardingStatus
              : null;
          final returnTo = state.uri.queryParameters['returnTo'];
          return ClientProfileOnboardingScreen(
            initialStatus: status,
            returnTo: returnTo,
            onCompleted: (target) {
              ref.invalidate(userCapabilitiesProvider);
              context.go(target ?? AppRoutes.clientHome);
            },
          );
        },
      ),
      GoRoute(
        path: AppRoutes.onboardingBrand,
        builder: (context, state) => BrandOnboardingScreen(
          onBack: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.clientHome),
          onPublished: (draft) {
            ref.invalidate(userCapabilitiesProvider);
            context.go(
              draft.isBeautyCenter ? AppRoutes.centerHome : AppRoutes.muaHome,
            );
          },
        ),
      ),
      GoRoute(
        path: '/model/verification',
        builder: (context, state) => VerificationFlowScreen(
          env: env,
          onBack: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.modelCollabs),
        ),
      ),
      GoRoute(
        path: AppRoutes.onboardingModel,
        builder: (context, state) => ModelOnboardingScreen(
          onBack: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.clientHome),
          onCompleted: () {
            ref.invalidate(userCapabilitiesProvider);
            context.go(AppRoutes.modelOpportunities);
          },
        ),
      ),
      GoRoute(
        path: AppRoutes.restricted,
        builder: (context, state) {
          final outcome = _parseReason(state.uri.queryParameters['reason']);
          final returnTo = state.uri.queryParameters['returnTo'];
          return RestrictedRouteScreen(
            outcome: outcome,
            onBackHome: () => context.go(AppRoutes.clientHome),
            onSignIn: () => context.go(
              Uri(
                path: AppRoutes.authPhone,
                queryParameters: {'returnTo': ?returnTo},
              ).toString(),
            ),
          );
        },
      ),
      GoRoute(
        path: '/model/open-call',
        builder: (context, state) => ModelOpenCallScreen(
          onBack: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.modelProfile),
        ),
      ),
      GoRoute(
        path: '/models/:id',
        builder: (context, state) => ModelProfileScreen(
          onBack: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.clientHome),
          onOpenOpenCall: () => context.push('/model/open-call'),
          onStartVerification: () => context.push('/model/verification'),
          onOpenAccount: () => context.push(AppRoutes.clientAccount),
        ),
      ),
      GoRoute(
        path: '/castings/:id',
        builder: (context, state) => ModelCastingDetailScreen(
          castingId: state.pathParameters['id'] ?? '',
          onBack: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.modelOpportunities),
          onReportCasting: () => ReportSheet.show(
            context,
            targetType: 'CASTING',
            targetId: state.pathParameters['id'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: '/collabs/:id',
        builder: (context, state) {
          final isBrand = state.uri.queryParameters['view'] != 'model';
          final agreementId = state.pathParameters['id'] ?? '';
          return Scaffold(
            appBar: AppTopBar(
              title: AppLocalizations.of(context)!.agreementDetailTitle,
              onBack: () => context.canPop()
                  ? context.pop()
                  : context.go(AppRoutes.muaCollabs),
            ),
            body: SafeArea(
              top: false,
              child: AgreementDetailView(
                agreementId: agreementId,
                isBrandView: isBrand,
                onRebook: isBrand
                    ? () => context.push(
                        '${AppRoutes.businessRebookCollab}?agreementId=$agreementId',
                      )
                    : null,
                onReportSafety: () => ReportSheet.show(
                  context,
                  targetType: 'AGREEMENT',
                  targetId: agreementId,
                ),
              ),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.businessRebookCollab,
        builder: (context, state) => RebookCollabScreen(
          agreementId: state.uri.queryParameters['agreementId'] ?? '',
          onBack: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.muaCollabs),
          onCompleted: (_) => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.businessSessions),
        ),
      ),
      GoRoute(
        path: AppRoutes.businessSessions,
        builder: (context, state) {
          final brandId = state.uri.queryParameters['brandId'] ?? '';
          return BusinessSessionsScreen(
            brandId: brandId,
            onBack: () => context.canPop()
                ? context.pop()
                : context.go(AppRoutes.muaCollabs),
            onOpenSession: (sessionId) => context.push(
              '${AppRoutes.businessSessions}/$sessionId?brandId=$brandId',
            ),
          );
        },
      ),
      GoRoute(
        path: '${AppRoutes.businessSessions}/:id',
        builder: (context, state) {
          final brandId = state.uri.queryParameters['brandId'] ?? '';
          return BusinessSessionDetailScreen(
            brandId: brandId,
            sessionId: state.pathParameters['id'] ?? '',
            onBack: () => context.canPop()
                ? context.pop()
                : context.go(AppRoutes.businessSessions),
            onOpenAgreement: (agId) =>
                context.push('/collabs/$agId?view=brand'),
            onRebook: (agId) => context.push(
              '${AppRoutes.businessRebookCollab}?agreementId=$agId',
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.businessApplications,
        builder: (context, state) => BusinessApplicationsScreen(
          brandId: state.uri.queryParameters['brandId'] ?? '',
          castingId: state.uri.queryParameters['castingId'],
          onBack: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.muaCollabs),
        ),
      ),
      GoRoute(
        path: '${AppRoutes.businessCastings}/:id/applications',
        builder: (context, state) => BusinessApplicationsScreen(
          brandId: state.uri.queryParameters['brandId'] ?? '',
          castingId: state.pathParameters['id'],
          onBack: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.businessCastings),
        ),
      ),
      GoRoute(
        path: AppRoutes.businessCastings,
        builder: (context, state) {
          final brandId = state.uri.queryParameters['brandId'] ?? '';
          return BusinessCastingsScreen(
            brandId: brandId,
            onBack: () => context.canPop()
                ? context.pop()
                : context.go(AppRoutes.muaCollabs),
            onCreateCasting: () => context.push(
              '${AppRoutes.businessCastings}/new?brandId=$brandId',
            ),
            onEditCasting: (item) => context.push(
              '${AppRoutes.businessCastings}/${item.id}/edit?brandId=$brandId',
              extra: item,
            ),
            onOpenApplications: (castingId) => context.push(
              '${AppRoutes.businessCastings}/$castingId/applications?brandId=$brandId',
            ),
          );
        },
      ),
      GoRoute(
        path: '${AppRoutes.businessCastings}/new',
        builder: (context, state) => CastingEditorScreen(
          brandId: state.uri.queryParameters['brandId'] ?? '',
          initialVisibility:
              state.uri.queryParameters['visibility'] ?? 'PUBLIC_PROFESSIONAL',
          onBack: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.businessCastings),
          onCompleted: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.businessCastings),
        ),
      ),
      GoRoute(
        path: '${AppRoutes.businessCastings}/:id/edit',
        builder: (context, state) => CastingEditorScreen(
          brandId: state.uri.queryParameters['brandId'] ?? '',
          existing: state.extra is BrandCastingItem
              ? state.extra as BrandCastingItem
              : null,
          onBack: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.businessCastings),
          onCompleted: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.businessCastings),
        ),
      ),
      GoRoute(
        path: AppRoutes.businessDirectory,
        builder: (context, state) {
          final brandId = state.uri.queryParameters['brandId'] ?? '';
          return ModelDirectoryScreen(
            brandId: brandId,
            onBack: () => context.canPop()
                ? context.pop()
                : context.go(AppRoutes.muaCollabs),
            onOpenProfile: (modelId) => context.push(
              '${AppRoutes.businessDirectory}/$modelId?brandId=$brandId',
            ),
          );
        },
      ),
      GoRoute(
        path: '${AppRoutes.businessDirectory}/:modelId',
        builder: (context, state) {
          final brandId = state.uri.queryParameters['brandId'] ?? '';
          return BusinessModelProfileScreen(
            brandId: brandId,
            modelUserId: state.pathParameters['modelId'] ?? '',
            onBack: () => context.canPop()
                ? context.pop()
                : context.go(AppRoutes.businessDirectory),
            onCreateInviteOnlyCasting: () => context.push(
              '${AppRoutes.businessCastings}/new?brandId=$brandId&visibility=INVITE_ONLY',
            ),
            onReportModel: () => ReportSheet.show(
              context,
              targetType: 'MODEL_PROFILE',
              targetId: state.pathParameters['modelId'] ?? '',
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.businessActivity,
        builder: (context, state) => BrandActivityLogScreen(
          brandId: state.uri.queryParameters['brandId'] ?? '',
          onBack: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.muaMore),
        ),
      ),
      GoRoute(
        path: AppRoutes.businessInsights,
        builder: (context, state) => BusinessInsightsScreen(
          brandId: state.uri.queryParameters['brandId'] ?? '',
          onBack: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.muaMore),
        ),
      ),
      GoRoute(
        path: AppRoutes.businessReviews,
        builder: (context, state) => ReviewsManageScreen(
          brandId: state.uri.queryParameters['brandId'] ?? '',
          onBack: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.muaMore),
        ),
      ),
      GoRoute(
        path: AppRoutes.businessCrm,
        builder: (context, state) {
          final brandId = state.uri.queryParameters['brandId'] ?? '';
          return CrmScreen(
            brandId: brandId,
            onBack: () => context.canPop()
                ? context.pop()
                : context.go(AppRoutes.muaMore),
            onBookForCustomer: (id, name) => context.push(
              Uri(
                path: AppRoutes.businessManualBooking,
                queryParameters: {
                  'brandId': brandId,
                  'customerId': id,
                  'customerName': name,
                },
              ).toString(),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.businessBookings,
        builder: (context, state) {
          final brandId = state.uri.queryParameters['brandId'] ?? '';
          return BusinessBookingsScreen(
            brandId: brandId,
            onBack: () => context.canPop()
                ? context.pop()
                : context.go(AppRoutes.muaHome),
            onOpenBooking: (id) => context.push(
              '${AppRoutes.businessBookings}/$id?brandId=$brandId',
            ),
          );
        },
      ),
      GoRoute(
        path: '${AppRoutes.businessBookings}/:id',
        builder: (context, state) => BusinessBookingDetailScreen(
          brandId: state.uri.queryParameters['brandId'] ?? '',
          bookingId: state.pathParameters['id'] ?? '',
          homeVisitSafetyPanelBuilder: (_) => HomeVisitSafetyCard(
            bookingId: state.pathParameters['id'] ?? '',
            isBusiness: true,
          ),
          onBack: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.businessBookings),
        ),
      ),
      GoRoute(
        path: AppRoutes.businessManualBooking,
        builder: (context, state) => ManualBookingScreen(
          brandId: state.uri.queryParameters['brandId'] ?? '',
          initialCustomerId: state.uri.queryParameters['customerId'],
          initialCustomerName: state.uri.queryParameters['customerName'],
          onBack: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.muaHome),
        ),
      ),
      GoRoute(
        path: AppRoutes.businessSettings,
        builder: (context, state) => BrandSettingsScreen(
          brandId: state.uri.queryParameters['brandId'] ?? '',
          onBack: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.muaMore),
        ),
      ),
      GoRoute(
        path: AppRoutes.businessShareLink,
        builder: (context, state) => ShareLinkScreen(
          brandId: state.uri.queryParameters['brandId'] ?? '',
          onBack: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.muaMore),
        ),
      ),
      GoRoute(
        path: AppRoutes.businessBranches,
        builder: (context, state) => BranchesScreen(
          brandId: state.uri.queryParameters['brandId'] ?? '',
          onBack: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.centerMore),
        ),
      ),
      GoRoute(
        path: AppRoutes.businessCatalog,
        builder: (context, state) => CatalogScreen(
          brandId: state.uri.queryParameters['brandId'] ?? '',
          onBack: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.muaMore),
        ),
      ),
      GoRoute(
        path: '/links/open',
        builder: (context, state) => _ShareLinkResumeScreen(
          env: env,
          kind: state.uri.queryParameters['kind'] ?? '',
          token: state.uri.queryParameters['token'] ?? '',
          onResolved: (location) => context.go(location),
        ),
      ),
      GoRoute(
        path: '/brands/id/:id',
        builder: (context, state) {
          final brandIdParam = state.pathParameters['id'] ?? '';
          final fromShare = state.uri.queryParameters['fromShare'] == '1';
          final routeToken = state.uri.queryParameters['attributionToken'];
          return BrandProfileScreen(
            brandId: brandIdParam,
            linkDomain: env.linkDomain,
            fromShareLink: fromShare,
            attributionToken: routeToken,
            onBack: () => context.canPop()
                ? context.pop()
                : context.go(AppRoutes.clientHome),
            onOpenLook: (lookId) {
              final token =
                  routeToken ??
                  ref
                      .read(attributionTokenStoreProvider)
                      .peekForBrand(brandIdParam);
              context.push(
                Uri(
                  path: '/looks/$lookId',
                  queryParameters: {
                    if (fromShare || (token != null && token.isNotEmpty))
                      'fromShare': '1',
                    'attributionToken': ?token,
                  },
                ).toString(),
              );
            },
            onBookService: (brandId, branchId, serviceId) {
              final token =
                  routeToken ??
                  ref.read(attributionTokenStoreProvider).peekForBrand(brandId);
              context.push(
                Uri(
                  path: '/book/$brandId',
                  queryParameters: {
                    'branchId': branchId,
                    'serviceId': serviceId,
                    'attributionToken': ?token,
                  },
                ).toString(),
              );
            },
            onReportReview: (reviewId) => showDialog<bool>(
              context: context,
              builder: (_) => ReportReviewDialog(reviewId: reviewId),
            ),
          );
        },
      ),
      GoRoute(
        path: '/brands/:slug',
        builder: (context, state) {
          final fromShare = state.uri.queryParameters['fromShare'] == '1';
          final routeToken = state.uri.queryParameters['attributionToken'];
          return BrandProfileScreen(
            slug: state.pathParameters['slug'],
            linkDomain: env.linkDomain,
            fromShareLink: fromShare,
            attributionToken: routeToken,
            onBack: () => context.canPop()
                ? context.pop()
                : context.go(AppRoutes.clientHome),
            onOpenLook: (lookId) => context.push(
              Uri(
                path: '/looks/$lookId',
                queryParameters: {
                  if (fromShare ||
                      (routeToken != null && routeToken.isNotEmpty))
                    'fromShare': '1',
                  'attributionToken': ?routeToken,
                },
              ).toString(),
            ),
            onBookService: (brandId, branchId, serviceId) {
              final token =
                  routeToken ??
                  ref.read(attributionTokenStoreProvider).peekForBrand(brandId);
              context.push(
                Uri(
                  path: '/book/$brandId',
                  queryParameters: {
                    'branchId': branchId,
                    'serviceId': serviceId,
                    'attributionToken': ?token,
                  },
                ).toString(),
              );
            },
            onReportReview: (reviewId) => showDialog<bool>(
              context: context,
              builder: (_) => ReportReviewDialog(reviewId: reviewId),
            ),
          );
        },
      ),
      GoRoute(
        path: '/book/:brandId',
        builder: (context, state) => BookingWizardScreen(
          brandId: state.pathParameters['brandId'] ?? '',
          initialBranchId: state.uri.queryParameters['branchId'],
          initialServiceId: state.uri.queryParameters['serviceId'],
          sourcePortfolioId: state.uri.queryParameters['sourcePortfolioId'],
          rebookSourceType: state.uri.queryParameters['rebookSourceType'],
          rebookSourceId: state.uri.queryParameters['rebookSourceId'],
          rebookBanner: state.uri.queryParameters['rebookSourceType'] != null
              ? const RebookBanner()
              : null,
          attributionToken: state.uri.queryParameters['attributionToken'],
          resumeToken: state.uri.queryParameters['resumeToken'],
          onBack: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.clientHome),
          onRequireSignIn: (returnTo) => context.push(
            Uri(
              path: AppRoutes.authPhone,
              queryParameters: {'returnTo': returnTo},
            ).toString(),
          ),
          onBookingCreated: (result) =>
              context.go('/bookings/${result.bookingId}'),
        ),
      ),
      GoRoute(
        path: '/bookings/:id',
        builder: (context, state) => ClientBookingDetailScreen(
          bookingId: state.pathParameters['id'] ?? '',
          onBack: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.clientBookings),
          onRebook: (detail) => context.push(
            '/book/${detail.brandId}?branchId=${detail.branchId}&rebookSourceType=BOOKING&rebookSourceId=${detail.id}',
          ),
          onWriteReview: (detail) => showModalBottomSheet<bool>(
            context: context,
            isScrollControlled: true,
            builder: (_) => SubmitServiceReviewSheet(bookingId: detail.id),
          ),
          homeVisitSafetyPanelBuilder: (_) => HomeVisitSafetyCard(
            bookingId: state.pathParameters['id'] ?? '',
            isBusiness: false,
          ),
        ),
      ),
      GoRoute(
        path: '/looks/:id',
        builder: (context, state) {
          final fromShare = state.uri.queryParameters['fromShare'] == '1';
          final routeToken = state.uri.queryParameters['attributionToken'];
          final lookId = state.pathParameters['id'] ?? '';
          return LookDetailScreen(
            lookId: lookId,
            linkDomain: env.linkDomain,
            fromShareLink: fromShare,
            attributionToken: routeToken,
            onBack: () => context.canPop()
                ? context.pop()
                : context.go(AppRoutes.clientHome),
            onOpenBrand: (brandId) {
              final token =
                  routeToken ??
                  ref.read(attributionTokenStoreProvider).peekForBrand(brandId);
              context.push(
                Uri(
                  path: '/brands/id/$brandId',
                  queryParameters: {
                    if (fromShare || (token != null && token.isNotEmpty))
                      'fromShare': '1',
                    'attributionToken': ?token,
                  },
                ).toString(),
              );
            },
            onBookLook: (brandId, branchId, serviceId) {
              final token =
                  routeToken ??
                  ref.read(attributionTokenStoreProvider).peekForBrand(brandId);
              context.push(
                Uri(
                  path: '/book/$brandId',
                  queryParameters: {
                    'branchId': branchId,
                    'serviceId': serviceId,
                    'sourcePortfolioId': lookId,
                    'attributionToken': ?token,
                  },
                ).toString(),
              );
            },
            onOpenOtherLook: (otherLookId) => context.push(
              Uri(
                path: '/looks/$otherLookId',
                queryParameters: {
                  if (fromShare ||
                      (routeToken != null && routeToken.isNotEmpty))
                    'fromShare': '1',
                  'attributionToken': ?routeToken,
                },
              ).toString(),
            ),
            onReportLook: (id) => ReportSheet.show(
              context,
              targetType: 'PORTFOLIO_ITEM',
              targetId: id,
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.businessResources,
        builder: (context, state) => ResourcesScreen(
          brandId: state.uri.queryParameters['brandId'] ?? '',
          onBack: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.muaMore),
        ),
      ),
      GoRoute(
        path: AppRoutes.businessTeam,
        builder: (context, state) => TeamScreen(
          brandId: state.uri.queryParameters['brandId'] ?? '',
          onBack: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.muaMore),
        ),
      ),
      GoRoute(
        path: AppRoutes.businessPortfolio,
        builder: (context, state) => PortfolioManageScreen(
          brandId: state.uri.queryParameters['brandId'] ?? '',
          onBack: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.muaMore),
        ),
      ),
      GoRoute(
        path: '/business/commission',
        builder: (context, state) => CommissionLedgerScreen(
          onBack: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.muaMore),
        ),
      ),
      GoRoute(
        path: '/business/subscriptions-p1',
        builder: (context, state) => PaidSubscriptionShellScreen(
          brandId: state.uri.queryParameters['brandId'] ?? '',
          onBack: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.muaMore),
        ),
      ),
      GoRoute(
        path: AppRoutes.businessPlan,
        builder: (context, state) => PlanStatusScreen(
          brandId: state.uri.queryParameters['brandId'] ?? '',
          onBack: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.muaMore),
        ),
      ),
      GoRoute(
        path: '/account/safety',
        builder: (context, state) => SafetyCenterScreen(
          onBack: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.clientAccount),
          onOpenBlocks: () => context.push('/account/safety/blocks'),
          onOpenReports: () => context.push('/account/safety/reports'),
          onOpenAppeals: () => context.push('/account/safety/appeals'),
        ),
        routes: [
          GoRoute(
            path: 'blocks',
            builder: (context, state) => BlockedAccountsScreen(
              onBack: () => context.canPop()
                  ? context.pop()
                  : context.go('/account/safety'),
            ),
          ),
          GoRoute(
            path: 'reports',
            builder: (context, state) => MyReportsScreen(
              onBack: () => context.canPop()
                  ? context.pop()
                  : context.go('/account/safety'),
            ),
          ),
          GoRoute(
            path: 'appeals',
            builder: (context, state) => AppealScreen(
              onBack: () => context.canPop()
                  ? context.pop()
                  : context.go('/account/safety'),
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/account/referrals',
        builder: (context, state) => ReferralProgramScreen(
          onBack: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.clientAccount),
        ),
      ),
      GoRoute(
        path: '/account/loyalty',
        builder: (context, state) => LoyaltyOffersScreen(
          onBack: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.clientAccount),
        ),
      ),
      GoRoute(
        path: '/account/preferences',
        builder: (context, state) => PreferencesScreen(
          onBack: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.clientAccount),
        ),
      ),
      GoRoute(
        path: '/notifications',
        builder: (context, state) => NotificationsInboxScreen(
          onBack: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.clientHome),
          onOpenRoute: (route) => context.push(route),
        ),
      ),
      GoRoute(
        path: AppRoutes.accountProfile,
        builder: (context, state) => EditProfileScreen(
          onBack: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.clientAccount),
        ),
      ),
      GoRoute(
        path: AppRoutes.accountPhone,
        builder: (context, state) => PhoneChangeScreen(
          onBack: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.clientAccount),
        ),
      ),
      GoRoute(
        path: AppRoutes.accountDeletion,
        builder: (context, state) => AccountDeletionScreen(
          onBack: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.clientAccount),
        ),
      ),
      GoRoute(
        path: AppRoutes.accountExport,
        builder: (context, state) => DataExportScreen(
          onBack: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.clientAccount),
        ),
      ),
      GoRoute(
        path: '/account/recovery',
        builder: (context, state) => OwnershipRecoveryScreen(
          onBack: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.accountHelp),
        ),
      ),
      GoRoute(
        path: AppRoutes.accountHelp,
        builder: (context, state) => HelpSupportScreen(
          onBack: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.clientAccount),
          onOpenRecovery: () => context.push('/account/recovery'),
        ),
      ),
      GoRoute(
        path: AppRoutes.accountLegal,
        builder: (context, state) => LegalDocumentsHubScreen(
          onBack: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.clientAccount),
        ),
      ),
      if (allowDevCatalog)
        GoRoute(
          path: AppRoutes.designSystem,
          builder: (context, state) =>
              devRoutes[AppRoutes.designSystem]!(context),
        ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => ClientShell(
          navigationShell: navigationShell,
          branchNavigatorKeys: clientBranchKeys,
          onSystemExit: onSystemExit,
        ),
        branches: [
          StatefulShellBranch(
            navigatorKey: clientBranchKeys[0],
            routes: [
              GoRoute(
                path: AppRoutes.clientHome,
                builder: (context, state) => HomeScreen(
                  onSignIn: () => context.push(
                    Uri(
                      path: AppRoutes.authPhone,
                      queryParameters: {'returnTo': AppRoutes.clientHome},
                    ).toString(),
                  ),
                  onOpenNotifications: () => context.push('/notifications'),
                  onOpenCategory: (categoryId) => context.go(
                    Uri(
                      path: AppRoutes.clientExplore,
                      queryParameters: {'categoryId': categoryId},
                    ).toString(),
                  ),
                  onOpenLook: (lookId) => context.push('/looks/$lookId'),
                  onOpenBrand: (brandId) => context.push('/brands/id/$brandId'),
                  onRebook: (s) => context.push(
                    '/book/${s.brandId}?branchId=${s.branchId}&rebookSourceType=BOOKING&rebookSourceId=${s.bookingId}',
                  ),
                ),
                routes: [
                  GoRoute(
                    path: 'detail/:id',
                    builder: (context, state) => LookDetailScreen(
                      lookId: state.pathParameters['id'] ?? '',
                      linkDomain: env.linkDomain,
                      onBack: () => context.pop(),
                      onOpenBrand: (brandId) =>
                          context.push('/brands/id/$brandId'),
                      onOpenOtherLook: (lookId) =>
                          context.push('/looks/$lookId'),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: clientBranchKeys[1],
            routes: [
              GoRoute(
                path: AppRoutes.clientExplore,
                builder: (context, state) => ExploreScreen(
                  initialCategoryId: state.uri.queryParameters['categoryId'],
                  onOpenLook: (lookId) => context.push('/looks/$lookId'),
                  onOpenBrand: (brandId) => context.push('/brands/id/$brandId'),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: clientBranchKeys[2],
            routes: [
              GoRoute(
                path: AppRoutes.clientBookings,
                builder: (context, state) => ClientBookingsScreen(
                  onSignIn: () => context.push(
                    Uri(
                      path: AppRoutes.authPhone,
                      queryParameters: {'returnTo': AppRoutes.clientBookings},
                    ).toString(),
                  ),
                  onOpenBooking: (id) => context.push('/bookings/$id'),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: clientBranchKeys[3],
            routes: [
              GoRoute(
                path: AppRoutes.clientSaves,
                builder: (context, state) => SavesScreen(
                  onSignIn: () => context.push(
                    Uri(
                      path: AppRoutes.authPhone,
                      queryParameters: {'returnTo': AppRoutes.clientSaves},
                    ).toString(),
                  ),
                  onOpenLook: (id) => context.push('/looks/$id'),
                  onOpenBrand: (id) => context.push('/brands/id/$id'),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: clientBranchKeys[4],
            routes: [
              GoRoute(
                path: AppRoutes.clientAccount,
                builder: (context, state) => buildAccountHub(context),
              ),
            ],
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => BusinessShell(
          isBeautyCenter: false,
          navigationShell: navigationShell,
          branchNavigatorKeys: muaBranchKeys,
          onSystemExit: onSystemExit,
        ),
        branches: [
          StatefulShellBranch(
            navigatorKey: muaBranchKeys[0],
            routes: [
              GoRoute(
                path: AppRoutes.muaHome,
                builder: (context, state) {
                  final caps =
                      ref.read(userCapabilitiesProvider).asData?.value ??
                      UserCapabilities.guest;
                  final matching = caps.brandMemberships.where(
                    (m) => !m.isBeautyCenter,
                  );
                  final brandId = matching.isNotEmpty
                      ? matching.first.brandId
                      : (caps.brandMemberships.isNotEmpty
                            ? caps.brandMemberships.first.brandId
                            : '');
                  if (brandId.isEmpty) {
                    return TabPlaceholderScreen(
                      title: AppLocalizations.of(context)!.navBusinessOverview,
                    );
                  }
                  return TodayDashboardScreen(
                    brandId: brandId,
                    onAddManualBooking: () => context.push(
                      '${AppRoutes.businessManualBooking}?brandId=$brandId',
                    ),
                    onBlockTime: () => context.push(
                      '${AppRoutes.businessResources}?brandId=$brandId',
                    ),
                    onShareBrandLink: () => context.push(
                      '${AppRoutes.businessShareLink}?brandId=$brandId',
                    ),
                    onOpenBooking: (id) => context.push(
                      '${AppRoutes.businessBookings}/$id?brandId=$brandId',
                    ),
                    onOpenPlan: () => context.push(
                      '${AppRoutes.businessPlan}?brandId=$brandId',
                    ),
                  );
                },
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: muaBranchKeys[1],
            routes: [
              GoRoute(
                path: AppRoutes.muaCalendar,
                builder: (context, state) {
                  final caps =
                      ref.read(userCapabilitiesProvider).asData?.value ??
                      UserCapabilities.guest;
                  final matching = caps.brandMemberships.where(
                    (m) => !m.isBeautyCenter,
                  );
                  final brandId = matching.isNotEmpty
                      ? matching.first.brandId
                      : (caps.brandMemberships.isNotEmpty
                            ? caps.brandMemberships.first.brandId
                            : '');
                  if (brandId.isEmpty) {
                    return TabPlaceholderScreen(
                      title: AppLocalizations.of(context)!.navBusinessCalendar,
                    );
                  }
                  return BusinessCalendarScreen(
                    brandId: brandId,
                    onOpenBooking: (id) => context.push(
                      '${AppRoutes.businessBookings}/$id?brandId=$brandId',
                    ),
                    onQuickAddManualBooking: () => context.push(
                      '${AppRoutes.businessManualBooking}?brandId=$brandId',
                    ),
                    onBlockTime: () => context.push(
                      '${AppRoutes.businessResources}?brandId=$brandId',
                    ),
                  );
                },
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: muaBranchKeys[2],
            routes: [
              GoRoute(
                path: AppRoutes.muaPortfolio,
                builder: (context, state) {
                  final caps =
                      ref.read(userCapabilitiesProvider).asData?.value ??
                      UserCapabilities.guest;
                  final matching = caps.brandMemberships.where(
                    (m) => !m.isBeautyCenter,
                  );
                  final brandId = matching.isNotEmpty
                      ? matching.first.brandId
                      : (caps.brandMemberships.isNotEmpty
                            ? caps.brandMemberships.first.brandId
                            : '');
                  if (brandId.isEmpty) {
                    return TabPlaceholderScreen(
                      title: AppLocalizations.of(context)!.navBusinessPortfolio,
                    );
                  }
                  return PortfolioManageScreen(brandId: brandId);
                },
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: muaBranchKeys[3],
            routes: [
              GoRoute(
                path: AppRoutes.muaCollabs,
                builder: (context, state) {
                  final caps =
                      ref.read(userCapabilitiesProvider).asData?.value ??
                      UserCapabilities.guest;
                  final matching = caps.brandMemberships.where(
                    (m) => !m.isBeautyCenter,
                  );
                  final brandId = matching.isNotEmpty
                      ? matching.first.brandId
                      : (caps.brandMemberships.isNotEmpty
                            ? caps.brandMemberships.first.brandId
                            : '');
                  if (brandId.isEmpty) {
                    return TabPlaceholderScreen(
                      title: AppLocalizations.of(context)!.navBusinessCollabs,
                    );
                  }
                  return BusinessCollabHubScreen(
                    brandId: brandId,
                    onOpenDirectory: () => context.push(
                      '${AppRoutes.businessDirectory}?brandId=$brandId',
                    ),
                    onOpenCastings: () => context.push(
                      '${AppRoutes.businessCastings}?brandId=$brandId',
                    ),
                    onOpenApplications: () => context.push(
                      '${AppRoutes.businessApplications}?brandId=$brandId',
                    ),
                    onOpenSessions: () => context.push(
                      '${AppRoutes.businessSessions}?brandId=$brandId',
                    ),
                    onOpenAppeal: () => context.push('/account/safety/appeals'),
                  );
                },
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: muaBranchKeys[4],
            routes: [
              GoRoute(
                path: AppRoutes.muaMore,
                builder: (context, state) => buildBusinessMore(context, false),
              ),
            ],
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => BusinessShell(
          isBeautyCenter: true,
          navigationShell: navigationShell,
          branchNavigatorKeys: centerBranchKeys,
          onSystemExit: onSystemExit,
        ),
        branches: [
          StatefulShellBranch(
            navigatorKey: centerBranchKeys[0],
            routes: [
              GoRoute(
                path: AppRoutes.centerHome,
                builder: (context, state) {
                  final caps =
                      ref.read(userCapabilitiesProvider).asData?.value ??
                      UserCapabilities.guest;
                  final matching = caps.brandMemberships.where(
                    (m) => m.isBeautyCenter,
                  );
                  final brandId = matching.isNotEmpty
                      ? matching.first.brandId
                      : (caps.brandMemberships.isNotEmpty
                            ? caps.brandMemberships.first.brandId
                            : '');
                  if (brandId.isEmpty) {
                    return TabPlaceholderScreen(
                      title: AppLocalizations.of(context)!.navBusinessOverview,
                    );
                  }
                  return TodayDashboardScreen(
                    brandId: brandId,
                    onAddManualBooking: () => context.push(
                      '${AppRoutes.businessManualBooking}?brandId=$brandId',
                    ),
                    onBlockTime: () => context.push(
                      '${AppRoutes.businessResources}?brandId=$brandId',
                    ),
                    onShareBrandLink: () => context.push(
                      '${AppRoutes.businessShareLink}?brandId=$brandId',
                    ),
                    onOpenBooking: (id) => context.push(
                      '${AppRoutes.businessBookings}/$id?brandId=$brandId',
                    ),
                    onOpenPlan: () => context.push(
                      '${AppRoutes.businessPlan}?brandId=$brandId',
                    ),
                  );
                },
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: centerBranchKeys[1],
            routes: [
              GoRoute(
                path: AppRoutes.centerCalendar,
                builder: (context, state) {
                  final caps =
                      ref.read(userCapabilitiesProvider).asData?.value ??
                      UserCapabilities.guest;
                  final matching = caps.brandMemberships.where(
                    (m) => m.isBeautyCenter,
                  );
                  final brandId = matching.isNotEmpty
                      ? matching.first.brandId
                      : (caps.brandMemberships.isNotEmpty
                            ? caps.brandMemberships.first.brandId
                            : '');
                  if (brandId.isEmpty) {
                    return TabPlaceholderScreen(
                      title: AppLocalizations.of(context)!.navBusinessCalendar,
                    );
                  }
                  return BusinessCalendarScreen(
                    brandId: brandId,
                    onOpenBooking: (id) => context.push(
                      '${AppRoutes.businessBookings}/$id?brandId=$brandId',
                    ),
                    onQuickAddManualBooking: () => context.push(
                      '${AppRoutes.businessManualBooking}?brandId=$brandId',
                    ),
                    onBlockTime: () => context.push(
                      '${AppRoutes.businessResources}?brandId=$brandId',
                    ),
                  );
                },
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: centerBranchKeys[2],
            routes: [
              GoRoute(
                path: AppRoutes.centerBranches,
                builder: (context, state) {
                  final caps =
                      ref.read(userCapabilitiesProvider).asData?.value ??
                      UserCapabilities.guest;
                  final match = caps.brandMemberships.where(
                    (m) => m.isBeautyCenter,
                  );
                  final brandId = match.isNotEmpty ? match.first.brandId : '';
                  if (brandId.isEmpty) {
                    return TabPlaceholderScreen(
                      title: AppLocalizations.of(context)!.navBusinessBranches,
                    );
                  }
                  return BranchesScreen(brandId: brandId);
                },
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: centerBranchKeys[3],
            routes: [
              GoRoute(
                path: AppRoutes.centerCollabs,
                builder: (context, state) {
                  final caps =
                      ref.read(userCapabilitiesProvider).asData?.value ??
                      UserCapabilities.guest;
                  final matching = caps.brandMemberships.where(
                    (m) => m.isBeautyCenter,
                  );
                  final brandId = matching.isNotEmpty
                      ? matching.first.brandId
                      : (caps.brandMemberships.isNotEmpty
                            ? caps.brandMemberships.first.brandId
                            : '');
                  if (brandId.isEmpty) {
                    return TabPlaceholderScreen(
                      title: AppLocalizations.of(context)!.navBusinessCollabs,
                    );
                  }
                  return BusinessCollabHubScreen(
                    brandId: brandId,
                    onOpenDirectory: () => context.push(
                      '${AppRoutes.businessDirectory}?brandId=$brandId',
                    ),
                    onOpenCastings: () => context.push(
                      '${AppRoutes.businessCastings}?brandId=$brandId',
                    ),
                    onOpenApplications: () => context.push(
                      '${AppRoutes.businessApplications}?brandId=$brandId',
                    ),
                    onOpenSessions: () => context.push(
                      '${AppRoutes.businessSessions}?brandId=$brandId',
                    ),
                    onOpenAppeal: () => context.push('/account/safety/appeals'),
                  );
                },
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: centerBranchKeys[4],
            routes: [
              GoRoute(
                path: AppRoutes.centerMore,
                builder: (context, state) => buildBusinessMore(context, true),
              ),
            ],
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => ModelShell(
          navigationShell: navigationShell,
          branchNavigatorKeys: modelBranchKeys,
          onSystemExit: onSystemExit,
        ),
        branches: [
          StatefulShellBranch(
            navigatorKey: modelBranchKeys[0],
            routes: [
              GoRoute(
                path: AppRoutes.modelOpportunities,
                builder: (context, state) => ModelOpportunitiesScreen(
                  onOpenCasting: (id) => context.push('/castings/$id'),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: modelBranchKeys[1],
            routes: [
              GoRoute(
                path: AppRoutes.modelApplications,
                builder: (context, state) => ModelApplicationsScreen(
                  onOpenAgreement: (agId) =>
                      context.push('/collabs/$agId?view=model'),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: modelBranchKeys[2],
            routes: [
              GoRoute(
                path: AppRoutes.modelPortfolio,
                builder: (context, state) => const ModelPortfolioScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: modelBranchKeys[3],
            routes: [
              GoRoute(
                path: AppRoutes.modelCollabs,
                builder: (context, state) => ModelCollaborationsScreen(
                  onOpenAgreement: (agId) =>
                      context.push('${AppRoutes.modelCollabs}/$agId'),
                  onStartVerification: () =>
                      context.push('/model/verification'),
                ),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (context, state) => ModelAgreementDetailScreen(
                      agreementId: state.pathParameters['id'] ?? '',
                      onBack: () => context.canPop()
                          ? context.pop()
                          : context.go(AppRoutes.modelCollabs),
                      onStartVerification: () =>
                          context.push('/model/verification'),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: modelBranchKeys[4],
            routes: [
              GoRoute(
                path: AppRoutes.modelProfile,
                builder: (context, state) => ModelProfileScreen(
                  onOpenOpenCall: () => context.push('/model/open-call'),
                  onStartVerification: () =>
                      context.push('/model/verification'),
                  onOpenAccount: () => context.push(AppRoutes.clientAccount),
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

class _ShareLinkResumeScreen extends ConsumerStatefulWidget {
  const _ShareLinkResumeScreen({
    required this.env,
    required this.kind,
    required this.token,
    required this.onResolved,
  });

  final Env env;
  final String kind;
  final String token;
  final ValueChanged<String> onResolved;

  @override
  ConsumerState<_ShareLinkResumeScreen> createState() =>
      _ShareLinkResumeScreenState();
}

class _ShareLinkResumeScreenState
    extends ConsumerState<_ShareLinkResumeScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(_resolve());
  }

  Future<void> _resolve() async {
    const allowedKinds = {'b', 'l', 'm', 'c'};
    if (!allowedKinds.contains(widget.kind) || widget.token.trim().isEmpty) {
      if (mounted) widget.onResolved('/restricted?reason=notFound');
      return;
    }
    final handler = DeepLinkHandler(
      linkDomain: widget.env.linkDomain,
      client: ref.read(shareLinkClientProvider),
      attributionStore: ref.read(attributionTokenStoreProvider),
    );
    final dest = await handler.handleUri(
      Uri.https(
        widget.env.linkDomain,
        '/${widget.kind}/${widget.token.trim()}',
      ),
    );
    if (!mounted) return;
    widget.onResolved(dest?.location ?? '/restricted?reason=notFound');
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
