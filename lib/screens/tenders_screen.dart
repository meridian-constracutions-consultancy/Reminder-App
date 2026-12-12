import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../models/tender_item.dart';
import '../state/app_controller.dart';
import '../theme/meridian_theme.dart';
import '../widgets/blueprint_graphics.dart';
import '../widgets/tender_card.dart';
import '../widgets/tender_detail_view.dart';

class TendersScreen extends StatefulWidget {
  final AppController controller;
  final VoidCallback onAddTender;
  final void Function(TenderItem item) onEditTender;

  const TendersScreen({
    super.key,
    required this.controller,
    required this.onAddTender,
    required this.onEditTender,
  });

  @override
  State<TendersScreen> createState() => _TendersScreenState();
}

class _TendersScreenState extends State<TendersScreen> {
  final ScrollController _filterScrollCtrl = ScrollController();

  @override
  void dispose() {
    _filterScrollCtrl.dispose();
    super.dispose();
  }

  void _scrollFiltersBy(double delta) {
    if (!_filterScrollCtrl.hasClients) return;
    final target = (_filterScrollCtrl.offset + delta).clamp(
      0.0,
      _filterScrollCtrl.position.maxScrollExtent,
    );
    _filterScrollCtrl.animateTo(
      target,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  AppController get controller => widget.controller;
  VoidCallback get onAddTender => widget.onAddTender;
  void Function(TenderItem item) get onEditTender => widget.onEditTender;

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

  void _openMobileDetail(BuildContext context, TenderItem item) {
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
                canDelete: controller.canDeleteItem,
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

  Widget _buildCategoryDropdown() {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: MeridianColors.cardWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: MeridianColors.borderSubtle),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<TenderCategory?>(
          value: controller.categoryFilter,
          isExpanded: true,
          dropdownColor: MeridianColors.cardWhite,
          borderRadius: BorderRadius.circular(14),
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: MeridianColors.inkSecondary,
            size: 20,
          ),
          hint: const Text(
            'All Categories',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: MeridianColors.inkSecondary,
            ),
          ),
          selectedItemBuilder: (context) => [
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'All Categories',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: MeridianColors.inkSecondary,
                ),
              ),
            ),
            ...TenderCategory.values.map(
              (c) => Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  c.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: MeridianColors.inkPrimary,
                  ),
                ),
              ),
            ),
          ],
          items: [
            const DropdownMenuItem<TenderCategory?>(
              value: null,
              child: Text('All Categories'),
            ),
            ...TenderCategory.values.map(
              (c) => DropdownMenuItem<TenderCategory?>(
                value: c,
                child: Text(
                  c.label,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
          onChanged: controller.setCategoryFilter,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = controller.filteredItems;
    final selected = controller.selectedTender;

    return SafeArea(
      top: false,
      left: true,
      right: true,
      bottom: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isSplitPane = constraints.maxWidth >= 960;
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
              child: isCompactHeader
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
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
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(child: searchField),
                        const SizedBox(width: 10),
                        SizedBox(width: 230, child: _buildCategoryDropdown()),
                        if (showRemoveAll) ...[
                          const SizedBox(width: 8),
                          removeAllButton,
                        ],
                      ],
                    ),
            ),
            Expanded(
              child: items.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(20),
                      child: DraftingEmptyState(
                        title: 'No Matching Reminders',
                        subtitle:
                            'Adjust your search or filters, or add a new reminder.',
                        action: ElevatedButton.icon(
                          onPressed: onAddTender,
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('ADD NEW REMINDER'),
                        ),
                      ),
                    )
                  : ListView.builder(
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
                              selected: isSplitPane && selected?.id == item.id,
                              onTap: () {
                                controller.selectTender(item.id);
                                if (!isSplitPane) {
                                  _openMobileDetail(context, item);
                                }
                              },
                              onToggleComplete: () =>
                                  controller.toggleCompleted(item),
                            ),
                          ),
                        );
                      },
                    ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              decoration: BoxDecoration(
                color: MeridianColors.frostedWhite,
                border: const Border(
                  top: BorderSide(color: MeridianColors.borderSubtle),
                ),
                boxShadow: [
                  BoxShadow(
                    color: MeridianColors.navyDeep.withOpacity(0.03),
                    blurRadius: 10,
                    offset: const Offset(0, -3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Scroll left',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _scrollFiltersBy(-180),
                    icon: const Icon(
                      Icons.chevron_left_rounded,
                      color: MeridianColors.inkSecondary,
                    ),
                  ),
                  Expanded(
                    child: ScrollConfiguration(
                      behavior: ScrollConfiguration.of(context).copyWith(
                        dragDevices: {
                          PointerDeviceKind.touch,
                          PointerDeviceKind.mouse,
                          PointerDeviceKind.trackpad,
                        },
                      ),
                      child: Scrollbar(
                        controller: _filterScrollCtrl,
                        thumbVisibility: true,
                        thickness: 3,
                        radius: const Radius.circular(6),
                        child: SingleChildScrollView(
                          controller: _filterScrollCtrl,
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              ...TenderListFilter.values.map((f) {
                                final active = controller.listFilter == f;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    selected: active,
                                    label: Text(f.label),
                                    onSelected: (_) =>
                                        controller.setListFilter(f),
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Scroll right',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _scrollFiltersBy(180),
                    icon: const Icon(
                      Icons.chevron_right_rounded,
                      color: MeridianColors.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );

        if (!isSplitPane) {
          return listColumn;
        }

        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MeridianBreakpoints.maxContentWidth(constraints.maxWidth),
            ),
            child: Row(
              children: [
                Expanded(flex: 5, child: listColumn),
                const VerticalDivider(
                  width: 1,
                  color: MeridianColors.borderSubtle,
                ),
                Expanded(
                  flex: 5,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: selected == null
                        ? const DraftingEmptyState(
                            title: 'Select a Reminder',
                            subtitle:
                                'Click any reminder on the left to view its schedule and notification slots.',
                          )
                        : AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            child: TenderDetailView(
                              key: ValueKey(selected.id),
                              item: selected,
                              canEdit: controller.canEditItem(selected),
                              canDelete: controller.canDeleteItem,
                              onEdit: () => onEditTender(selected),
                              onToggleComplete: () =>
                                  controller.toggleCompleted(selected),
                              onDelete: () => _confirmDelete(context, selected),
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        );
        },
      ),
    );
  }
}
