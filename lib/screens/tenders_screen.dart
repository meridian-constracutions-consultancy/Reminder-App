import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/tender_item.dart';
import '../state/app_controller.dart';
import '../theme/meridian_theme.dart';
import '../widgets/blueprint_graphics.dart';
import '../widgets/tender_card.dart';
import '../widgets/tender_detail_view.dart';

class TendersScreen extends StatelessWidget {
  final AppController controller;
  final VoidCallback onAddTender;
  final void Function(TenderItem item) onEditTender;

  const TendersScreen({
    super.key,
    required this.controller,
    required this.onAddTender,
    required this.onEditTender,
  });

  Future<void> _confirmDelete(BuildContext context, TenderItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Reminder?'),
        content: Text(
          'Remove "${item.title}" and cancel all its scheduled notifications?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: MeridianColors.crimsonAlert,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await controller.deleteTender(item.id);
    }
  }

  Future<void> _confirmDeleteAll(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Remove All Reminders?'),
        content: Text(
          'Delete all ${controller.visibleItems.length} reminder(s) and cancel all scheduled notifications?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: MeridianColors.crimsonAlert,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remove All'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await controller.clearAllReminders();
    }
  }

  void _openReminderDetails(BuildContext context, TenderItem item) {
    final isWide = MediaQuery.sizeOf(context).width >= 760;
    if (isWide) {
      showDialog<void>(
        context: context,
        builder: (dialogCtx) => Dialog(
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680, maxHeight: 780),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(dialogCtx).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ),
                  TenderDetailView(
                    item: item,
                    canEdit: controller.canEditItem(item),
                    canDelete: controller.canDeleteTenderItem(item),
                    canMarkComplete: controller.canMarkCompleteItem(item),
                    onEdit: () {
                      Navigator.of(dialogCtx).pop();
                      onEditTender(item);
                    },
                    onToggleComplete: () {
                      controller.toggleCompleted(item);
                      Navigator.of(dialogCtx).pop();
                    },
                    onDelete: () async {
                      Navigator.of(dialogCtx).pop();
                      await _confirmDelete(context, item);
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: MeridianColors.paperCanvas,
          appBar: AppBar(
            title: const Text('Reminder Details'),
          ),
          body: BlueprintBackdrop(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: TenderDetailView(
                item: item,
                canEdit: controller.canEditItem(item),
                canDelete: controller.canDeleteTenderItem(item),
                canMarkComplete: controller.canMarkCompleteItem(item),
                onEdit: () {
                  Navigator.of(context).pop();
                  onEditTender(item);
                },
                onToggleComplete: () {
                  controller.toggleCompleted(item);
                  Navigator.of(context).pop();
                },
                onDelete: () async {
                  Navigator.of(context).pop();
                  await _confirmDelete(context, item);
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showReminderActionChooser(
    BuildContext context,
    TenderItem item,
  ) async {
    final canEdit = controller.canEditItem(item);
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: MeridianColors.panelTint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        item.category.icon,
                        size: 18,
                        color: MeridianColors.navyDeep,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: MeridianColors.inkPrimary,
                            ),
                          ),
                          Text(
                            item.displayCategoryLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: MeridianColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(dialogCtx).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(dialogCtx).pop();
                    _openReminderDetails(context, item);
                  },
                  icon: const Icon(Icons.visibility_outlined, size: 18),
                  label: const Text('View'),
                ),
                if (canEdit) ...[
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(dialogCtx).pop();
                      onEditTender(item);
                    },
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Edit'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryDropdown() {
    return _CategoryDurationDropdown(controller: controller);
  }

  @override
  Widget build(BuildContext context) {
    final items = controller.filteredItems;
    final hasActiveFilter =
        controller.categoryFilter != null ||
        controller.listFilter != TenderListFilter.all ||
        controller.searchQuery.trim().isNotEmpty;

    return SafeArea(
      top: false,
      left: true,
      right: true,
      bottom: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompactHeader = constraints.maxWidth < 560;
          final showRemoveAll =
              controller.canClearAll && controller.visibleItems.isNotEmpty;

          final searchField = TextField(
            onChanged: controller.setSearchQuery,
            decoration: const InputDecoration(
              hintText:
                  'Search reminder name, category, location, tender ID...',
              prefixIcon: Icon(Icons.search_rounded, size: 20),
            ),
          );

          final removeAllButton = OutlinedButton.icon(
            onPressed: () => _confirmDeleteAll(context),
            style: OutlinedButton.styleFrom(
              foregroundColor: MeridianColors.crimsonAlert,
              side: BorderSide(
                color: MeridianColors.crimsonAlert.withOpacity(0.5),
              ),
            ),
            icon: const Icon(Icons.delete_sweep_outlined, size: 19),
            label: const Text('Remove All'),
          );

        final listColumn = Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (isCompactHeader) ...[
                    Row(
                      children: [
                        Expanded(flex: 3, child: searchField),
                        const SizedBox(width: 8),
                        Expanded(flex: 2, child: _buildCategoryDropdown()),
                      ],
                    ),
                    if (showRemoveAll) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: removeAllButton,
                      ),
                    ],
                  ] else
                    Row(
                      children: [
                        Expanded(child: searchField),
                        const SizedBox(width: 10),
                        SizedBox(width: 245, child: _buildCategoryDropdown()),
                        if (showRemoveAll) ...[
                          const SizedBox(width: 8),
                          removeAllButton,
                        ],
                      ],
                    ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child: hasActiveFilter
                        ? Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: _ActiveFilterStrip(
                              controller: controller,
                              resultCount: items.length,
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                child: items.isEmpty
                    ? Padding(
                        key: ValueKey(
                          'empty_${controller.categoryFilter?.name}_${controller.listFilter.name}',
                        ),
                        padding: const EdgeInsets.all(20),
                        child: DraftingEmptyState(
                          title: 'No Matching Reminders',
                          subtitle:
                              'Adjust your search or category/duration filter, or add a new reminder.',
                          action: ElevatedButton.icon(
                            onPressed: onAddTender,
                            icon: const Icon(Icons.add_rounded),
                            label: const Text('ADD NEW REMINDER'),
                          ),
                        ),
                      )
                    : ListView.builder(
                        key: ValueKey(
                          'list_${controller.categoryFilter?.name}_${controller.listFilter.name}_${items.length}',
                        ),
                        padding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
                        itemCount: items.length,
                        itemBuilder: (context, idx) {
                          final item = items[idx];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: AnimatedReveal(
                              index: idx,
                              child: TenderCard(
                                item: item,
                                selected: false,
                                canEdit: controller.canEditItem(item),
                                onTap: () {
                                  controller.selectTender(item.id);
                                  _showReminderActionChooser(context, item);
                                },
                                onOpenAction: () {
                                  controller.selectTender(item.id);
                                  _showReminderActionChooser(context, item);
                                },
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ),
          ],
        );

        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MeridianBreakpoints.maxContentWidth(constraints.maxWidth),
            ),
            child: listColumn,
          ),
        );
        },
      ),
    );
  }
}

