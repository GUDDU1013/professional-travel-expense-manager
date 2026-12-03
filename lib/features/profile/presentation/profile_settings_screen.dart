import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/premium_widgets.dart';
import '../../notifications/presentation/notifications_sheet.dart';
import '../../security/presentation/app_lock_gate.dart';
import 'widgets/profile_phase6_sheets.dart';

class ProfileSettingsScreen extends ConsumerWidget {
  const ProfileSettingsScreen({super.key});

  Future<void> _showExchangeRatesDialog(
    BuildContext context,
    WidgetRef ref,
    List<CurrencyRate> rates,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Offline Currency Exchange Rates',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                'Base: 1 unit = INR (₹). Tap any currency to set a manual rate.',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: rates.length,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (ctx, i) {
                    final r = rates[i];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        r.currencyCode,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        r.isManual ? 'Manual override' : 'Default rate',
                      ),
                      trailing: Text(
                        '₹${r.rateToInr.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      onTap: r.currencyCode == 'INR'
                          ? null
                          : () => _editRateDialog(ctx, ref, r),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _editRateDialog(
    BuildContext context,
    WidgetRef ref,
    CurrencyRate rate,
  ) async {
    final controller = TextEditingController(text: rate.rateToInr.toString());
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Set ${rate.currencyCode} Rate'),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: '1 ${rate.currencyCode} in INR (₹)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (saved == true) {
      final newRate = double.tryParse(controller.text.trim());
      if (newRate != null && newRate > 0) {
        await ref
            .read(appDatabaseProvider)
            .upsertCurrencyRate(rate.currencyCode, newRate);
        if (context.mounted) {
          Navigator.of(context).pop();
        }
      }
    }
  }

  Future<void> _toggleAppLock(
    BuildContext context,
    WidgetRef ref,
    bool enable,
  ) async {
    final db = ref.read(appDatabaseProvider);
    final lockService = ref.read(appLockServiceProvider);

    if (enable) {
      final saved = await showSetupPinSheet(context, ref);
      if (!saved) return;
      ref.read(sessionUnlockedProvider.notifier).state = true;
      await db.updateAppLockEnabled(true);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('App Lock enabled with 4-digit PIN')),
        );
      }
    } else {
      final hasPin = await lockService.hasPinConfigured();
      if (hasPin && context.mounted) {
        final verified = await showVerifyPinDialog(context, ref);
        if (!verified) return;
      }
      await lockService.clearPin();
      await db.updateAppLockEnabled(false);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('App Lock disabled')),
        );
      }
    }
  }

  Future<void> _exportFullBackup(BuildContext context, WidgetRef ref) async {
    try {
      final jsonStr = await ref.read(appDatabaseProvider).exportFullBackupJson();
      final dir = await getTemporaryDirectory();
      final ts = DateTime.now().millisecondsSinceEpoch;
      final file = File(p.join(dir.path, 'tripledger_backup_$ts.json'));
      await file.writeAsString(jsonStr, encoding: utf8);
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'application/json')],
        subject: 'TripLedger Offline Backup',
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup exported (${file.uri.pathSegments.last})')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup export failed: $e')),
        );
      }
    }
  }

  Future<void> _restoreFromBackup(BuildContext context, WidgetRef ref) async {
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (picked == null || picked.files.single.path == null) return;
      if (!context.mounted) return;

      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Restore Full Backup?'),
          content: const Text(
            'Restoring a backup replaces current trips, expenses, budgets, vehicles, and settings with the selected JSON snapshot.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Restore'),
            ),
          ],
        ),
      );
      if (confirm != true) return;

      final rawJson = await File(picked.files.single.path!).readAsString();
      await ref.read(appDatabaseProvider).restoreFromBackupJson(rawJson);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Backup restored successfully')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Restore failed: $e')),
        );
      }
    }
  }

  Future<void> _confirmClearAllData(BuildContext context, WidgetRef ref) async {
    final firstConfirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear All Trip Data?'),
        content: const Text(
          'This removes all trips, expenses, fuel logs, budgets, itineraries, receipts, vehicles, and alerts. Default categories and your profile settings remain.',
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
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (firstConfirm != true || !context.mounted) return;

    final secondConfirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Permanent Reset'),
        content: const Text(
          'This action cannot be undone unless you have a JSON backup. Clear all trip data now?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep Data'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.expenseCoral,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Yes, Clear Everything'),
          ),
        ],
      ),
    );
    if (secondConfirm != true) return;

    await ref.read(appDatabaseProvider).clearAllTripData();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All trip data cleared cleanly')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(primaryUserProvider);
    final ratesAsync = ref.watch(currencyRatesProvider);
    final unreadAlerts =
        ref.watch(unreadNotificationCountProvider).valueOrNull ?? 0;
    final entitlement = ref.watch(entitlementServiceProvider);

    final user = userAsync.valueOrNull;
    final currentCurrency =
        user?.defaultCurrency ?? AppConstants.defaultCurrencyCode;
    final currentTheme = user?.themeMode ?? 'system';
    final currentLang = AppLocalizations.languageNames.containsKey(user?.preferredLanguage)
        ? user!.preferredLanguage
        : 'en';
    final budgetAlertsEnabled = user?.budgetAlertsEnabled ?? true;
    final appLockEnabled = user?.appLockEnabled ?? false;
    final photoPath = user?.photoPath;
    final hasPhoto = photoPath != null && File(photoPath).existsSync();

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('profile_settings'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          PremiumCard(
            gradient: AppColors.heroGradient,
            onTap: () => showProfileEditorSheet(context, ref, user),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: Colors.white.withValues(alpha: 0.2),
                  backgroundImage: hasPhoto
                      ? ResizeImage(FileImage(File(photoPath)), width: 160)
                      : null,
                  child: hasPhoto
                      ? null
                      : const Icon(
                          Icons.person_rounded,
                          color: Colors.white,
                          size: 30,
                        ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.name ?? 'Traveller',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        (user?.email != null && user!.email!.isNotEmpty)
                            ? user.email!
                            : 'Offline-First Local Vault • Tap to edit profile',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Edit Profile',
                  onPressed: () => showProfileEditorSheet(context, ref, user),
                  icon: const Icon(Icons.edit_rounded, color: Colors.white),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SectionHeader(title: context.tr('preferences')),
          const SizedBox(height: 10),
          PremiumCard(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.currency_exchange_rounded),
                  title: Text(context.tr('default_currency')),
                  subtitle: Text('Currently $currentCurrency'),
                  trailing: DropdownButton<String>(
                    value: currentCurrency,
                    underline: const SizedBox.shrink(),
                    items: AppConstants.supportedCurrencies
                        .map(
                          (c) => DropdownMenuItem(
                            value: c.code,
                            child: Text('${c.symbol} ${c.code}'),
                          ),
                        )
                        .toList(),
                    onChanged: (code) {
                      if (code != null) {
                        ref
                            .read(appDatabaseProvider)
                            .updateDefaultCurrency(code);
                      }
                    },
                  ),
                ),
                const Divider(indent: 56, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.translate_rounded),
                  title: Text(context.tr('language')),
                  subtitle: Text(
                    AppLocalizations.languageNames[currentLang] ?? 'English',
                  ),
                  trailing: DropdownButton<String>(
                    value: currentLang,
                    underline: const SizedBox.shrink(),
                    items: AppLocalizations.languageNames.entries
                        .map(
                          (e) => DropdownMenuItem(
                            value: e.key,
                            child: Text(e.value),
                          ),
                        )
                        .toList(),
                    onChanged: (code) {
                      if (code != null) {
                        ref
                            .read(appDatabaseProvider)
                            .updatePreferredLanguage(code);
                      }
                    },
                  ),
                ),
                const Divider(indent: 56, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.calculate_rounded),
                  title: Text(context.tr('exchange_rates')),
                  subtitle: const Text('View or customize offline currency rates'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    final rates =
                        ratesAsync.valueOrNull ?? const <CurrencyRate>[];
                    _showExchangeRatesDialog(context, ref, rates);
                  },
                ),
                const Divider(indent: 56, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.category_rounded),
                  title: Text(context.tr('expense_categories')),
                  subtitle: const Text('Browse default & create custom categories'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/categories'),
                ),
                const Divider(indent: 56, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.directions_car_rounded),
                  title: Text(context.tr('my_vehicles')),
                  subtitle: const Text('Cars, SUVs, Bikes & Mileage profiles'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/vehicles'),
                ),
                const Divider(indent: 56, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.confirmation_number_rounded),
                  title: Text(context.tr('annual_passes')),
                  subtitle: const Text('Manage pass cost & multi-trip allocations'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/annual-passes'),
                ),
                const Divider(indent: 56, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.palette_rounded),
                  title: Text(context.tr('appearance')),
                  subtitle: const Text('Light, Dark, or System default'),
                  trailing: DropdownButton<String>(
                    value: currentTheme,
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(value: 'system', child: Text('System')),
                      DropdownMenuItem(value: 'light', child: Text('Light')),
                      DropdownMenuItem(value: 'dark', child: Text('Dark')),
                    ],
                    onChanged: (mode) {
                      if (mode != null) {
                        ref.read(appDatabaseProvider).updateThemeMode(mode);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SectionHeader(title: context.tr('security_privacy')),
          const SizedBox(height: 10),
          PremiumCard(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.notifications_active_outlined),
                  title: Text(context.tr('notifications_alerts')),
                  subtitle: const Text('Alert on 80% warning & 100% budget overrun'),
                  value: budgetAlertsEnabled,
                  onChanged: (value) {
                    ref
                        .read(appDatabaseProvider)
                        .updateBudgetAlertsEnabled(value);
                  },
                ),
                const Divider(indent: 56, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.inbox_rounded),
                  title: Text(context.tr('notifications')),
                  subtitle: Text(
                    unreadAlerts > 0
                        ? '$unreadAlerts unread alert${unreadAlerts == 1 ? '' : 's'}'
                        : 'All alerts caught up',
                  ),
                  trailing: Badge(
                    isLabelVisible: unreadAlerts > 0,
                    label: Text('$unreadAlerts'),
                    child: const Icon(Icons.chevron_right_rounded),
                  ),
                  onTap: () => showNotificationsSheet(context),
                ),
                const Divider(indent: 56, endIndent: 16),
                SwitchListTile(
                  secondary: const Icon(Icons.lock_outline_rounded),
                  title: Text(context.tr('app_lock')),
                  subtitle: const Text('Protect app access with PIN & biometrics'),
                  value: appLockEnabled,
                  onChanged: (value) => _toggleAppLock(context, ref, value),
                ),
                if (appLockEnabled) ...[
                  const Divider(indent: 56, endIndent: 16),
                  ListTile(
                    leading: const Icon(Icons.pin_rounded),
                    title: const Text('Change 4-Digit PIN'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => showSetupPinSheet(context, ref),
                  ),
                  const Divider(indent: 56, endIndent: 16),
                  ListTile(
                    leading: const Icon(Icons.phonelink_lock_rounded),
                    title: const Text('Lock App Now'),
                    subtitle: const Text('Require PIN / Biometric immediately'),
                    onTap: () {
                      ref.read(sessionUnlockedProvider.notifier).state = false;
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          SectionHeader(title: context.tr('backup_restore')),
          const SizedBox(height: 10),
          PremiumCard(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.upload_file_rounded,
                      color: AppColors.royalBlue),
                  title: Text(context.tr('export_backup')),
                  subtitle: const Text('Save or share complete JSON data snapshot'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _exportFullBackup(context, ref),
                ),
                const Divider(indent: 56, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.restore_rounded,
                      color: AppColors.successEmerald),
                  title: Text(context.tr('restore_backup')),
                  subtitle: const Text('Import a previously exported TripLedger .json file'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _restoreFromBackup(context, ref),
                ),
                const Divider(indent: 56, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.delete_forever_rounded,
                      color: AppColors.expenseCoral),
                  title: Text(
                    context.tr('clear_all_data'),
                    style: const TextStyle(color: AppColors.expenseCoral),
                  ),
                  subtitle: const Text('Delete all trips, expenses, fuel & vehicles'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _confirmClearAllData(context, ref),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SectionHeader(title: context.tr('storage_architecture')),
          const SizedBox(height: 10),
          PremiumCard(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.workspace_premium_rounded,
                      color: AppColors.secondaryPurple),
                  title: Text(context.tr('plan_features')),
                  subtitle: Text(
                    entitlement.currentTier.name == 'pro'
                        ? 'TripLedger Pro Active'
                        : 'Free Offline Edition',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showPlanFeaturesSheet(context, entitlement),
                ),
                const Divider(indent: 56, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.verified_user_outlined,
                      color: AppColors.royalBlue),
                  title: Text(context.tr('privacy_policy')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showPrivacyPolicySheet(context),
                ),
                const Divider(indent: 56, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.help_outline_rounded,
                      color: AppColors.accentTeal),
                  title: Text(context.tr('help_support')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showHelpSupportSheet(context),
                ),
                const Divider(indent: 56, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.info_outline_rounded),
                  title: Text(context.tr('about_app')),
                  subtitle: const Text('Version ${AppConstants.appVersion} • Offline-First'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showAboutDialog(
                    context: context,
                    applicationName: AppConstants.appName,
                    applicationVersion: AppConstants.appVersion,
                    applicationLegalese:
                        'Offline-First Travel Expense Manager • Local SQLite Vault',
                  ),
                ),
                const Divider(indent: 56, endIndent: 16),
                const ListTile(
                  leading: Icon(Icons.storage_rounded,
                      color: AppColors.successEmerald),
                  title: Text('Local SQLite Database'),
                  subtitle: Text('Active • Offline-First with Foreign Keys'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
