import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/form_fields.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/resources/data/resources_repository.dart';
import 'package:beauty/features/resources/domain/resource_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

const _resourceTypes = [
  'PERSON',
  'CHAIR',
  'ROOM',
  'STUDIO',
  'STATION',
  'AGGREGATE',
];

const _blockReasons = ['CLOSED', 'BREAK', 'HOLIDAY', 'OTHER'];

class ResourcesScreen extends ConsumerStatefulWidget {
  const ResourcesScreen({required this.brandId, this.onBack, super.key});

  final String brandId;
  final VoidCallback? onBack;

  @override
  ConsumerState<ResourcesScreen> createState() => _ResourcesScreenState();
}

class _ResourcesScreenState extends ConsumerState<ResourcesScreen> {
  final _uuid = const Uuid();
  AsyncViewStatus _status = AsyncViewStatus.loading;
  ResourcesOverview? _overview;
  List<String> _conflicts = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _status = AsyncViewStatus.loading;
      _conflicts = const [];
    });
    try {
      final data = await ref
          .read(resourcesRepositoryProvider)
          .fetchResources(widget.brandId);
      if (!mounted) return;
      setState(() {
        _overview = data;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  Future<void> _openResourceEditor({
    ResourceItem? existing,
    required Map<String, String> branches,
  }) async {
    if (branches.isEmpty) return;
    final l10n = AppLocalizations.of(context)!;
    final draft = await showDialog<_ResourceDraft>(
      context: context,
      builder: (_) =>
          _ResourceEditorDialog(existing: existing, branches: branches),
    );
    if (draft == null || !mounted) return;
    final res = await ref
        .read(resourcesRepositoryProvider)
        .upsertResource(
          brandId: widget.brandId,
          branchId: draft.branchId,
          resourceId: existing?.id,
          name: draft.name,
          resourceType: draft.resourceType,
          capacityUnits: draft.capacityUnits,
          isActive: draft.isActive,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    if (!res.isSuccess) {
      setState(() => _conflicts = parseResourceConflicts(res.error!));
      return;
    }
    AppToast.show(
      context,
      l10n.resourcesSavedToast,
      tone: AppToastTone.success,
    );
    await _load();
  }

  Future<void> _openTimeBlockEditor(ResourcesOverview overview) async {
    if (overview.branches.isEmpty) return;
    final draft = await showDialog<_TimeBlockDraft>(
      context: context,
      builder: (_) => _TimeBlockDialog(
        branches: overview.branches,
        resources: overview.resources,
      ),
    );
    if (draft == null || !mounted) return;
    final res = await ref
        .read(resourcesRepositoryProvider)
        .upsertTimeBlock(
          brandId: widget.brandId,
          branchId: draft.branchId,
          resourceId: draft.resourceId,
          startAt: draft.startAt,
          endAt: draft.endAt,
          reasonCode: draft.reasonCode,
          note: draft.note,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    if (!res.isSuccess) {
      setState(() => _conflicts = parseResourceConflicts(res.error!));
      return;
    }
    await _load();
  }

  Future<void> _removeBlock(TimeBlockItem block) async {
    final res = await ref
        .read(resourcesRepositoryProvider)
        .removeTimeBlock(
          brandId: widget.brandId,
          branchId: block.branchId,
          timeBlockId: block.id,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    if (res.isSuccess) await _load();
  }

  String _resourceLabel(ResourcesOverview overview, String? resourceId) {
    if (resourceId == null) {
      return AppLocalizations.of(context)!.timeBlocksBranchWide;
    }
    for (final item in overview.resources) {
      if (item.id == resourceId) return item.name;
    }
    return resourceId;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    return Scaffold(
      appBar: AppTopBar(
        title: l10n.resourcesTitle,
        backLabel: widget.onBack == null ? null : l10n.designBack,
        onBack: widget.onBack,
      ),
      body: SafeArea(
        top: false,
        child: AsyncStateView<ResourcesOverview>(
          status: _status,
          data: _overview,
          onRetry: _load,
          dataBuilder: (context, overview) => ListView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            children: [
              Text(
                l10n.resourcesDescription,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: colors.onSurfaceVariant),
              ),
              if (_conflicts.isNotEmpty) ...[
                const SizedBox(height: BeautySpacing.space12),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.dangerContainer,
                    borderRadius: BeautyRadii.md,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(BeautySpacing.space12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n.resourcesConflictBanner,
                          style: TextStyle(color: colors.danger),
                        ),
                        for (final c in _conflicts) Text('• $c'),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: BeautySpacing.space16),
              AppButton(
                label: l10n.resourcesAddCta,
                variant: AppButtonVariant.outline,
                onPressed: overview.branches.isEmpty
                    ? null
                    : () => _openResourceEditor(branches: overview.branches),
              ),
              const SizedBox(height: BeautySpacing.space12),
              for (final item in overview.resources) ...[
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        item.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        '${item.resourceType} · ${l10n.resourcesCapacityLabel}: ${item.capacityUnits}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: BeautySpacing.space8),
                      AppButton(
                        label: l10n.resourcesCapacityLabel,
                        variant: AppButtonVariant.outline,
                        onPressed: () => _openResourceEditor(
                          existing: item,
                          branches: overview.branches,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: BeautySpacing.space12),
              ],
              const SizedBox(height: BeautySpacing.space16),
              Text(
                l10n.timeBlocksSection,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: BeautySpacing.space8),
              AppButton(
                label: l10n.timeBlocksAddCta,
                variant: AppButtonVariant.outline,
                onPressed: overview.branches.isEmpty
                    ? null
                    : () => _openTimeBlockEditor(overview),
              ),
              const SizedBox(height: BeautySpacing.space12),
              for (final block in overview.timeBlocks) ...[
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _resourceLabel(overview, block.resourceId),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      Text('${block.reasonCode} · ${block.note ?? ''}'),
                      const SizedBox(height: BeautySpacing.space8),
                      AppButton(
                        label: l10n.timeBlocksRemoveCta,
                        variant: AppButtonVariant.ghost,
                        onPressed: () => _removeBlock(block),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: BeautySpacing.space12),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ResourceDraft {
  const _ResourceDraft({
    required this.branchId,
    required this.name,
    required this.resourceType,
    required this.capacityUnits,
    required this.isActive,
  });

  final String branchId;
  final String name;
  final String resourceType;
  final int capacityUnits;
  final bool isActive;
}

class _ResourceEditorDialog extends StatefulWidget {
  const _ResourceEditorDialog({this.existing, required this.branches});

  final ResourceItem? existing;
  final Map<String, String> branches;

  @override
  State<_ResourceEditorDialog> createState() => _ResourceEditorDialogState();
}

class _ResourceEditorDialogState extends State<_ResourceEditorDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _capacityCtrl;
  late String _branchId;
  late String _resourceType;
  late bool _isActive;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _capacityCtrl = TextEditingController(
      text: '${widget.existing?.capacityUnits ?? 1}',
    );
    _branchId = widget.existing?.branchId ?? widget.branches.keys.first;
    _resourceType = widget.existing?.resourceType ?? 'CHAIR';
    _isActive = widget.existing?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _capacityCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    final cap = int.tryParse(_capacityCtrl.text.trim());
    if (name.isEmpty || cap == null || cap < 1) return;
    Navigator.of(context).pop(
      _ResourceDraft(
        branchId: _branchId,
        name: name,
        resourceType: _resourceType,
        capacityUnits: cap,
        isActive: _isActive,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(widget.existing?.name ?? l10n.resourcesAddCta),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTextField(label: l10n.resourcesNameLabel, controller: _nameCtrl),
            const SizedBox(height: BeautySpacing.space12),
            AppTextField(
              label: l10n.resourcesCapacityLabel,
              controller: _capacityCtrl,
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: BeautySpacing.space12),
            DropdownButtonFormField<String>(
              initialValue: _resourceType,
              items: _resourceTypes
                  .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _resourceType = v);
              },
            ),
            const SizedBox(height: BeautySpacing.space8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _isActive,
              title: Text(l10n.catalogActiveLabel),
              onChanged: (v) => setState(() => _isActive = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.designCancel),
        ),
        TextButton(onPressed: _submit, child: Text(l10n.designSave)),
      ],
    );
  }
}

class _TimeBlockDraft {
  const _TimeBlockDraft({
    required this.branchId,
    this.resourceId,
    required this.startAt,
    required this.endAt,
    required this.reasonCode,
    this.note,
  });

  final String branchId;
  final String? resourceId;
  final DateTime startAt;
  final DateTime endAt;
  final String reasonCode;
  final String? note;
}

class _TimeBlockDialog extends StatefulWidget {
  const _TimeBlockDialog({required this.branches, required this.resources});

  final Map<String, String> branches;
  final List<ResourceItem> resources;

  @override
  State<_TimeBlockDialog> createState() => _TimeBlockDialogState();
}

class _TimeBlockDialogState extends State<_TimeBlockDialog> {
  final _noteCtrl = TextEditingController();
  late String _branchId;
  String? _resourceId;
  String _reasonCode = 'CLOSED';
  DateTime _startAt = DateTime.now().add(const Duration(days: 1));
  DateTime _endAt = DateTime.now().add(const Duration(days: 1, hours: 2));

  @override
  void initState() {
    super.initState();
    _branchId = widget.branches.keys.first;
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate(bool isStart) async {
    final initial = isStart ? _startAt : _endAt;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2025),
      lastDate: DateTime(2035),
    );
    if (picked == null || !mounted) return;
    setState(() {
      final updated = DateTime(
        picked.year,
        picked.month,
        picked.day,
        initial.hour,
        initial.minute,
      );
      if (isStart) {
        _startAt = updated;
        if (!_endAt.isAfter(_startAt)) {
          _endAt = _startAt.add(const Duration(hours: 2));
        }
      } else {
        _endAt = updated;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final branchResources = widget.resources
        .where((r) => r.branchId == _branchId)
        .toList();
    return AlertDialog(
      title: Text(l10n.timeBlocksAddCta),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String?>(
              initialValue: _resourceId,
              items: [
                DropdownMenuItem<String?>(
                  value: null,
                  child: Text(l10n.timeBlocksBranchWide),
                ),
                for (final r in branchResources)
                  DropdownMenuItem<String?>(value: r.id, child: Text(r.name)),
              ],
              onChanged: (v) => setState(() => _resourceId = v),
            ),
            const SizedBox(height: BeautySpacing.space12),
            DropdownButtonFormField<String>(
              initialValue: _reasonCode,
              items: _blockReasons
                  .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _reasonCode = v);
              },
            ),
            const SizedBox(height: BeautySpacing.space12),
            OutlinedButton(
              onPressed: () => _pickDate(true),
              child: Text(
                '${_startAt.year}-${_startAt.month.toString().padLeft(2, '0')}-${_startAt.day.toString().padLeft(2, '0')}',
              ),
            ),
            const SizedBox(height: BeautySpacing.space8),
            OutlinedButton(
              onPressed: () => _pickDate(false),
              child: Text(
                '${_endAt.year}-${_endAt.month.toString().padLeft(2, '0')}-${_endAt.day.toString().padLeft(2, '0')}',
              ),
            ),
            const SizedBox(height: BeautySpacing.space12),
            AppTextField(label: l10n.timeBlocksSection, controller: _noteCtrl),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.designCancel),
        ),
        TextButton(
          onPressed: () {
            if (!_endAt.isAfter(_startAt)) return;
            Navigator.of(context).pop(
              _TimeBlockDraft(
                branchId: _branchId,
                resourceId: _resourceId,
                startAt: _startAt,
                endAt: _endAt,
                reasonCode: _reasonCode,
                note: _noteCtrl.text.trim().isEmpty
                    ? null
                    : _noteCtrl.text.trim(),
              ),
            );
          },
          child: Text(l10n.designSave),
        ),
      ],
    );
  }
}