class _ActiveFilterStrip extends StatelessWidget {
  final AppController controller;
  final int resultCount;

  const _ActiveFilterStrip({
    required this.controller,
    required this.resultCount,
  });

  @override
  Widget build(BuildContext context) {
    final category = controller.categoryFilter;
    final duration = controller.listFilter;
    final hasDuration = duration != TenderListFilter.all;
    final hasCategory = category != null;
    final hasSearch = controller.searchQuery.trim().isNotEmpty;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [MeridianColors.brassSoftBg, MeridianColors.panelTint],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: MeridianColors.brassBorder),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Icon(
            hasDuration ? Icons.schedule_rounded : Icons.filter_alt_rounded,
            size: 15,
            color: MeridianColors.brass,
          ),
          Text(
            '$resultCount matching reminder(s)',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: MeridianColors.navyDeep,
            ),
          ),
          if (hasCategory)
            _StatusBadgePill(
              label: category.label,
              color: MeridianColors.brass,
            ),
          if (hasDuration)
            _StatusBadgePill(
              label: duration.label,
              color: _durationColor(duration),
            ),
          if (hasSearch)
            const _StatusBadgePill(
              label: 'Search active',
              color: MeridianColors.cyanBlueprint,
            ),
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () {
              controller.applyCategoryAndDurationFilter(
                category: null,
                listFilter: TenderListFilter.all,
              );
            },
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.restart_alt_rounded,
                    size: 14,
                    color: MeridianColors.navyMid,
                  ),
                  SizedBox(width: 3),
                  Text(
                    'Reset filter',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: MeridianColors.navyMid,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadgePill extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusBadgePill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.32)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

