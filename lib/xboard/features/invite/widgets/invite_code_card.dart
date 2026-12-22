import 'package:fl_clash/common/app_localizations.dart';
import 'package:fl_clash/xboard/features/invite/providers/invite_provider.dart';
import 'package:fl_clash/xboard/utils/xboard_notification.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class InviteCodeCard extends ConsumerWidget {
  const InviteCodeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(inviteProvider);
    final codes = state.inviteData?.codes ?? const [];
    final code = codes.isEmpty ? null : codes.first.code;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Text(
                currentAppLocalizations.xboardInviteCode,
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: 16),
              if (code != null) ...[
                SelectableText(code, style: textTheme.headlineSmall),
                const SizedBox(height: 16),
                FilledButton.icon(
                  icon: const Icon(Icons.copy_outlined),
                  label: Text(currentAppLocalizations.copy),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: code));
                    if (context.mounted) {
                      XBoardNotification.showSuccess(
                        currentAppLocalizations.copiedToClipboard,
                      );
                    }
                  },
                ),
              ] else if (state.isLoading || state.isGenerating) ...[
                const CircularProgressIndicator(),
                const SizedBox(height: 12),
                Text(currentAppLocalizations.generatingInviteCode),
              ] else
                Text(currentAppLocalizations.inviteCodeGenFailed),
            ],
          ),
        ),
      ),
    );
  }
}
