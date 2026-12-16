import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/theme/colors.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../shared/widgets/widgets.dart';
import 'app_mark.dart';

/// App version, read once.
final appVersionProvider = FutureProvider<String>((ref) async {
  try {
    return (await PackageInfo.fromPlatform()).version;
  } catch (_) {
    return '1.0.0';
  }
});

/// Version, the name, the family, licences.
class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.scheme;
    final tint = context.colors;
    final version = ref.watch(appVersionProvider).valueOrNull ?? '1.0.0';
    Widget dot(String name, IconData icon) => Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: tint.tile(name).$1, borderRadius: LachesisShape.mediumR),
          child: Icon(icon, size: 22, color: tint.tile(name).$2),
        );
    final prose = LachesisType.body.copyWith(height: 26 / 16);
    return LachesisScaffold(
      header: LachesisHeader(title: 'About', onBack: () => context.pop()),
      body: ListView(
        padding: EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 0, LachesisSpace.screenMargin, LachesisSpace.xl + MediaQuery.viewPaddingOf(context).bottom),
        children: [
          LachesisScaffold.gap(),
          const SizedBox(height: LachesisSpace.sm),
          const Center(child: AppMark(size: 88)),
          const SizedBox(height: LachesisSpace.md),
          Text('Lachesis', textAlign: TextAlign.center, style: LachesisType.number.copyWith(color: c.onSurface)),
          Text('Version $version', textAlign: TextAlign.center, style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant)),
          const SizedBox(height: LachesisSpace.xl),
          const ThreadProgress(percent: 100, knots: [10, 25, 40, 55, 70], endKnot: true),
          const SizedBox(height: LachesisSpace.xl),
          Text.rich(
            TextSpan(children: [
              const TextSpan(text: 'In Greek myth, three sisters spin, measure and cut the thread of every life. '),
              const TextSpan(text: 'Lachesis', style: TextStyle(fontWeight: FontWeight.w700)),
              const TextSpan(text: ' is the one who measures it, with her rod.'),
            ]),
            style: prose.copyWith(color: c.onSurface),
          ),
          const SizedBox(height: LachesisSpace.lg),
          Text(
            'Her sisters, the Horae, keep the hours. Our clock app is named after them. Horae keeps the hours; Lachesis measures what you do with them.',
            style: prose.copyWith(color: c.onSurfaceVariant),
          ),
          const SizedBox(height: LachesisSpace.xl),
          const SectionHeader(label: 'The family'),
          LachesisGroup(children: [
            LachesisRow(leading: dot('blue', Icons.account_balance_wallet_rounded), title: 'Kuber', subtitle: 'Expense manager'),
            LachesisRow(leading: dot('amber', Icons.schedule_rounded), title: 'Horae', subtitle: 'Clock'),
            LachesisRow(leading: dot('teal', Icons.menu_book_rounded), title: 'Mull', subtitle: 'Dictionary'),
          ]),
          const SizedBox(height: LachesisSpace.xl),
          LachesisGroup(children: [
            LachesisRow(
              title: 'Open-source licences',
              chevron: true,
              onTap: () => showLicensePage(context: context, applicationName: 'Lachesis', applicationVersion: version),
            ),
          ]),
        ],
      ),
    );
  }
}