Color _durationColor(TenderListFilter filter) {
  return switch (filter) {
    TenderListFilter.under2Hours ||
    TenderListFilter.overdue => MeridianColors.crimsonAlert,
    TenderListFilter.under8Hours ||
    TenderListFilter.tomorrow => MeridianColors.amberTomorrow,
    TenderListFilter.under24Hours => MeridianColors.cyanBlueprint,
    TenderListFilter.urgent => MeridianColors.brass,
    TenderListFilter.within7Days => MeridianColors.tealIntermediate,
    TenderListFilter.completed => MeridianColors.emeraldOk,
    TenderListFilter.all => MeridianColors.navyDeep,
  };
}

IconData _durationIcon(TenderListFilter filter) {
  return switch (filter) {
    TenderListFilter.under2Hours => Icons.bolt_rounded,
    TenderListFilter.under8Hours => Icons.timelapse_rounded,
    TenderListFilter.under24Hours => Icons.today_rounded,
    TenderListFilter.urgent => Icons.upcoming_rounded,
    TenderListFilter.within7Days => Icons.date_range_rounded,
    TenderListFilter.tomorrow => Icons.wb_sunny_outlined,
    TenderListFilter.overdue => Icons.warning_amber_rounded,
    TenderListFilter.completed => Icons.check_circle_outline_rounded,
    TenderListFilter.all => Icons.all_inclusive_rounded,
  };
}

class _CategoryDurationDropdown extends StatefulWidget {
  final AppController controller;

  const _CategoryDurationDropdown({required this.controller});

  @override
  State<_CategoryDurationDropdown> createState() =>
      _CategoryDurationDropdownState();
}

