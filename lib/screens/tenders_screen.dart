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

        final listColumn = Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          onChanged: controller.setSearchQuery,
                          decoration: const InputDecoration(
                            hintText:
                                'Search reminder name, category, location, tender ID...',
                            prefixIcon: Icon(Icons.search_rounded, size: 20),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton.icon(
                        onPressed: onAddTender,
                        icon: const Icon(Icons.add_rounded, size: 19),
                        label: const Text('Add'),
                      ),
                      if (controller.canClearAll &&
                          controller.visibleItems.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: () => _confirmDeleteAll(context),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: MeridianColors.crimsonAlert,
                            side: BorderSide(
                              color: MeridianColors.crimsonAlert.withOpacity(0.5),
                            ),
                          ),
                          icon: const Icon(Icons.delete_sweep_outlined, size: 19),
                          label: const Text('Remove All'),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ...TenderListFilter.values.map((f) {
                          final active = controller.listFilter == f;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              selected: active,
                              label: Text(f.label),
                              onSelected: (_) => controller.setListFilter(f),
                            ),
                          );
                        }),
                        const SizedBox(width: 6),
                        DropdownButton<TenderCategory?>(
                          value: controller.categoryFilter,
                          dropdownColor: MeridianColors.cardWhite,
                          underline: const SizedBox.shrink(),
                          hint: const Text(
                            'All Categories',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: MeridianColors.inkSecondary,
                            ),
                          ),
                          items: [
                            const DropdownMenuItem<TenderCategory?>(
                              value: null,
                              child: Text('All Categories'),
                            ),
                            ...TenderCategory.values.map(
                              (c) => DropdownMenuItem<TenderCategory?>(
                                value: c,
                                child: Text(c.label),
                              ),
                            ),
                          ],
                          onChanged: controller.setCategoryFilter,
                        ),
                      ],
                    ),
                  ),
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
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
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
