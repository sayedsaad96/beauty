import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_icon.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/branch_selector.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/decorations.dart';
import 'package:beauty/design_system/components/form_fields.dart';
import 'package:beauty/design_system/components/formatted_text.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/components/overlays.dart';
import 'package:beauty/design_system/components/selection_controls.dart';
import 'package:beauty/design_system/components/status_pills.dart';
import 'package:beauty/design_system/components/stepper_bars.dart';
import 'package:beauty/design_system/components/sticky_action_bar.dart';
import 'package:beauty/design_system/components/trust_badge.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

enum CatalogSection {
  actions,
  fields,
  selections,
  statuses,
  cards,
  navigation,
  feedback,
  booking,
  details;

  String label(AppLocalizations l10n) => switch (this) {
    actions => l10n.designActions,
    fields => l10n.designFields,
    selections => l10n.designSelections,
    statuses => l10n.designStatuses,
    cards => l10n.designCards,
    navigation => l10n.designNavigation,
    feedback => l10n.designFeedback,
    booking => l10n.designBooking,
    details => l10n.designDetails,
  };
}

class CatalogScreen extends StatelessWidget {
  const CatalogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppTopBar(title: l10n.designCatalog, backLabel: l10n.designBack),
      body: ListView.separated(
        padding: const EdgeInsets.all(BeautySpacing.gutter),
        itemCount: CatalogSection.values.length,
        separatorBuilder: (_, _) =>
            const SizedBox(height: BeautySpacing.space32),
        itemBuilder: (context, index) =>
            CatalogSectionView(CatalogSection.values[index]),
      ),
    );
  }
}

class CatalogSectionView extends StatefulWidget {
  const CatalogSectionView(this.section, {super.key});
  final CatalogSection section;
  @override
  State<CatalogSectionView> createState() => _CatalogSectionViewState();
}

