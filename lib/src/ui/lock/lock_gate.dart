import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/app_lock.dart';
import '../common/app_icon.dart';
import '../common/context.dart';
import '../common/placeholder_view.dart';

/// Covers [child] while the app is locked, without losing its state.
class LockGate extends ConsumerWidget {
  const LockGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isLocked = ref.watch(appLockProvider);
    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: isLocked,
          child: ExcludeFocus(excluding: isLocked, child: child),
        ),
        if (isLocked) const _LockScreen(),
      ],
    );
  }
}

class _LockScreen extends ConsumerStatefulWidget {
  const _LockScreen();

  @override
  ConsumerState<_LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<_LockScreen> {
  late final AppLifecycleListener _lifecycle;

  AppLock get _lock => ref.read(appLockProvider.notifier);

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _unlockAutomatically);
    final state = WidgetsBinding.instance.lifecycleState;
    if (state == null || state == AppLifecycleState.resumed) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _unlockAutomatically(),
      );
    }
  }

  void _unlockAutomatically() {
    if (mounted) _lock.unlockAutomatically(context.l10n.authenticationReason);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: PlaceholderView(
        leading: Stack(
          clipBehavior: Clip.none,
          children: [
            const AppIcon(size: 76, showShadow: true),
            Positioned(
              right: -6,
              bottom: -6,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                  border: Border.all(color: colorScheme.surface, width: 2.5),
                ),
                child: Icon(
                  Icons.lock_outline_rounded,
                  size: 16,
                  color: colorScheme.onPrimaryContainer,
                ),
              ),
            ),
          ],
        ),
        title: context.l10n.appLocked,
        actions: [
          FilledButton.icon(
            onPressed: () => _lock.unlock(context.l10n.authenticationReason),
            icon: const Icon(Icons.lock_open_rounded),
            label: Text(context.l10n.unlock),
          ),
        ],
      ),
    );
  }
}
