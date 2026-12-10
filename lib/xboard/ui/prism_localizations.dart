import 'package:fl_clash/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:prism_ui/l10n.dart';

class LemonPrismLocalizationsDelegate
    extends LocalizationsDelegate<UiLocalizations> {
  const LemonPrismLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      AppLocalizations.delegate.isSupported(locale);

  @override
  Future<UiLocalizations> load(Locale locale) async {
    final material = await GlobalMaterialLocalizations.delegate.load(locale);
    return _LemonPrismLocalizations(material);
  }

  @override
  bool shouldReload(LemonPrismLocalizationsDelegate old) => false;
}

class _LemonPrismLocalizations extends UiLocalizations {
  _LemonPrismLocalizations(this.material);

  final MaterialLocalizations material;
  AppLocalizations get app => AppLocalizations.current;

  @override
  String get back => material.backButtonTooltip;
  @override
  String get cancel => app.cancel;
  @override
  String get clearSearch => material.clearButtonTooltip;
  @override
  String get close => app.close;
  @override
  String get copy => app.copy;
  @override
  String get cut => app.cut;
  @override
  String get dialog => material.alertDialogLabel;
  @override
  String get hidePassword => app.lemonHidePassword;
  @override
  String get more => app.more;
  @override
  String get noSearchResults => app.lemonNoSearchResults;
  @override
  String get paste => app.paste;
  @override
  String get reset => app.reset;
  @override
  String get select => app.lemonSelect;
  @override
  String get search => app.search;
  @override
  String get selectAll => app.selectAll;
  @override
  String get showLess => material.expandedIconTapHint;
  @override
  String get showMore => material.collapsedIconTapHint;
  @override
  String get showPassword => app.lemonShowPassword;
  @override
  String get sort => app.sort;
  @override
  String get submit => app.submit;
}
