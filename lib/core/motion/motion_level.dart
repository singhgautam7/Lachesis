import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How much Lachesis moves.
enum MotionLevel { expressive, subtle, off }

/// The user's "Reduce motion" setting. Settings writes it, prefs load it.
final reduceMotionProvider = StateProvider<bool>((ref) => false);

/// Set once from the device check (low RAM phone). Counts as Subtle.
final lowRamProvider = StateProvider<bool>((ref) => false);

/// Level from the user flag and the device. The phone's Remove animations is
/// not visible here (it lives in MediaQuery); [MotionHost] adds it.
final motionLevelProvider = Provider<MotionLevel>(
  (ref) => resolveMotionLevel(userOff: ref.watch(reduceMotionProvider), lowRam: ref.watch(lowRamProvider)),
);

/// Off when the phone or the user asks, Subtle on a low RAM phone, else
/// Expressive.
MotionLevel resolveMotionLevel({bool systemOff = false, bool userOff = false, bool lowRam = false}) {
  if (systemOff || userOff) return MotionLevel.off;
  return lowRam ? MotionLevel.subtle : MotionLevel.expressive;
}

/// True when the phone asks for no animation: Remove animations
/// (`disableAnimations`) or an accessibility navigation service.
bool systemMotionOff(BuildContext context) =>
    (MediaQuery.maybeDisableAnimationsOf(context) ?? false) || (MediaQuery.maybeAccessibleNavigationOf(context) ?? false);

/// Puts the level above the router. Sits inside MaterialApp.builder (needs
/// MediaQuery) and a ProviderScope.
class MotionHost extends ConsumerWidget {
  const MotionHost({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final off = systemMotionOff(context);
    final level = resolveMotionLevel(systemOff: off, userOff: ref.watch(reduceMotionProvider), lowRam: ref.watch(lowRamProvider));
    return MotionScope(level: level, systemOff: off, child: child);
  }
}

/// The level for everything below it. [LachesisMotion.levelOf] reads it.
/// Rebuilds dependants only when the level changes.
class MotionScope extends InheritedWidget {
  const MotionScope({super.key, required this.level, required this.systemOff, required super.child});

  /// Effective level (already Off when [systemOff]).
  final MotionLevel level;

  /// The phone's Remove animations (or accessibility navigation) is on.
  final bool systemOff;

  static MotionScope? maybeOf(BuildContext c) => c.dependOnInheritedWidgetOfExactType<MotionScope>();

  @override
  bool updateShouldNotify(MotionScope old) => old.level != level || old.systemOff != systemOff;
}
