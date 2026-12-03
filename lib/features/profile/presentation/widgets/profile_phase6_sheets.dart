import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/providers/app_providers.dart';
import '../../../../core/services/future_services.dart';
import '../../../../core/theme/app_colors.dart';

Future<void> showProfileEditorSheet(
  BuildContext context,
  WidgetRef ref,
  User? user,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _ProfileEditorSheet(user: user),
  );
}

class _ProfileEditorSheet extends ConsumerStatefulWidget {
  const _ProfileEditorSheet({required this.user});

  final User? user;

  @override
  ConsumerState<_ProfileEditorSheet> createState() =>
      _ProfileEditorSheetState();
}

class _ProfileEditorSheetState extends ConsumerState<_ProfileEditorSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  String? _photoPath;
  bool _clearPhoto = false;
  bool _saving = false;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.user?.name ?? 'Traveller');
    _emailController = TextEditingController(text: widget.user?.email ?? '');
    _photoPath = widget.user?.photoPath;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        imageQuality: 85,
      );
      if (picked == null) return;
      final docsDir = await getApplicationDocumentsDirectory();
      final photoDir = Directory(p.join(docsDir.path, 'profile_photos'));
      if (!photoDir.existsSync()) {
        photoDir.createSync(recursive: true);
      }
      final ext = p.extension(picked.path).isEmpty ? '.jpg' : p.extension(picked.path);
      final targetPath = p.join(photoDir.path, 'avatar_${const Uuid().v4()}$ext');
      await File(picked.path).copy(targetPath);
      if (mounted) {
        setState(() {
          _photoPath = targetPath;
          _clearPhoto = false;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not pick photo: $e')),
        );
      }
    }
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'Name cannot be empty');
      return;
    }
    setState(() {
      _saving = true;
      _nameError = null;
    });
    await ref.read(appDatabaseProvider).updateUserProfile(
          name: name,
          email: _emailController.text.trim(),
          photoPath: _clearPhoto ? null : _photoPath,
          clearPhoto: _clearPhoto,
        );
    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final hasValidPhoto =
        !_clearPhoto && _photoPath != null && File(_photoPath!).existsSync();

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Edit Traveller Profile',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            Center(
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 40,
                    backgroundColor:
                        AppColors.royalBlue.withValues(alpha: 0.14),
                    backgroundImage:
                        hasValidPhoto ? FileImage(File(_photoPath!)) : null,
                    child: hasValidPhoto
                        ? null
                        : const Icon(
                            Icons.person_rounded,
                            size: 40,
                            color: AppColors.royalBlue,
                          ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _pickPhoto,
                        icon: const Icon(Icons.photo_library_outlined, size: 18),
                        label: const Text('Choose Photo'),
                      ),
                      if (hasValidPhoto)
                        TextButton.icon(
                          onPressed: () {
                            setState(() {
                              _photoPath = null;
                              _clearPhoto = true;
                            });
                          },
                          icon: const Icon(Icons.delete_outline, size: 18),
                          label: const Text('Remove'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: 'Display Name',
                prefixIcon: const Icon(Icons.badge_outlined),
                errorText: _nameError,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email (Optional)',
                prefixIcon: Icon(Icons.email_outlined),
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.check_rounded),
                label: const Text('Save Profile'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void showPlanFeaturesSheet(
  BuildContext context,
  SubscriptionEntitlementService entitlement,
) {
  final isPro = entitlement.currentTier == AppPlanTier.pro;
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ctx.tr('plan_features'),
            style: Theme.of(ctx).textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: (isPro ? AppColors.secondaryPurple : AppColors.successEmerald)
                  .withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              isPro ? 'Current Plan: TripLedger Pro' : 'Current Plan: Free Offline Edition',
              style: TextStyle(
                color: isPro ? AppColors.secondaryPurple : AppColors.successEmerald,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
          ),
          const SizedBox(height: 14),
          const _FeatureRow(
            title: 'Unlimited Trips, Budgets, Fuel & Group Splits',
            active: true,
            subtitle: 'Included forever offline in SQLite',
          ),
          const _FeatureRow(
            title: 'PDF, Excel (.xlsx) & CSV Reports + JSON Backup',
            active: true,
            subtitle: 'Full local export without internet',
          ),
          _FeatureRow(
            title: 'Cloud Multi-Device Sync',
            active: entitlement.hasCloudBackupAccess,
            subtitle: 'Architecture ready • Add Firebase config to activate',
          ),
          _FeatureRow(
            title: 'AI Receipt OCR Scanner',
            active: entitlement.hasOcrAccess,
            subtitle: 'Adapter ready • Add ML Kit / Vision engine to activate',
          ),
          _FeatureRow(
            title: 'AI Spending Insights',
            active: entitlement.hasAiInsightsAccess,
            subtitle: 'Adapter ready for cloud AI module',
          ),
        ],
      ),
    ),
  );
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({
    required this.title,
    required this.active,
    required this.subtitle,
  });

  final String title;
  final bool active;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        active ? Icons.check_circle_rounded : Icons.schedule_rounded,
        color: active ? AppColors.successEmerald : AppColors.royalBlue,
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle),
    );
  }
}

void showPrivacyPolicySheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ctx.tr('privacy_policy'),
            style: Theme.of(ctx).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          const _PrivacyPoint(
            icon: Icons.storage_rounded,
            title: '100% Offline Local Vault',
            body:
                'All trips, budgets, expenses, vehicles, receipts, and member settlements stay strictly in your device SQLite database.',
          ),
          const _PrivacyPoint(
            icon: Icons.shield_outlined,
            title: 'Zero Tracking or Analytics SDKs',
            body:
                'TripLedger does not collect telemetry, ad identifiers, or background usage analytics.',
          ),
          const _PrivacyPoint(
            icon: Icons.lock_outline_rounded,
            title: 'Salted SHA-256 Local PIN',
            body:
                'Your optional 4-digit App Lock PIN is hashed with SHA-256 locally and verified offline alongside device biometrics.',
          ),
          const _PrivacyPoint(
            icon: Icons.download_done_rounded,
            title: 'You Own Every Byte',
            body:
                'Export your complete vault as JSON, CSV, Excel, or PDF anytime, and restore offline whenever switching devices.',
          ),
        ],
      ),
    ),
  );
}

class _PrivacyPoint extends StatelessWidget {
  const _PrivacyPoint({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.royalBlue, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(body, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

void showHelpSupportSheet(BuildContext context) {
  const faqs = [
    (
      'How does offline multi-currency conversion work?',
      'Each expense records both original currency and converted amount using customizable Exchange Rates (base INR). You can adjust manual rates anytime in Profile & Settings.',
    ),
    (
      'How do Fuel Logs & Annual Toll Passes calculate trip costs?',
      'Road trips support odometer readings, mileage/L calculations, per-fuel-fill logs, and proportional allocation of Annual Toll Passes across multiple trips.',
    ),
    (
      'How do Group Splits & Settlements stay accurate?',
      'Inside the Travellers tab of any trip, expenses support Equal, Exact, or Percentage splits with minimum-transfer settlement suggestions and recorded payments.',
    ),
    (
      'How do I move my data to another phone offline?',
      'Tap Export Full Backup (JSON) in Profile & Settings, save or share the .json file, then tap Restore From Backup on your new phone.',
    ),
  ];

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ctx.tr('help_support'),
            style: Theme.of(ctx).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: faqs
                  .map(
                    (f) => ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: Text(
                        f.$1,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            f.$2,
                            style: Theme.of(ctx).textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    ),
  );
}
