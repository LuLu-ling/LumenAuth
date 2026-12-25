import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/app_lock.dart';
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
  Widget build(BuildContext context) => Scaffold(
    body: PlaceholderView(
      icon: Icons.lock_outline,
      title: context.l10n.appLocked,
      actions: [
        FilledButton.icon(
          onPressed: () => _lock.unlock(context.l10n.authenticationReason),
          icon: const Icon(Icons.lock_open),
          label: Text(context.l10n.unlock),
        ),
      ],
    ),
  );
}