class _CatalogSectionViewState extends State<CatalogSectionView> {
  bool _checked = false;
  bool _notifications = true;
  bool _filter = false;
  bool _choice = true;
  bool _date = true;
  bool _time = false;
  int _tab = 0;
  int _destination = 0;
  int _step = 0;
  String? _branch = 'cairo';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final List<Widget> samples = switch (widget.section) {
      CatalogSection.actions => _actions(l10n),
      CatalogSection.fields => _fields(l10n),
      CatalogSection.selections => _selections(l10n),
      CatalogSection.statuses => _statuses(),
      CatalogSection.cards => _cards(l10n),
      CatalogSection.navigation => _navigation(l10n),
      CatalogSection.feedback => _feedback(l10n),
      CatalogSection.booking => _booking(l10n),
      CatalogSection.details => _details(),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            widget.section.label(l10n),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: BeautySpacing.space12),
        for (final widget in samples)
          Padding(
            padding: const EdgeInsets.only(bottom: BeautySpacing.space12),
            child: widget,
          ),
      ],
    );
  }

  List<Widget> _actions(AppLocalizations l10n) => [
    Wrap(
      spacing: BeautySpacing.space8,
      runSpacing: BeautySpacing.space8,
      children: [
        for (final (label, variant) in [
          (l10n.designSave, AppButtonVariant.primary),
          (l10n.designSelectionAll, AppButtonVariant.secondary),
          (l10n.designDemoMore, AppButtonVariant.outline),
          (l10n.designDetails, AppButtonVariant.nude),
          (l10n.designDemoDelete, AppButtonVariant.destructive),
          (l10n.designCancel, AppButtonVariant.ghost),
        ])
          AppButton(
            label: label,
            variant: variant,
            onPressed: () => AppToast.show(context, l10n.designDemoSaved),
          ),
        AppButton(label: l10n.designUnavailable, size: AppButtonSize.sm),
        AppButton(
          label: l10n.designSave,
          size: AppButtonSize.sm,
          loading: true,
        ),
        AppIconButton(
          semanticLabel: l10n.designNotifications,
          icon: const AppIcon(AppIconName.bell),
          onPressed: () => AppToast.show(context, l10n.designNotifications),
        ),
      ],
    ),
  ];

  Map<String, String> _branches(AppLocalizations l10n) => {
    'cairo': l10n.designBranchCairo,
    'giza': l10n.designBranchGiza,
  };

  List<Widget> _fields(AppLocalizations l10n) => [
    AppTextField(
      label: l10n.designName,
      helperText: l10n.designDemoDescription,
    ),
    AppTextArea(label: l10n.designNotes, errorText: l10n.designRequired),
    AppSelect<String>(
      label: l10n.designBranch,
      options: _branches(l10n),
      value: _branch,
      onChanged: (value) => setState(() => _branch = value),
    ),
    AppCheckbox(
      label: l10n.designDemoConfirm,
      value: _checked,
      onChanged: (value) => setState(() => _checked = value ?? false),
    ),
    AppSwitch(
      label: l10n.designNotifications,
      value: _notifications,
      onChanged: (value) => setState(() => _notifications = value),
    ),
    PhoneField(label: l10n.designPhone),
    OtpField(label: l10n.designOtp),
    AppTextField(label: l10n.designUnavailable, enabled: false),
  ];

  List<Widget> _selections(AppLocalizations l10n) => [
    Wrap(
      spacing: BeautySpacing.space8,
      runSpacing: BeautySpacing.space8,
      children: [
        AppFilterChip(
          label: l10n.designSelectionAll,
          selected: _filter,
          onPressed: () => setState(() => _filter = !_filter),
        ),
        AppFilterChip(label: l10n.designUnavailable),
      ],
    ),
    ChoiceTile(
      label: l10n.designBranchCairo,
      subtitle: l10n.designDemoDescription,
      selected: _choice,
      onPressed: () => setState(() => _choice = !_choice),
    ),
    SegmentedTabs<int>(
      options: {0: l10n.designBranchCairo, 1: l10n.designBranchGiza},
      value: _tab,
      onChanged: (value) => setState(() => _tab = value),
    ),
    Wrap(
      spacing: BeautySpacing.space8,
      runSpacing: BeautySpacing.space8,
      children: [
        DatePill(
          label: l10n.designDate,
          subtitle: '٦',
          selected: _date,
          onPressed: () => setState(() => _date = !_date),
        ),
        TimeSlotChip(
          label: '١٠:٣٠',
          selected: _time,
          onPressed: () => setState(() => _time = !_time),
        ),
        const TimeSlotChip(label: '١١:٠٠', available: false),
      ],
    ),
  ];

  List<Widget> _statuses() => [
    const Wrap(
      spacing: BeautySpacing.space8,
      runSpacing: BeautySpacing.space8,
      children: [
        BookingStatusPill(status: BookingStatus.confirmed),
        DepositStatusPill(status: DepositStatus.markedSent),
        AgreementStatusPill(status: AgreementStatus.draft),
        SessionStatusPill(status: SessionStatus.scheduled),
        FulfillmentStatusPill(status: FulfillmentStatus.fulfilled),
        PaymentStatusPill(status: PaymentStatus.refunded),
        DeliverableStatusPill(status: DeliverableStatus.disputed),
        DisputeStatusPill(status: DisputeStatus.underReview),
        CastingStatusPill(status: CastingStatus.published, filled: true),
        ApplicationStatusPill(status: ApplicationStatus.accepted),
        EligibilityPill(status: ModelEligibilityState.eligible),
        GrantStatusPill(status: GrantStatus.expired),
        OriginChip(status: BookingOrigin.brandShareLink),
        RelationshipChip(status: CustomerRelationship.returning),
        BookingStatusPill(status: null),
      ],
    ),
    Wrap(
      spacing: BeautySpacing.space8,
      runSpacing: BeautySpacing.space8,
      children: [
        for (final variant in TrustBadgeVariant.values)
          TrustBadge(variant: variant),
      ],
    ),
  ];

  List<Widget> _cards(AppLocalizations l10n) => [
    AppCard(child: Text(l10n.designDemoDescription)),
    HeroCard(title: l10n.designDemoTitle, subtitle: l10n.designDemoDescription),
    ConversionCard(
      title: l10n.designDemoLook,
      service: l10n.designDemoService,
      onPressed: _showDetails,
    ),
    BrandCard(title: l10n.appTitle, subtitle: l10n.designBranchCairo),
    Align(
      alignment: AlignmentDirectional.centerStart,
      child: SizedBox(
        width: 204,
        child: LookTile(title: l10n.designDemoLook, aspectRatio: 1.25),
      ),
    ),
    StatTile(label: l10n.designBookings, value: '٢٤'),
    QuickActionTile(
      label: l10n.designDemoConfirm,
      icon: LucideIcons.calendar,
      onPressed: _showDetails,
    ),
  ];

  void _showDetails() {
    final l10n = AppLocalizations.of(context)!;
    AppBottomSheet.show<void>(
      context,
      title: l10n.designDemoTitle,
      subtitle: l10n.designDemoDescription,
      child: const MoneyText(125000),
    );
  }

  List<Widget> _navigation(AppLocalizations l10n) => [
    SizedBox(
      height: 380,
      child: BottomNavShell(
        topBar: AppTopBar(
          title: l10n.designDemoTitle,
          backLabel: l10n.designBack,
          onBack: () => AppToast.show(context, l10n.designBack),
        ),
        items: [
          AppNavigationItem(label: l10n.designHome, icon: LucideIcons.house),
          AppNavigationItem(
            label: l10n.designExplore,
            icon: LucideIcons.search,
          ),
          AppNavigationItem(
            label: l10n.designBookings,
            icon: LucideIcons.calendar,
          ),
          AppNavigationItem(
            label: l10n.designSaved,
            icon: LucideIcons.bookmark,
          ),
          AppNavigationItem(label: l10n.designProfile, icon: LucideIcons.user),
        ],
        selectedIndex: _destination,
        onChanged: (value) => setState(() => _destination = value),
        body: const Center(child: Wordmark()),
      ),
    ),
    Wrap(
      spacing: BeautySpacing.space8,
      runSpacing: BeautySpacing.space8,
      children: [
        AppButton(label: l10n.designDemoSheet, onPressed: _showDetails),
        AppButton(
          label: l10n.designDemoConfirm,
          variant: AppButtonVariant.outline,
          onPressed: () {
            ConfirmDialog.show(
              context,
              title: l10n.designDemoConfirm,
              message: l10n.designDemoDescription,
              confirmLabel: l10n.designSave,
              cancelLabel: l10n.designCancel,
              reasonLabel: l10n.designReason,
            );
          },
        ),
        AppButton(
          label: l10n.designDemoLightbox,
          variant: AppButtonVariant.nude,
          onPressed: () {
            Lightbox.show(
              context,
              description: l10n.designDemoLook,
              closeLabel: l10n.designClose,
              content: const ArchImage(width: 180, height: 200),
            );
          },
        ),
      ],
    ),
  ];

  List<Widget> _feedback(AppLocalizations l10n) => [
    for (final status in AsyncViewStatus.values)
      AppCard(
        child: AsyncStateView<String>(
          status: status,
          data: l10n.designDemoDescription,
          dataBuilder: (_, data) => Text(data),
          onRetry: () => AppToast.show(context, l10n.designRetry),
          onSignIn: () => AppToast.show(context, l10n.designSignIn),
        ),
      ),
    const RestrictedView(variant: RestrictedVariant.notAllowed),
    RestrictedView(
      variant: RestrictedVariant.signIn,
      onSignIn: () => AppToast.show(context, l10n.designSignIn),
    ),
    for (final tone in AppToastTone.values)
      AppToast(
        tone: tone,
        message: switch (tone) {
          AppToastTone.success => l10n.designDemoSaved,
          AppToastTone.warning => l10n.designOffline,
          AppToastTone.danger => l10n.designError,
          AppToastTone.neutral => l10n.designDetails,
        },
      ),
  ];

  List<Widget> _booking(AppLocalizations l10n) => [
    StepperBars(
      labels: [l10n.designBranch, l10n.designTime, l10n.designDemoConfirm],
      currentStep: _step,
    ),
    BranchSelector<String>(
      label: l10n.designBranch,
      options: _branches(l10n),
      value: _branch,
      onChanged: (value) => setState(() => _branch = value),
    ),
    StickyActionBar(
      price: const MoneyText(125000),
      label: l10n.designDemoConfirm,
      onPressed: () => setState(() => _step = (_step + 1) % 3),
    ),
  ];

  List<Widget> _details() => [
    const Wordmark(size: WordmarkSize.sm),
    const Wordmark(),
    const Wordmark(size: WordmarkSize.lg, foil: true),
    const Sparkle(),
    const HairlineGold(),
    const Ornament(),
    const Align(
      alignment: AlignmentDirectional.centerStart,
      child: ArchImage(width: 88, height: 100),
    ),
    const MoneyText(125000),
    DateTimeText(DateTime.utc(2026, 12, 6, 9)),
    const PhoneText('+201012345678'),
    const PhoneText('+201012345678', masked: true),
    const Wrap(
      spacing: BeautySpacing.space8,
      children: [
        AppIcon(AppIconName.back),
        AppIcon(AppIconName.forward),
        AppIcon(AppIconName.chevron),
      ],
    ),
    ColoredBox(
      color: BeautyTokens.of(context).plumDeep,
      child: AppTopBar(
        transparent: true,
        title: AppLocalizations.of(context)!.designDemoLook,
      ),
    ),
  ];
}
