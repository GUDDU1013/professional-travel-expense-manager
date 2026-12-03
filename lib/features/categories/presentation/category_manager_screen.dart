import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/premium_widgets.dart';

class CategoryManagerScreen extends ConsumerStatefulWidget {
  const CategoryManagerScreen({super.key});

  @override
  ConsumerState<CategoryManagerScreen> createState() =>
      _CategoryManagerScreenState();
}

class _CategoryManagerScreenState extends ConsumerState<CategoryManagerScreen> {
  String _selectedGroup = DefaultCategories.parentGroups.first;

  Future<void> _showCategoryDialog({ExpenseCategory? existing}) async {
    final nameController = TextEditingController(text: existing?.name ?? '');
    var parentGroup = existing?.parentGroup ?? _selectedGroup;
    var iconKey =
        existing?.iconKey ?? DefaultCategories.selectableIconKeys.first;
    var colorHex = existing?.colorHex ?? DefaultCategories.selectableColors.first;
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: Text(
                existing == null ? 'New Custom Category' : 'Edit Category',
              ),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextFormField(
                        controller: nameController,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Category Name *',
                          hintText: 'e.g., Ferry / Tips / Trekking Gear',
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Enter category name'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: parentGroup,
                        isExpanded: true,
                        decoration:
                            const InputDecoration(labelText: 'Parent Group'),
                        items: DefaultCategories.parentGroups
                            .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setDialogState(() => parentGroup = v);
                        },
                      ),
                      const SizedBox(height: 14),
                      Text('Icon', style: Theme.of(ctx).textTheme.labelLarge),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: DefaultCategories.selectableIconKeys.map((k) {
                          final selected = k == iconKey;
                          return InkWell(
                            onTap: () => setDialogState(() => iconKey = k),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: selected
                                    ? Color(colorHex).withValues(alpha: 0.2)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: selected
                                      ? Color(colorHex)
                                      : Theme.of(ctx).dividerColor,
                                ),
                              ),
                              child: Icon(
                                DefaultCategories.resolveIcon(k),
                                size: 20,
                                color: selected ? Color(colorHex) : null,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                      Text('Color', style: Theme.of(ctx).textTheme.labelLarge),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: DefaultCategories.selectableColors.map((c) {
                          final selected = c == colorHex;
                          return GestureDetector(
                            onTap: () => setDialogState(() => colorHex = c),
                            child: Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: Color(c),
                                shape: BoxShape.circle,
                                border: selected
                                    ? Border.all(color: Colors.white, width: 2.5)
                                    : null,
                                boxShadow: selected
                                    ? [
                                        BoxShadow(
                                          color: Color(c).withValues(alpha: 0.5),
                                          blurRadius: 8,
                                        )
                                      ]
                                    : null,
                              ),
                              child: selected
                                  ? const Icon(Icons.check,
                                      size: 16, color: Colors.white)
                                  : null,
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    if (formKey.currentState!.validate()) {
                      Navigator.of(ctx).pop(true);
                    }
                  },
                  child: Text(existing == null ? 'Create' : 'Save'),
                ),
              ],
            );
          },
        );
      },
    );

    if (saved == true && mounted) {
      final db = ref.read(appDatabaseProvider);
      if (existing == null) {
        await db.createCustomCategory(
          parentGroup: parentGroup,
          name: nameController.text,
          iconKey: iconKey,
          colorHex: colorHex,
        );
      } else {
        await db.updateCustomCategory(
          id: existing.id,
          parentGroup: parentGroup,
          name: nameController.text,
          iconKey: iconKey,
          colorHex: colorHex,
        );
      }
      setState(() => _selectedGroup = parentGroup);
    }
  }

  Future<void> _confirmDelete(ExpenseCategory cat) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Custom Category?'),
        content: Text(
          'Remove "${cat.name}" from new expense pickers? Existing expenses using this category will stay intact.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.expenseCoral,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await ref.read(appDatabaseProvider).deleteCustomCategory(cat.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(allCategoriesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Expense Categories'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: () => _showCategoryDialog(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Custom'),
            ),
          ),
        ],
      ),
      body: categoriesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error loading categories: $e')),
        data: (categories) {
          final groupItems = categories
              .where((c) => c.parentGroup == _selectedGroup)
              .toList();

          return Column(
            children: [
              SizedBox(
                height: 46,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: DefaultCategories.parentGroups.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final group = DefaultCategories.parentGroups[index];
                    return ChoiceChip(
                      label: Text(group),
                      selected: group == _selectedGroup,
                      onSelected: (_) =>
                          setState(() => _selectedGroup = group),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: groupItems.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final cat = groupItems[index];
                    return PremiumCard(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      child: Row(
                        children: [
                          CategoryIconBadge(
                            iconKey: cat.iconKey,
                            colorHex: cat.colorHex,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  cat.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 15,
                                  ),
                                ),
                                Text(
                                  cat.isCustom
                                      ? 'Custom Category'
                                      : 'Default • ${cat.parentGroup}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          if (cat.isCustom) ...[
                            IconButton(
                              tooltip: 'Edit',
                              onPressed: () =>
                                  _showCategoryDialog(existing: cat),
                              icon: const Icon(Icons.edit_outlined, size: 20),
                            ),
                            IconButton(
                              tooltip: 'Delete',
                              onPressed: () => _confirmDelete(cat),
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 20,
                                color: AppColors.expenseCoral,
                              ),
                            ),
                          ] else
                            const Icon(
                              Icons.lock_outline_rounded,
                              size: 16,
                              color: AppColors.lightTextSecondary,
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