class _CategoryDurationDropdownState extends State<_CategoryDurationDropdown>
    with SingleTickerProviderStateMixin {
  OverlayEntry? _overlayEntry;
  final ScrollController _menuScrollCtrl = ScrollController();
  late final AnimationController _animCtrl;
  late final Animation<double> _fadeAnim;
  late final Animation<double> _scaleAnim;
  bool _isHovered = false;
  bool _isOpen = false;

  static const List<TenderListFilter> _durationFilters = [
    TenderListFilter.under2Hours,
    TenderListFilter.under8Hours,
    TenderListFilter.under24Hours,
    TenderListFilter.urgent,
    TenderListFilter.within7Days,
    TenderListFilter.tomorrow,
    TenderListFilter.overdue,
    TenderListFilter.completed,
  ];

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 210),
      reverseDuration: const Duration(milliseconds: 160),
    );
    _fadeAnim = CurvedAnimation(
      parent: _animCtrl,
      curve: Curves.easeOutCubic,
    );
    _scaleAnim = Tween<double>(begin: 0.95, end: 1.0).animate(
      CurvedAnimation(
        parent: _animCtrl,
        curve: Curves.easeOutBack,
      ),
    );
  }

  @override
  void deactivate() {
    _removeOverlayImmediate();
    super.deactivate();
  }

  @override
  void dispose() {
    _removeOverlayImmediate();
    _menuScrollCtrl.dispose();
    _animCtrl.dispose();
    super.dispose();
  }

  void _removeOverlayImmediate() {
    _overlayEntry?.remove();
    _overlayEntry = null;
    _isOpen = false;
  }

  Future<void> _closeMenu() async {
    if (!_isOpen || _overlayEntry == null) return;
    if (mounted) {
      setState(() => _isOpen = false);
    } else {
      _isOpen = false;
    }
    try {
      await _animCtrl.reverse();
    } catch (_) {
      // Safe fallback when widget unmounts mid-animation.
    }
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  void _toggleMenu() {
    if (_isOpen) {
      _closeMenu();
    } else {
      _openMenu();
    }
  }

  void _openMenu() {
    if (_overlayEntry != null) return;
    final box = context.findRenderObject() as RenderBox?;
    final overlay = Overlay.maybeOf(context);
    if (box == null || overlay == null) return;

    final triggerSize = box.size;
    final triggerPos = box.localToGlobal(Offset.zero);
    final screenSize = MediaQuery.sizeOf(context);

    final menuWidth = math.min(
      math.max(triggerSize.width, 384.0),
      screenSize.width - 24.0,
    );
    final double left = (triggerPos.dx + triggerSize.width - menuWidth)
        .clamp(12.0, math.max(12.0, screenSize.width - menuWidth - 12.0))
        .toDouble();
    final top = triggerPos.dy + triggerSize.height + 8.0;
    final maxHeight = math.max(
      180.0,
      math.min(500.0, screenSize.height - top - 16.0),
    );

    _overlayEntry = OverlayEntry(
      builder: (overlayContext) {
        final controller = widget.controller;
        final now = DateTime.now();
        final allItems = controller.visibleItems;
        final activeTotal = allItems
            .where((e) => e.status == TenderStatus.active)
            .length;
        final isDefault =
            controller.categoryFilter == null &&
            controller.listFilter == TenderListFilter.all;

        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _closeMenu,
              ),
            ),
            Positioned(
              left: left,
              top: top,
              width: menuWidth,
              child: FadeTransition(
                opacity: _fadeAnim,
                child: ScaleTransition(
                  scale: _scaleAnim,
                  alignment: Alignment.topRight,
                  child: Material(
                    color: Colors.transparent,
                    child: Container(
                      constraints: BoxConstraints(maxHeight: maxHeight),
                      decoration: BoxDecoration(
                        color: MeridianColors.cardWhite,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: MeridianColors.borderAccent.withOpacity(0.75),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: MeridianColors.navyDeep.withOpacity(0.14),
                            blurRadius: 28,
                            offset: const Offset(0, 14),
                          ),
                          BoxShadow(
                            color: MeridianColors.brass.withOpacity(0.08),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.fromLTRB(
                                14,
                                12,
                                14,
                                10,
                              ),
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    MeridianColors.panelTint,
                                    MeridianColors.frostedWhite,
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                border: Border(
                                  bottom: BorderSide(
                                    color: MeridianColors.borderSubtle,
                                  ),
                                ),
                              ),
                              child: _DropdownOptionRow(
                                icon: Icons.tune_rounded,
                                accentColor: MeridianColors.navyDeep,
                                label: 'All Categories',
                                count: activeTotal,
                                selected: isDefault,
                                onTap: () {
                                  controller.applyCategoryAndDurationFilter(
                                    category: null,
                                    listFilter: TenderListFilter.all,
                                  );
                                  _closeMenu();
                                },
                              ),
                            ),
                            Flexible(
                              child: Scrollbar(
                                controller: _menuScrollCtrl,
                                thumbVisibility: true,
                                thickness: 4,
                                radius: const Radius.circular(8),
                                child: SingleChildScrollView(
                                  controller: _menuScrollCtrl,
                                  padding: const EdgeInsets.fromLTRB(
                                    14,
                                    12,
                                    14,
                                    14,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      const _SectionHeaderBadge(
                                        icon: Icons.category_rounded,
                                        title: 'PART 1 · REMINDER CATEGORY',
                                        accentColor: MeridianColors.brass,
                                      ),
                                      const SizedBox(height: 8),
                                      ...TenderCategory.values.map((category) {
                                        final count = allItems
                                            .where(
                                              (item) =>
                                                  item.status ==
                                                      TenderStatus.active &&
                                                  item.category == category,
                                            )
                                            .length;
                                        final selected =
                                            controller.categoryFilter ==
                                                category &&
                                            controller.listFilter ==
                                                TenderListFilter.all;
                                        return Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 4,
                                          ),
                                          child: _DropdownOptionRow(
                                            icon: Icons.label_important_outline,
                                            accentColor: MeridianColors.brass,
                                            label: category.label,
                                            count: count,
                                            selected: selected,
                                            onTap: () {
                                              controller
                                                  .applyCategoryAndDurationFilter(
                                                    category: category,
                                                    listFilter:
                                                        TenderListFilter.all,
                                                  );
                                              _closeMenu();
                                            },
                                          ),
                                        );
                                      }),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 10,
                                        ),
                                        child: Container(
                                          height: 1.5,
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: [
                                                Colors.transparent,
                                                MeridianColors.brass
                                                    .withOpacity(0.55),
                                                MeridianColors.cyanBlueprint
                                                    .withOpacity(0.55),
                                                Colors.transparent,
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      const _SectionHeaderBadge(
                                        icon: Icons.schedule_rounded,
                                        title: 'PART 2 · DURATION PURPOSE',
                                        accentColor:
                                            MeridianColors.cyanBlueprint,
                                      ),
                                      const SizedBox(height: 10),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: _durationFilters.map((
                                          filter,
                                        ) {
                                          final count = allItems
                                              .where(
                                                (item) =>
                                                    filter.matches(item, now),
                                              )
                                              .length;
                                          final selected =
                                              controller.categoryFilter ==
                                                  null &&
                                              controller.listFilter == filter;
                                          return _DurationFilterChip(
                                            label: filter.label,
                                            icon: _durationIcon(filter),
                                            accentColor: _durationColor(filter),
                                            count: count,
                                            selected: selected,
                                            onTap: () {
                                              controller
                                                  .applyCategoryAndDurationFilter(
                                                    category: null,
                                                    listFilter: filter,
                                                  );
                                              _closeMenu();
                                            },
                                          );
                                        }).toList(),
                                      ),
                                    ],
                                  ),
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
          ],
        );
      },
    );

    overlay.insert(_overlayEntry!);
    setState(() => _isOpen = true);
    _animCtrl.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final category = widget.controller.categoryFilter;
    final listFilter = widget.controller.listFilter;
    final isDurationActive = listFilter != TenderListFilter.all;
    final isCategoryActive = category != null;
    final hasActive = isDurationActive || isCategoryActive;

    final Color accentColor = isDurationActive
        ? _durationColor(listFilter)
        : isCategoryActive
        ? MeridianColors.brass
        : MeridianColors.navyDeep;

    final IconData leadingIcon = isDurationActive
        ? _durationIcon(listFilter)
        : isCategoryActive
        ? Icons.category_rounded
        : Icons.tune_rounded;

    final String label = isDurationActive
        ? listFilter.label
        : isCategoryActive
        ? category.label
        : 'All Categories';

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: _toggleMenu,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            gradient: hasActive || _isOpen
                ? LinearGradient(
                    colors: [
                      accentColor.withOpacity(0.11),
                      MeridianColors.cardWhite,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: hasActive || _isOpen
                ? null
                : (_isHovered
                      ? MeridianColors.hoverTint
                      : MeridianColors.cardWhite),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _isOpen || hasActive
                  ? accentColor.withOpacity(0.65)
                  : (_isHovered
                        ? MeridianColors.borderAccent
                        : MeridianColors.borderSubtle),
              width: _isOpen || hasActive ? 1.4 : 1.0,
            ),
            boxShadow: [
              if (_isOpen || _isHovered || hasActive)
                BoxShadow(
                  color: accentColor.withOpacity(_isOpen ? 0.16 : 0.08),
                  blurRadius: _isOpen ? 16 : 10,
                  offset: const Offset(0, 4),
                ),
            ],
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(hasActive ? 0.16 : 0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: Icon(
                    leadingIcon,
                    key: ValueKey(leadingIcon),
                    size: 16,
                    color: accentColor,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  layoutBuilder: (currentChild, previousChildren) => Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      ...previousChildren,
                      if (currentChild != null) currentChild,
                    ],
                  ),
                  child: Text(
                    label,
                    key: ValueKey(label),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: hasActive ? FontWeight.w700 : FontWeight.w600,
                      color: hasActive
                          ? MeridianColors.inkPrimary
                          : MeridianColors.inkSecondary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              AnimatedRotation(
                turns: _isOpen ? 0.5 : 0.0,
                duration: const Duration(milliseconds: 210),
                curve: Curves.easeOutCubic,
                child: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 20,
                  color: _isOpen || hasActive
                      ? accentColor
                      : MeridianColors.inkSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeaderBadge extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color accentColor;

  const _SectionHeaderBadge({
    required this.icon,
    required this.title,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: accentColor.withOpacity(0.14),
            borderRadius: BorderRadius.circular(7),
          ),
          child: Icon(icon, size: 13, color: accentColor),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
              color: accentColor,
            ),
          ),
        ),
      ],
    );
  }
}

