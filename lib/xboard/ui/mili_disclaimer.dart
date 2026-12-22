import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/state.dart';
import 'package:flutter/material.dart';

Future<bool> requestMiliDisclaimerConsent() async {
  final context = globalState.navigatorKey.currentContext;
  if (context == null) return false;
  final accepted = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) {
      final labels = AppLocalizations.of(context);
      return AlertDialog(
        title: Text(labels.disclaimer),
        content: SelectableText(labels.miliDisclaimerDescription),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(labels.exit),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(labels.agree),
          ),
        ],
      );
    },
  );
  return accepted == true;
}
