import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/colors.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../shared/widgets/widgets.dart';

/// What the app does and does not do with data.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  static const _points = [
    (Icons.wifi_off_rounded, 'Works offline', 'Lachesis never needs the internet. There are no servers to send anything to.'),
    (Icons.person_off_rounded, 'No account', 'No sign-in, no email, no phone number.'),
    (Icons.visibility_off_rounded, 'Nothing collected', 'No analytics, no ads, no crash reports unless you send one yourself.'),
    (Icons.phone_android_rounded, 'Stays on this phone', 'Entries and photos live in the app’s private storage. Backups go where you choose.'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.scheme;
    return LachesisScaffold(
      header: LachesisHeader(title: 'Privacy', onBack: () => context.pop()),
      body: ListView(
        padding: EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 0, LachesisSpace.screenMargin, LachesisSpace.xl + MediaQuery.viewPaddingOf(context).bottom),
        children: [
          LachesisScaffold.gap(),
          for (final p in _points)
            Padding(
              padding: const EdgeInsets.only(bottom: LachesisSpace.xl),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: c.secondaryContainer, borderRadius: LachesisShape.mediumR),
                    child: Icon(p.$1, size: 22, color: c.onSecondaryContainer),
                  ),
                  const SizedBox(width: LachesisSpace.lg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.$2, style: LachesisType.title.copyWith(color: c.onSurface)),
                        Text(p.$3, style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