class _DropdownOptionRow extends StatefulWidget {
  final IconData icon;
  final Color accentColor;
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const _DropdownOptionRow({
    required this.icon,
    required this.accentColor,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_DropdownOptionRow> createState() => _DropdownOptionRowState();
}

class _DropdownOptionRowState extends State<_DropdownOptionRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final active = widget.selected;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 170),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            gradient: active
                ? LinearGradient(
                    colors: [
                      widget.accentColor.withOpacity(0.16),
                      widget.accentColor.withOpacity(0.05),
                    ],
                  )
                : null,
            color: active
                ? null
                : (_hovered ? MeridianColors.hoverTint : Colors.transparent),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: active
                  ? widget.accentColor.withOpacity(0.5)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Icon(
                widget.icon,
                size: 16,
                color: active ? widget.accentColor : MeridianColors.inkMuted,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    color: active
                        ? MeridianColors.inkPrimary
                        : MeridianColors.inkSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: active
                      ? widget.accentColor.withOpacity(0.18)
                      : MeridianColors.panelTint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${widget.count}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: active
                        ? widget.accentColor
                        : MeridianColors.inkMuted,
                  ),
                ),
              ),
              if (active) ...[
                const SizedBox(width: 6),
                Icon(
                  Icons.check_circle_rounded,
                  size: 16,
                  color: widget.accentColor,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DurationFilterChip extends StatefulWidget {
  final String label;
  final IconData icon;
  final Color accentColor;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const _DurationFilterChip({
    required this.label,
    required this.icon,
    required this.accentColor,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_DurationFilterChip> createState() => _DurationFilterChipState();
}

class _DurationFilterChipState extends State<_DurationFilterChip> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final active = widget.selected;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            gradient: active
                ? LinearGradient(
                    colors: [
                      widget.accentColor.withOpacity(0.18),
                      widget.accentColor.withOpacity(0.08),
                    ],
                  )
                : null,
            color: active
                ? null
                : (_hovered
                      ? widget.accentColor.withOpacity(0.08)
                      : MeridianColors.panelTint),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active
                  ? widget.accentColor.withOpacity(0.7)
                  : (_hovered
                        ? widget.accentColor.withOpacity(0.35)
                        : MeridianColors.borderSubtle),
              width: active ? 1.3 : 1.0,
            ),
            boxShadow: [
              if (active)
                BoxShadow(
                  color: widget.accentColor.withOpacity(0.16),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(widget.icon, size: 14, color: widget.accentColor),
              const SizedBox(width: 5),
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                  color: active
                      ? MeridianColors.inkPrimary
                      : MeridianColors.inkSecondary,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: widget.accentColor.withOpacity(active ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${widget.count}',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: widget.accentColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
