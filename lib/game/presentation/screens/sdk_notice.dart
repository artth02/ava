import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../presentation/theme/ava_theme.dart';

/// CIG's notice and licence for the Star Citizen SDK, in the order shown.
const kSdkNoticeAssets = [
  'lib/game/data/telemetry/proto/NOTICE',
  'lib/game/data/telemetry/proto/LICENSE',
];

/// What CIG's terms ask a tool to say, with their licence and notice a tap away.
class SdkNotice extends StatelessWidget {
  const SdkNotice({super.key});

  Future<void> _show(BuildContext context) async {
    final bundle = DefaultAssetBundle.of(context);
    final texts = await Future.wait(kSdkNoticeAssets.map(bundle.loadString));
    if (!context.mounted) return;
    final l10n = AppL10n.of(context);
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.liveDataLicence),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: SelectableText(texts.join('\n\n'), style: const TextStyle(fontSize: 12)),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.liveDataLicenceClose)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(l10n.liveDataIndependent, style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
        TextButton(onPressed: () => _show(context), child: Text(l10n.liveDataLicence)),
      ],
    );
  }
}
