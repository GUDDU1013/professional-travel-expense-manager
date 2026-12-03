import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';

/// Prompts the user to create and confirm a 4-digit offline PIN.
/// Returns `true` if a PIN was saved.
Future<bool> showSetupPinSheet(BuildContext context, WidgetRef ref) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => const _SetupPinSheet(),
  );
  return result ?? false;
}

/// Prompts the user to verify their existing 4-digit PIN (e.g. before disabling App Lock).
Future<bool> showVerifyPinDialog(BuildContext context, WidgetRef ref) async {
  final controller = TextEditingController();
  String? errorText;

  final verified = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('Verify Current PIN'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Enter your 4-digit PIN to confirm this security change.'),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              obscureText: true,
              maxLength: 4,
              autofocus: true,
              decoration: InputDecoration(
                labelText: '4-digit PIN',
                errorText: errorText,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final pin = controller.text.trim();
              final ok = await ref.read(appLockServiceProvider).verifyPin(pin);
              if (ok) {
                if (ctx.mounted) Navigator.of(ctx).pop(true);
              } else {
                setState(() => errorText = 'Incorrect PIN');
              }
            },
            child: const Text('Verify'),
          ),
        ],
      ),
    ),
  );
  controller.dispose();
  return verified ?? false;
}

class _SetupPinSheet extends ConsumerStatefulWidget {
  const _SetupPinSheet();

  @override
  ConsumerState<_SetupPinSheet> createState() => _SetupPinSheetState();
}

class _SetupPinSheetState extends ConsumerState<_SetupPinSheet> {
  final _pinController = TextEditingController();
  final _confirmController = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _pinController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final pin = _pinController.text.trim();
    final confirm = _confirmController.text.trim();
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
      setState(() => _error = 'Enter a valid 4-digit numeric PIN.');
      return;
    }
    if (pin != confirm) {
      setState(() => _error = 'PINs do not match.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    await ref.read(appLockServiceProvider).setPin(pin);
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Set 4-Digit App PIN',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          Text(
            'Your PIN is hashed locally using SHA-256 and never leaves this device.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _pinController,
            keyboardType: TextInputType.number,
            obscureText: true,
            maxLength: 4,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'New 4-Digit PIN',
              prefixIcon: Icon(Icons.pin_rounded),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _confirmController,
            keyboardType: TextInputType.number,
            obscureText: true,
            maxLength: 4,
            decoration: InputDecoration(
              labelText: 'Confirm 4-Digit PIN',
              prefixIcon: const Icon(Icons.verified_user_rounded),
              errorText: _error,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.lock_rounded),
              label: const Text('Save PIN & Enable Lock'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Wraps the application body and enforces local PIN / Biometric unlock
/// whenever [User.appLockEnabled] is enabled and the session is locked.
class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate> {
  final _pinController = TextEditingController();
  bool _biometricAvailable = false;
  bool _checkingBiometric = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _checkBiometric();
  }

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _checkBiometric() async {
    final available =
        await ref.read(appLockServiceProvider).isBiometricAvailable();
    if (mounted) {
      setState(() => _biometricAvailable = available);
    }
  }

  Future<void> _verifyPin() async {
    final pin = _pinController.text.trim();
    if (pin.length != 4) {
      setState(() => _error = 'Enter all 4 digits');
      return;
    }
    final ok = await ref.read(appLockServiceProvider).verifyPin(pin);
    if (!mounted) return;
    if (ok) {
      _pinController.clear();
      setState(() => _error = null);
      ref.read(sessionUnlockedProvider.notifier).state = true;
    } else {
      setState(() => _error = 'Incorrect PIN. Please try again.');
    }
  }

  Future<void> _authenticateBiometric() async {
    if (_checkingBiometric) return;
    setState(() {
      _checkingBiometric = true;
      _error = null;
    });
    final ok =
        await ref.read(appLockServiceProvider).authenticateBiometric();
    if (!mounted) return;
    setState(() => _checkingBiometric = false);
    if (ok) {
      _pinController.clear();
      ref.read(sessionUnlockedProvider.notifier).state = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(primaryUserProvider).valueOrNull;
    final sessionUnlocked = ref.watch(sessionUnlockedProvider);
    final lockEnabled = user?.appLockEnabled ?? false;

    if (!lockEnabled || sessionUnlocked) {
      return widget.child;
    }

    return Overlay(
      initialEntries: [
        OverlayEntry(
          builder: (context) => Scaffold(
            body: Container(
              decoration: const BoxDecoration(gradient: AppColors.heroGradient),
              child: SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 380),
                      child: Card(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 60,
                                height: 60,
                                decoration: BoxDecoration(
                                  gradient: AppColors.heroGradient,
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: const Icon(
                                  Icons.lock_rounded,
                                  color: Colors.white,
                                  size: 30,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                context.tr('unlock_app'),
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                context.tr('enter_pin'),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              const SizedBox(height: 20),
                              TextField(
                                controller: _pinController,
                                keyboardType: TextInputType.number,
                                obscureText: true,
                                maxLength: 4,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 8,
                                ),
                                onSubmitted: (_) => _verifyPin(),
                                decoration: InputDecoration(
                                  hintText: '••••',
                                  errorText: _error,
                                  prefixIcon: const Icon(Icons.pin_rounded),
                                ),
                              ),
                              const SizedBox(height: 14),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton(
                                  onPressed: _verifyPin,
                                  child: Text(context.tr('unlock_app')),
                                ),
                              ),
                              if (_biometricAvailable) ...[
                                const SizedBox(height: 10),
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton.icon(
                                    onPressed: _checkingBiometric
                                        ? null
                                        : _authenticateBiometric,
                                    icon: const Icon(Icons.fingerprint_rounded),
                                    label: Text(context.tr('use_biometric')),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
