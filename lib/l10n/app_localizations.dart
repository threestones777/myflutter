// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh'),
  ];

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @languageSheetDesc.
  ///
  /// In en, this message translates to:
  /// **'Text and date formats update after switching'**
  String get languageSheetDesc;

  /// No description provided for @languageZhMeta.
  ///
  /// In en, this message translates to:
  /// **'Simplified'**
  String get languageZhMeta;

  /// No description provided for @languageSwitched.
  ///
  /// In en, this message translates to:
  /// **'Language switched to {language}'**
  String languageSwitched(Object language);

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @chinese.
  ///
  /// In en, this message translates to:
  /// **'Chinese'**
  String get chinese;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @themeModeTitle.
  ///
  /// In en, this message translates to:
  /// **'Display mode'**
  String get themeModeTitle;

  /// No description provided for @themeAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get themeAuto;

  /// No description provided for @themeDay.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get themeDay;

  /// No description provided for @themeNight.
  ///
  /// In en, this message translates to:
  /// **'Night'**
  String get themeNight;

  /// No description provided for @themeDayThemes.
  ///
  /// In en, this message translates to:
  /// **'Day themes'**
  String get themeDayThemes;

  /// No description provided for @themeNightThemes.
  ///
  /// In en, this message translates to:
  /// **'Night themes'**
  String get themeNightThemes;

  /// No description provided for @themeActiveAutoSubtitle.
  ///
  /// In en, this message translates to:
  /// **'All themes · Following system (active: {mode})'**
  String themeActiveAutoSubtitle(Object mode);

  /// No description provided for @themeActiveDaySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Day theme · Active'**
  String get themeActiveDaySubtitle;

  /// No description provided for @themeActiveNightSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Night theme · Active'**
  String get themeActiveNightSubtitle;

  /// No description provided for @themeApplied.
  ///
  /// In en, this message translates to:
  /// **'Applied “{name}” · {group}'**
  String themeApplied(Object group, Object name);

  /// No description provided for @themeModeAutoToast.
  ///
  /// In en, this message translates to:
  /// **'Showing all themes, following system appearance'**
  String get themeModeAutoToast;

  /// No description provided for @themeModeDayToast.
  ///
  /// In en, this message translates to:
  /// **'Showing day themes only'**
  String get themeModeDayToast;

  /// No description provided for @themeModeNightToast.
  ///
  /// In en, this message translates to:
  /// **'Showing night themes only'**
  String get themeModeNightToast;

  /// No description provided for @themeResetDefaults.
  ///
  /// In en, this message translates to:
  /// **'Restore defaults'**
  String get themeResetDefaults;

  /// No description provided for @themeResetDone.
  ///
  /// In en, this message translates to:
  /// **'Default theme restored'**
  String get themeResetDone;

  /// No description provided for @themeTokenMain.
  ///
  /// In en, this message translates to:
  /// **'Main'**
  String get themeTokenMain;

  /// No description provided for @themeTokenAccent.
  ///
  /// In en, this message translates to:
  /// **'Accent'**
  String get themeTokenAccent;

  /// No description provided for @themeTokenBg.
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get themeTokenBg;

  /// No description provided for @themeTokenText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get themeTokenText;

  /// No description provided for @themeHexCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied {hex}'**
  String themeHexCopied(Object hex);

  /// No description provided for @themeRatioBodyBg.
  ///
  /// In en, this message translates to:
  /// **'Text/BG'**
  String get themeRatioBodyBg;

  /// No description provided for @themeRatioBodyCard.
  ///
  /// In en, this message translates to:
  /// **'Text/Card'**
  String get themeRatioBodyCard;

  /// No description provided for @themeRatioOnMain.
  ///
  /// In en, this message translates to:
  /// **'On main'**
  String get themeRatioOnMain;

  /// No description provided for @themeContrastLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get themeContrastLow;

  /// No description provided for @themeFootnote.
  ///
  /// In en, this message translates to:
  /// **'Themes only change colors and wallpaper, not layout, font size, or icon meaning; tap a color value to copy it.'**
  String get themeFootnote;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @settingsSheetHint.
  ///
  /// In en, this message translates to:
  /// **'Language, theme and exit'**
  String get settingsSheetHint;

  /// No description provided for @exitApp.
  ///
  /// In en, this message translates to:
  /// **'Exit'**
  String get exitApp;

  /// No description provided for @confirmExit.
  ///
  /// In en, this message translates to:
  /// **'Confirm exit'**
  String get confirmExit;

  /// No description provided for @exitQuestion.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to exit the app?'**
  String get exitQuestion;

  /// No description provided for @callBlocker.
  ///
  /// In en, this message translates to:
  /// **'Call blocker'**
  String get callBlocker;

  /// No description provided for @callBlockerAndroidOnly.
  ///
  /// In en, this message translates to:
  /// **'Call blocking is available on Android 10 and later (SIM calls).'**
  String get callBlockerAndroidOnly;

  /// No description provided for @callBlockerLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read call blocker settings.'**
  String get callBlockerLoadFailed;

  /// No description provided for @callBlockerRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get callBlockerRetry;

  /// No description provided for @callBlockerRoleMissing.
  ///
  /// In en, this message translates to:
  /// **'Call screening is not authorized'**
  String get callBlockerRoleMissing;

  /// No description provided for @callBlockerRoleHeld.
  ///
  /// In en, this message translates to:
  /// **'Call screening authorized'**
  String get callBlockerRoleHeld;

  /// No description provided for @callBlockerRoleRevoked.
  ///
  /// In en, this message translates to:
  /// **'Call screening authorization was lost. Re-authorize to keep blocking calls.'**
  String get callBlockerRoleRevoked;

  /// No description provided for @callBlockerEnableHint.
  ///
  /// In en, this message translates to:
  /// **'Android asks for call screening permission when you turn this on. It keeps working after you leave this screen.'**
  String get callBlockerEnableHint;

  /// No description provided for @callBlockerPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Saved contacts always ring. All matching happens on this device.'**
  String get callBlockerPrivacy;

  /// No description provided for @callBlockerFailOpen.
  ///
  /// In en, this message translates to:
  /// **'Calls are allowed if rules cannot be read or time out.'**
  String get callBlockerFailOpen;

  /// No description provided for @callBlockerMatchOrder.
  ///
  /// In en, this message translates to:
  /// **'Match order: whitelist → full number → prefixes → city.'**
  String get callBlockerMatchOrder;

  /// No description provided for @callBlockerRoleDenied.
  ///
  /// In en, this message translates to:
  /// **'Call screening was not authorized, so blocking stays off.'**
  String get callBlockerRoleDenied;

  /// No description provided for @callBlockerRoleFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not request call screening permission. Try again.'**
  String get callBlockerRoleFailed;

  /// No description provided for @callBlockerRoleUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This device does not provide the call screening role.'**
  String get callBlockerRoleUnavailable;

  /// No description provided for @callBlockerSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save rules. Try again.'**
  String get callBlockerSaveFailed;

  /// No description provided for @callBlockerSettings.
  ///
  /// In en, this message translates to:
  /// **'Default apps settings'**
  String get callBlockerSettings;

  /// No description provided for @callBlockerReauthorize.
  ///
  /// In en, this message translates to:
  /// **'Re-authorize'**
  String get callBlockerReauthorize;

  /// No description provided for @callBlockerRoleRevokeTitle.
  ///
  /// In en, this message translates to:
  /// **'Revoke authorization'**
  String get callBlockerRoleRevokeTitle;

  /// No description provided for @callBlockerRoleRevokeBodyCall.
  ///
  /// In en, this message translates to:
  /// **'Apps cannot revoke the call screening role themselves. In Settings → Default apps, set the Caller ID & spam app to None or another app. Turning off the switch above also stops blocking.'**
  String get callBlockerRoleRevokeBodyCall;

  /// No description provided for @callBlockerRoleRevokeBodySms.
  ///
  /// In en, this message translates to:
  /// **'Apps cannot revoke the default SMS app role themselves. In Settings → Default apps, choose another SMS app. Turning off the switch above also stops message blocking.'**
  String get callBlockerRoleRevokeBodySms;

  /// No description provided for @callBlockerNumbersTab.
  ///
  /// In en, this message translates to:
  /// **'Segments'**
  String get callBlockerNumbersTab;

  /// No description provided for @callBlockerPrefixes.
  ///
  /// In en, this message translates to:
  /// **'Custom prefixes'**
  String get callBlockerPrefixes;

  /// No description provided for @callBlockerPrefixesHint.
  ///
  /// In en, this message translates to:
  /// **'Matches numbers that start with these digits. Enter 2–10 digits, for example 17, 400 or 95.'**
  String get callBlockerPrefixesHint;

  /// No description provided for @callBlockerAddPrefix.
  ///
  /// In en, this message translates to:
  /// **'Add prefix'**
  String get callBlockerAddPrefix;

  /// No description provided for @callBlockerPrefixInputHint.
  ///
  /// In en, this message translates to:
  /// **'Digits only, for example 17 or 400'**
  String get callBlockerPrefixInputHint;

  /// No description provided for @callBlockerPrefixInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a prefix with 2–10 digits.'**
  String get callBlockerPrefixInvalid;

  /// No description provided for @callBlockerPrefixDuplicate.
  ///
  /// In en, this message translates to:
  /// **'This prefix is already in the list.'**
  String get callBlockerPrefixDuplicate;

  /// No description provided for @callBlockerNoPrefixes.
  ///
  /// In en, this message translates to:
  /// **'No prefixes added yet.'**
  String get callBlockerNoPrefixes;

  /// No description provided for @callBlockerExactNumbers.
  ///
  /// In en, this message translates to:
  /// **'Full numbers'**
  String get callBlockerExactNumbers;

  /// No description provided for @callBlockerExactHint.
  ///
  /// In en, this message translates to:
  /// **'Matches the complete number, for example 10016.'**
  String get callBlockerExactHint;

  /// No description provided for @callBlockerAddNumber.
  ///
  /// In en, this message translates to:
  /// **'Add number'**
  String get callBlockerAddNumber;

  /// No description provided for @callBlockerNumberInputHint.
  ///
  /// In en, this message translates to:
  /// **'Accepts +86, spaces and hyphens'**
  String get callBlockerNumberInputHint;

  /// No description provided for @callBlockerNumberInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid number with 3–15 digits.'**
  String get callBlockerNumberInvalid;

  /// No description provided for @callBlockerNumberDuplicate.
  ///
  /// In en, this message translates to:
  /// **'This number is already in the list.'**
  String get callBlockerNumberDuplicate;

  /// No description provided for @callBlockerNoNumbers.
  ///
  /// In en, this message translates to:
  /// **'No numbers added yet.'**
  String get callBlockerNoNumbers;

  /// No description provided for @callBlockerCities.
  ///
  /// In en, this message translates to:
  /// **'Cities'**
  String get callBlockerCities;

  /// No description provided for @callBlockerCitiesHint.
  ///
  /// In en, this message translates to:
  /// **'Matches the number\'s registered location, not the caller\'s current city. Mobile numbers use the first 7 digits; landlines use the area code.'**
  String get callBlockerCitiesHint;

  /// No description provided for @callBlockerCitySearch.
  ///
  /// In en, this message translates to:
  /// **'Search city or province'**
  String get callBlockerCitySearch;

  /// No description provided for @callBlockerCityMobile.
  ///
  /// In en, this message translates to:
  /// **'Mobile'**
  String get callBlockerCityMobile;

  /// No description provided for @callBlockerCityLandline.
  ///
  /// In en, this message translates to:
  /// **'Landline'**
  String get callBlockerCityLandline;

  /// No description provided for @callBlockerCitySelected.
  ///
  /// In en, this message translates to:
  /// **'Selected cities'**
  String get callBlockerCitySelected;

  /// No description provided for @callBlockerCityClear.
  ///
  /// In en, this message translates to:
  /// **'Clear city rules'**
  String get callBlockerCityClear;

  /// No description provided for @callBlockerCityClearConfirm.
  ///
  /// In en, this message translates to:
  /// **'Clear all selected city rules?'**
  String get callBlockerCityClearConfirm;

  /// No description provided for @callBlockerCityNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No matching cities.'**
  String get callBlockerCityNoMatches;

  /// No description provided for @callBlockerCityDataMissing.
  ///
  /// In en, this message translates to:
  /// **'City data could not be loaded.'**
  String get callBlockerCityDataMissing;

  /// No description provided for @callBlockerCityUnknown.
  ///
  /// In en, this message translates to:
  /// **'If the location is unknown, other enabled rules still apply.'**
  String get callBlockerCityUnknown;

  /// No description provided for @callBlockerDataCredit.
  ///
  /// In en, this message translates to:
  /// **'Location data: {source} · {version} · {license}'**
  String callBlockerDataCredit(Object license, Object source, Object version);

  /// No description provided for @callBlockerWhitelist.
  ///
  /// In en, this message translates to:
  /// **'Whitelist'**
  String get callBlockerWhitelist;

  /// No description provided for @callBlockerWhitelistAdd.
  ///
  /// In en, this message translates to:
  /// **'Add whitelisted number'**
  String get callBlockerWhitelistAdd;

  /// No description provided for @callBlockerWhitelistHint.
  ///
  /// In en, this message translates to:
  /// **'Whitelisted numbers always ring, ahead of every blocking rule.'**
  String get callBlockerWhitelistHint;

  /// No description provided for @callBlockerWhitelistEmpty.
  ///
  /// In en, this message translates to:
  /// **'No whitelisted numbers yet.'**
  String get callBlockerWhitelistEmpty;

  /// No description provided for @callBlockerLog.
  ///
  /// In en, this message translates to:
  /// **'Block log'**
  String get callBlockerLog;

  /// No description provided for @callBlockerLogTab.
  ///
  /// In en, this message translates to:
  /// **'Log'**
  String get callBlockerLogTab;

  /// No description provided for @callBlockerLogEmpty.
  ///
  /// In en, this message translates to:
  /// **'No blocked calls yet.'**
  String get callBlockerLogEmpty;

  /// No description provided for @callBlockerLogClear.
  ///
  /// In en, this message translates to:
  /// **'Clear log'**
  String get callBlockerLogClear;

  /// No description provided for @callBlockerLogClearConfirm.
  ///
  /// In en, this message translates to:
  /// **'Clear all blocked-call records?'**
  String get callBlockerLogClearConfirm;

  /// No description provided for @callBlockerLogCleared.
  ///
  /// In en, this message translates to:
  /// **'Block log cleared.'**
  String get callBlockerLogCleared;

  /// No description provided for @callBlockerLogRuleExact.
  ///
  /// In en, this message translates to:
  /// **'Full number'**
  String get callBlockerLogRuleExact;

  /// No description provided for @callBlockerLogRuleSegment17x.
  ///
  /// In en, this message translates to:
  /// **'17x prefix'**
  String get callBlockerLogRuleSegment17x;

  /// No description provided for @callBlockerLogRule400.
  ///
  /// In en, this message translates to:
  /// **'400 number'**
  String get callBlockerLogRule400;

  /// No description provided for @callBlockerLogRulePrefix.
  ///
  /// In en, this message translates to:
  /// **'Number prefix'**
  String get callBlockerLogRulePrefix;

  /// No description provided for @callBlockerLogRuleCityMobile.
  ///
  /// In en, this message translates to:
  /// **'City · Mobile'**
  String get callBlockerLogRuleCityMobile;

  /// No description provided for @callBlockerLogRuleCityLandline.
  ///
  /// In en, this message translates to:
  /// **'City · Landline'**
  String get callBlockerLogRuleCityLandline;

  /// No description provided for @callBlockerLogRuleSmsKeyword.
  ///
  /// In en, this message translates to:
  /// **'Keyword'**
  String get callBlockerLogRuleSmsKeyword;

  /// No description provided for @callBlockerLogDetail.
  ///
  /// In en, this message translates to:
  /// **'Matched: {detail}'**
  String callBlockerLogDetail(Object detail);

  /// No description provided for @callBlockerRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get callBlockerRefresh;

  /// No description provided for @callBlockerRemoveRuleTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove rule'**
  String get callBlockerRemoveRuleTitle;

  /// No description provided for @callBlockerRemoveRuleConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove “{value}”?'**
  String callBlockerRemoveRuleConfirm(Object value);

  /// No description provided for @callBlockerModeCall.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get callBlockerModeCall;

  /// No description provided for @callBlockerModeSms.
  ///
  /// In en, this message translates to:
  /// **'SMS'**
  String get callBlockerModeSms;

  /// No description provided for @callBlockerSmsRoleHeld.
  ///
  /// In en, this message translates to:
  /// **'Default SMS app authorized'**
  String get callBlockerSmsRoleHeld;

  /// No description provided for @callBlockerSmsRoleMissing.
  ///
  /// In en, this message translates to:
  /// **'Not the default SMS app'**
  String get callBlockerSmsRoleMissing;

  /// No description provided for @callBlockerSmsRoleDenied.
  ///
  /// In en, this message translates to:
  /// **'The app is not the default SMS app, so SMS blocking stays inactive.'**
  String get callBlockerSmsRoleDenied;

  /// No description provided for @callBlockerSmsRoleBody.
  ///
  /// In en, this message translates to:
  /// **'Android only lets the default SMS app block messages. Once set as default, matching messages are dropped and logged; all other messages are saved and notified as usual. MMS is not supported yet.'**
  String get callBlockerSmsRoleBody;

  /// No description provided for @callBlockerSmsRoleAction.
  ///
  /// In en, this message translates to:
  /// **'Set as default SMS app'**
  String get callBlockerSmsRoleAction;

  /// No description provided for @callBlockerSmsRoleUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This device does not provide the SMS app role.'**
  String get callBlockerSmsRoleUnavailable;

  /// No description provided for @callBlockerSmsSharedRules.
  ///
  /// In en, this message translates to:
  /// **'SMS shares the prefix, full-number and whitelist rules with calls. City rules apply to calls only.'**
  String get callBlockerSmsSharedRules;

  /// No description provided for @callBlockerSmsMatchOrder.
  ///
  /// In en, this message translates to:
  /// **'SMS match order: whitelist → full number → prefixes → keywords.'**
  String get callBlockerSmsMatchOrder;

  /// No description provided for @callBlockerKeywords.
  ///
  /// In en, this message translates to:
  /// **'Blocked keywords'**
  String get callBlockerKeywords;

  /// No description provided for @callBlockerKeywordsTab.
  ///
  /// In en, this message translates to:
  /// **'Keywords'**
  String get callBlockerKeywordsTab;

  /// No description provided for @callBlockerKeywordsHint.
  ///
  /// In en, this message translates to:
  /// **'Blocks any message that contains one of these keywords, for example “拒收请回复R” in marketing texts.'**
  String get callBlockerKeywordsHint;

  /// No description provided for @callBlockerAddKeyword.
  ///
  /// In en, this message translates to:
  /// **'Add keyword'**
  String get callBlockerAddKeyword;

  /// No description provided for @callBlockerKeywordInputHint.
  ///
  /// In en, this message translates to:
  /// **'For example 拒收请回复R'**
  String get callBlockerKeywordInputHint;

  /// No description provided for @callBlockerKeywordInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a keyword with 1–30 characters.'**
  String get callBlockerKeywordInvalid;

  /// No description provided for @callBlockerKeywordDuplicate.
  ///
  /// In en, this message translates to:
  /// **'This keyword is already in the list.'**
  String get callBlockerKeywordDuplicate;

  /// No description provided for @callBlockerNoKeywords.
  ///
  /// In en, this message translates to:
  /// **'No keywords added yet.'**
  String get callBlockerNoKeywords;

  /// No description provided for @callBlockerSmsLogEmpty.
  ///
  /// In en, this message translates to:
  /// **'No blocked messages yet.'**
  String get callBlockerSmsLogEmpty;

  /// No description provided for @callBlockerSmsLogClearConfirm.
  ///
  /// In en, this message translates to:
  /// **'Clear all blocked-message records?'**
  String get callBlockerSmsLogClearConfirm;

  /// No description provided for @callBlockerSmsContentTitle.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get callBlockerSmsContentTitle;

  /// No description provided for @callBlockerSmsContentHint.
  ///
  /// In en, this message translates to:
  /// **'Long-press a record to read the full message.'**
  String get callBlockerSmsContentHint;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @greetingLateNight.
  ///
  /// In en, this message translates to:
  /// **'It\'s late — time to rest'**
  String get greetingLateNight;

  /// No description provided for @greetingMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning, {name}'**
  String greetingMorning(Object name);

  /// No description provided for @greetingNoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon, {name}'**
  String greetingNoon(Object name);

  /// No description provided for @greetingAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon, {name}'**
  String greetingAfternoon(Object name);

  /// No description provided for @greetingEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening, {name}'**
  String greetingEvening(Object name);

  /// No description provided for @splashDate.
  ///
  /// In en, this message translates to:
  /// **'{weekday}, {date}'**
  String splashDate(Object date, Object weekday);

  /// No description provided for @splashDateLunar.
  ///
  /// In en, this message translates to:
  /// **'{weekday}, {date} · Lunar {lunar}'**
  String splashDateLunar(Object date, Object lunar, Object weekday);

  /// No description provided for @splashBlessingLabel.
  ///
  /// In en, this message translates to:
  /// **'TODAY’S BLESSING'**
  String get splashBlessingLabel;

  /// No description provided for @splashDayPill.
  ///
  /// In en, this message translates to:
  /// **'Day {day} of {year}'**
  String splashDayPill(Object day, Object year);

  /// No description provided for @splashCountdown.
  ///
  /// In en, this message translates to:
  /// **'{days} day(s) to New Year'**
  String splashCountdown(Object days);

  /// No description provided for @networkControl.
  ///
  /// In en, this message translates to:
  /// **'Network control'**
  String get networkControl;

  /// No description provided for @networkBlock.
  ///
  /// In en, this message translates to:
  /// **'Block internet access'**
  String get networkBlock;

  /// No description provided for @networkAllow.
  ///
  /// In en, this message translates to:
  /// **'Internet allowed'**
  String get networkAllow;

  /// No description provided for @networkUserApps.
  ///
  /// In en, this message translates to:
  /// **'Uninstallable apps'**
  String get networkUserApps;

  /// No description provided for @networkSystemApps.
  ///
  /// In en, this message translates to:
  /// **'System apps'**
  String get networkSystemApps;

  /// No description provided for @networkAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get networkAll;

  /// No description provided for @networkData.
  ///
  /// In en, this message translates to:
  /// **'Data'**
  String get networkData;

  /// No description provided for @networkWifi.
  ///
  /// In en, this message translates to:
  /// **'WLAN'**
  String get networkWifi;

  /// No description provided for @networkAppsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} apps · {restricted} restricted'**
  String networkAppsCount(Object count, Object restricted);

  /// No description provided for @networkFilterData.
  ///
  /// In en, this message translates to:
  /// **'Data restricted'**
  String get networkFilterData;

  /// No description provided for @networkFilterWifi.
  ///
  /// In en, this message translates to:
  /// **'WLAN restricted'**
  String get networkFilterWifi;

  /// No description provided for @networkSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search app names'**
  String get networkSearchHint;

  /// No description provided for @networkEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No matching apps'**
  String get networkEmptyTitle;

  /// No description provided for @networkEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Try another name or clear the filters'**
  String get networkEmptyHint;

  /// No description provided for @networkHint.
  ///
  /// In en, this message translates to:
  /// **'After you turn off a permission, the app cannot send or receive data on that network.'**
  String get networkHint;

  /// No description provided for @networkMobileData.
  ///
  /// In en, this message translates to:
  /// **'Mobile data'**
  String get networkMobileData;

  /// No description provided for @networkMobileDataHint.
  ///
  /// In en, this message translates to:
  /// **'Use cellular networks'**
  String get networkMobileDataHint;

  /// No description provided for @networkWifiHint.
  ///
  /// In en, this message translates to:
  /// **'Use wireless networks'**
  String get networkWifiHint;

  /// No description provided for @networkBackgroundData.
  ///
  /// In en, this message translates to:
  /// **'Background data'**
  String get networkBackgroundData;

  /// No description provided for @networkBackgroundDataHint.
  ///
  /// In en, this message translates to:
  /// **'Allow internet access in the background'**
  String get networkBackgroundDataHint;

  /// No description provided for @networkRoamingData.
  ///
  /// In en, this message translates to:
  /// **'Roaming data'**
  String get networkRoamingData;

  /// No description provided for @networkRoamingDataHint.
  ///
  /// In en, this message translates to:
  /// **'Allow data while roaming abroad'**
  String get networkRoamingDataHint;

  /// No description provided for @networkRestoreDefaults.
  ///
  /// In en, this message translates to:
  /// **'Restore defaults'**
  String get networkRestoreDefaults;

  /// No description provided for @networkRestoredDefaults.
  ///
  /// In en, this message translates to:
  /// **'Default permissions restored'**
  String get networkRestoredDefaults;

  /// No description provided for @networkSearch.
  ///
  /// In en, this message translates to:
  /// **'Search apps'**
  String get networkSearch;

  /// No description provided for @networkNoApps.
  ///
  /// In en, this message translates to:
  /// **'No apps to show'**
  String get networkNoApps;

  /// No description provided for @networkInterrupted.
  ///
  /// In en, this message translates to:
  /// **'Network control was interrupted. Restore saved rules to resume.'**
  String get networkInterrupted;

  /// No description provided for @networkRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore rules'**
  String get networkRestore;

  /// No description provided for @networkSettings.
  ///
  /// In en, this message translates to:
  /// **'VPN settings'**
  String get networkSettings;

  /// No description provided for @networkLockdown.
  ///
  /// In en, this message translates to:
  /// **'Turn off “Block connections without VPN” in Android settings to allow other apps to connect.'**
  String get networkLockdown;

  /// No description provided for @networkPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'VPN permission was not granted.'**
  String get networkPermissionDenied;

  /// No description provided for @networkApplyFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update network access. Try again.'**
  String get networkApplyFailed;

  /// No description provided for @networkLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read network control status.'**
  String get networkLoadFailed;

  /// No description provided for @networkRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get networkRetry;

  /// No description provided for @networkAndroidOnly.
  ///
  /// In en, this message translates to:
  /// **'Network control is available on Android.'**
  String get networkAndroidOnly;

  /// No description provided for @myNovels.
  ///
  /// In en, this message translates to:
  /// **'Novels'**
  String get myNovels;

  /// No description provided for @mine.
  ///
  /// In en, this message translates to:
  /// **'Me'**
  String get mine;

  /// No description provided for @novelShelfEmpty.
  ///
  /// In en, this message translates to:
  /// **'No imported txt novels yet. Tap the button below to import one.'**
  String get novelShelfEmpty;

  /// No description provided for @novelStartReading.
  ///
  /// In en, this message translates to:
  /// **'Start reading'**
  String get novelStartReading;

  /// No description provided for @novelContinueReading.
  ///
  /// In en, this message translates to:
  /// **'Continue · {percent}%'**
  String novelContinueReading(Object percent);

  /// No description provided for @novelChapterProgress.
  ///
  /// In en, this message translates to:
  /// **'Chapter {current} of {total}'**
  String novelChapterProgress(Object current, Object total);

  /// No description provided for @novelPreviousChapter.
  ///
  /// In en, this message translates to:
  /// **'Previous chapter'**
  String get novelPreviousChapter;

  /// No description provided for @novelNextChapter.
  ///
  /// In en, this message translates to:
  /// **'Next chapter'**
  String get novelNextChapter;

  /// No description provided for @novelCatalog.
  ///
  /// In en, this message translates to:
  /// **'Chapters'**
  String get novelCatalog;

  /// No description provided for @novelNoChapters.
  ///
  /// In en, this message translates to:
  /// **'No table of contents available.'**
  String get novelNoChapters;

  /// No description provided for @novelLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading novel…'**
  String get novelLoading;

  /// No description provided for @novelLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the novel: {error}'**
  String novelLoadFailed(Object error);

  /// No description provided for @novelRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get novelRetry;

  /// No description provided for @novelFontSize.
  ///
  /// In en, this message translates to:
  /// **'Font size'**
  String get novelFontSize;

  /// No description provided for @novelTheme.
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get novelTheme;

  /// No description provided for @novelNoContent.
  ///
  /// In en, this message translates to:
  /// **'This chapter is empty.'**
  String get novelNoContent;

  /// No description provided for @novelImport.
  ///
  /// In en, this message translates to:
  /// **'Import novel'**
  String get novelImport;

  /// No description provided for @novelImportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Imported {count} novel(s)'**
  String novelImportSuccess(Object count);

  /// No description provided for @novelImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Import failed: {error}'**
  String novelImportFailed(Object error);

  /// No description provided for @novelSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get novelSettings;

  /// No description provided for @novelFont.
  ///
  /// In en, this message translates to:
  /// **'Font'**
  String get novelFont;

  /// No description provided for @novelFontDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get novelFontDefault;

  /// No description provided for @novelAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get novelAppearance;

  /// No description provided for @novelBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get novelBack;

  /// No description provided for @novelPageTurn.
  ///
  /// In en, this message translates to:
  /// **'Page turn'**
  String get novelPageTurn;

  /// No description provided for @novelPageTurnHorizontal.
  ///
  /// In en, this message translates to:
  /// **'Swipe left/right'**
  String get novelPageTurnHorizontal;

  /// No description provided for @novelPageTurnVertical.
  ///
  /// In en, this message translates to:
  /// **'Swipe up/down'**
  String get novelPageTurnVertical;

  /// No description provided for @novelPageTurnSimulation.
  ///
  /// In en, this message translates to:
  /// **'Page curl'**
  String get novelPageTurnSimulation;

  /// No description provided for @novelLineSpacing.
  ///
  /// In en, this message translates to:
  /// **'Line spacing'**
  String get novelLineSpacing;

  /// No description provided for @novelLineSpacingCompact.
  ///
  /// In en, this message translates to:
  /// **'Compact'**
  String get novelLineSpacingCompact;

  /// No description provided for @novelLineSpacingNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get novelLineSpacingNormal;

  /// No description provided for @novelLineSpacingLoose.
  ///
  /// In en, this message translates to:
  /// **'Loose'**
  String get novelLineSpacingLoose;

  /// No description provided for @novelFirstLineIndent.
  ///
  /// In en, this message translates to:
  /// **'First-line indent'**
  String get novelFirstLineIndent;

  /// No description provided for @novelFirstLineFlush.
  ///
  /// In en, this message translates to:
  /// **'Flush left'**
  String get novelFirstLineFlush;

  /// No description provided for @novelFirstLineIndentOn.
  ///
  /// In en, this message translates to:
  /// **'Indented'**
  String get novelFirstLineIndentOn;

  /// No description provided for @novelResetDefaults.
  ///
  /// In en, this message translates to:
  /// **'Reset to default'**
  String get novelResetDefaults;

  /// No description provided for @novelReaderSettings.
  ///
  /// In en, this message translates to:
  /// **'Reader settings'**
  String get novelReaderSettings;

  /// No description provided for @novelChapterSlider.
  ///
  /// In en, this message translates to:
  /// **'Drag to switch chapters'**
  String get novelChapterSlider;

  /// No description provided for @novelCatalogGoCurrent.
  ///
  /// In en, this message translates to:
  /// **'Go to current'**
  String get novelCatalogGoCurrent;

  /// No description provided for @novelCatalogGoBottom.
  ///
  /// In en, this message translates to:
  /// **'Go to bottom'**
  String get novelCatalogGoBottom;

  /// No description provided for @novelCatalogGoTop.
  ///
  /// In en, this message translates to:
  /// **'Go to top'**
  String get novelCatalogGoTop;

  /// No description provided for @novelDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get novelDelete;

  /// No description provided for @novelDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{title}\"? This cannot be undone.'**
  String novelDeleteConfirm(Object title);

  /// No description provided for @novelDeleteSuccess.
  ///
  /// In en, this message translates to:
  /// **'Novel deleted'**
  String get novelDeleteSuccess;

  /// No description provided for @novelDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Delete failed: {error}'**
  String novelDeleteFailed(Object error);

  /// No description provided for @novelSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search title or author'**
  String get novelSearchHint;

  /// No description provided for @novelAddBook.
  ///
  /// In en, this message translates to:
  /// **'Add book'**
  String get novelAddBook;

  /// No description provided for @novelReadPercent.
  ///
  /// In en, this message translates to:
  /// **'Read {percent}%'**
  String novelReadPercent(Object percent);

  /// No description provided for @novelNotStarted.
  ///
  /// In en, this message translates to:
  /// **'Not started'**
  String get novelNotStarted;

  /// No description provided for @novelContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue reading'**
  String get novelContinue;

  /// No description provided for @novelUnknownAuthor.
  ///
  /// In en, this message translates to:
  /// **'Unknown author'**
  String get novelUnknownAuthor;

  /// No description provided for @novelSearchEmpty.
  ///
  /// In en, this message translates to:
  /// **'No matching book'**
  String get novelSearchEmpty;

  /// No description provided for @novelSearchEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Try another title or author keyword'**
  String get novelSearchEmptyHint;

  /// No description provided for @novelMoreActions.
  ///
  /// In en, this message translates to:
  /// **'More actions'**
  String get novelMoreActions;

  /// No description provided for @novelRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh shelf'**
  String get novelRefresh;

  /// No description provided for @phoneSms.
  ///
  /// In en, this message translates to:
  /// **'Comms'**
  String get phoneSms;

  /// No description provided for @phoneSmsModeCall.
  ///
  /// In en, this message translates to:
  /// **'Calls'**
  String get phoneSmsModeCall;

  /// No description provided for @phoneSmsModeSms.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get phoneSmsModeSms;

  /// No description provided for @phoneSmsCallLog.
  ///
  /// In en, this message translates to:
  /// **'Recents'**
  String get phoneSmsCallLog;

  /// No description provided for @phoneSmsCallBack.
  ///
  /// In en, this message translates to:
  /// **'Call back'**
  String get phoneSmsCallBack;

  /// No description provided for @phoneSmsAddContact.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get phoneSmsAddContact;

  /// No description provided for @phoneSmsCallBackConfirm.
  ///
  /// In en, this message translates to:
  /// **'Call this number back?'**
  String get phoneSmsCallBackConfirm;

  /// No description provided for @phoneSmsUnsavedNumber.
  ///
  /// In en, this message translates to:
  /// **'Unsaved number'**
  String get phoneSmsUnsavedNumber;

  /// No description provided for @phoneSmsSaveContact.
  ///
  /// In en, this message translates to:
  /// **'Save contact'**
  String get phoneSmsSaveContact;

  /// No description provided for @phoneSmsNoCalls.
  ///
  /// In en, this message translates to:
  /// **'No recent calls.'**
  String get phoneSmsNoCalls;

  /// No description provided for @phoneSmsIncoming.
  ///
  /// In en, this message translates to:
  /// **'Incoming'**
  String get phoneSmsIncoming;

  /// No description provided for @phoneSmsOutgoing.
  ///
  /// In en, this message translates to:
  /// **'Outgoing'**
  String get phoneSmsOutgoing;

  /// No description provided for @phoneSmsMissed.
  ///
  /// In en, this message translates to:
  /// **'Missed'**
  String get phoneSmsMissed;

  /// No description provided for @phoneSmsToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get phoneSmsToday;

  /// No description provided for @phoneSmsYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get phoneSmsYesterday;

  /// No description provided for @phoneSmsDialPad.
  ///
  /// In en, this message translates to:
  /// **'Dial pad'**
  String get phoneSmsDialPad;

  /// No description provided for @phoneSmsBackspace.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get phoneSmsBackspace;

  /// No description provided for @phoneSmsSendSms.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get phoneSmsSendSms;

  /// No description provided for @phoneSmsNumberInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid number.'**
  String get phoneSmsNumberInvalid;

  /// No description provided for @phoneSmsConversations.
  ///
  /// In en, this message translates to:
  /// **'Conversations'**
  String get phoneSmsConversations;

  /// No description provided for @phoneSmsNoConversations.
  ///
  /// In en, this message translates to:
  /// **'No messages yet.'**
  String get phoneSmsNoConversations;

  /// No description provided for @phoneSmsNewSms.
  ///
  /// In en, this message translates to:
  /// **'New message'**
  String get phoneSmsNewSms;

  /// No description provided for @phoneSmsRecipient.
  ///
  /// In en, this message translates to:
  /// **'Recipient number'**
  String get phoneSmsRecipient;

  /// No description provided for @phoneSmsMessageHint.
  ///
  /// In en, this message translates to:
  /// **'Type a message'**
  String get phoneSmsMessageHint;

  /// No description provided for @phoneSmsSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get phoneSmsSend;

  /// No description provided for @phoneSmsSendFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not send the message.'**
  String get phoneSmsSendFailed;

  /// No description provided for @phoneSmsEmptyThread.
  ///
  /// In en, this message translates to:
  /// **'No messages yet. Send the first one.'**
  String get phoneSmsEmptyThread;

  /// No description provided for @phoneSmsRoleMissing.
  ///
  /// In en, this message translates to:
  /// **'Not the default phone app'**
  String get phoneSmsRoleMissing;

  /// No description provided for @phoneSmsRoleBody.
  ///
  /// In en, this message translates to:
  /// **'As the default phone app, this app provides the incoming and outgoing call screens, replacing the system dialer. Until then, calls are handed to the system phone app.'**
  String get phoneSmsRoleBody;

  /// No description provided for @phoneSmsRoleAction.
  ///
  /// In en, this message translates to:
  /// **'Set as default phone app'**
  String get phoneSmsRoleAction;

  /// No description provided for @phoneSmsSmsRoleAction.
  ///
  /// In en, this message translates to:
  /// **'Set as default SMS app'**
  String get phoneSmsSmsRoleAction;

  /// No description provided for @phoneSmsSmsRoleBody.
  ///
  /// In en, this message translates to:
  /// **'Setting this app as the default SMS app is required to receive and send messages; call blocking depends on it too.'**
  String get phoneSmsSmsRoleBody;

  /// No description provided for @phoneSmsRoleDenied.
  ///
  /// In en, this message translates to:
  /// **'Authorization was not granted.'**
  String get phoneSmsRoleDenied;

  /// No description provided for @phoneSmsPermCallLogTitle.
  ///
  /// In en, this message translates to:
  /// **'Call log permission needed'**
  String get phoneSmsPermCallLogTitle;

  /// No description provided for @phoneSmsPermCallLogBody.
  ///
  /// In en, this message translates to:
  /// **'Allow access to the call log to see recent calls here.'**
  String get phoneSmsPermCallLogBody;

  /// No description provided for @phoneSmsPermSmsTitle.
  ///
  /// In en, this message translates to:
  /// **'Messages permission needed'**
  String get phoneSmsPermSmsTitle;

  /// No description provided for @phoneSmsPermSmsBody.
  ///
  /// In en, this message translates to:
  /// **'Allow access to messages to see conversations here.'**
  String get phoneSmsPermSmsBody;

  /// No description provided for @phoneSmsPermContactsTitle.
  ///
  /// In en, this message translates to:
  /// **'Contacts permission needed'**
  String get phoneSmsPermContactsTitle;

  /// No description provided for @phoneSmsPermContactsBody.
  ///
  /// In en, this message translates to:
  /// **'Allow access to contacts to show saved names for calls and messages.'**
  String get phoneSmsPermContactsBody;

  /// No description provided for @phoneSmsPermAction.
  ///
  /// In en, this message translates to:
  /// **'Allow access'**
  String get phoneSmsPermAction;

  /// No description provided for @phoneSmsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load phone & SMS data.'**
  String get phoneSmsLoadFailed;

  /// No description provided for @phoneSmsRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not refresh the data.'**
  String get phoneSmsRefreshFailed;

  /// No description provided for @phoneSmsDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get phoneSmsDelete;

  /// No description provided for @phoneSmsDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the record.'**
  String get phoneSmsDeleteFailed;

  /// No description provided for @phoneSmsDeleteCallTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete call record'**
  String get phoneSmsDeleteCallTitle;

  /// No description provided for @phoneSmsDeleteCallConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this call record?'**
  String get phoneSmsDeleteCallConfirm;

  /// No description provided for @phoneSmsDeleteConversationTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete conversation'**
  String get phoneSmsDeleteConversationTitle;

  /// No description provided for @phoneSmsDeleteConversationConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this conversation?'**
  String get phoneSmsDeleteConversationConfirm;

  /// No description provided for @phoneSmsDeleteMessageTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete message'**
  String get phoneSmsDeleteMessageTitle;

  /// No description provided for @phoneSmsDeleteMessageConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this message?'**
  String get phoneSmsDeleteMessageConfirm;

  /// No description provided for @phoneSmsCopyMessage.
  ///
  /// In en, this message translates to:
  /// **'Copy message'**
  String get phoneSmsCopyMessage;

  /// No description provided for @phoneSmsMessageCopied.
  ///
  /// In en, this message translates to:
  /// **'Message copied'**
  String get phoneSmsMessageCopied;

  /// No description provided for @phoneSmsBlock.
  ///
  /// In en, this message translates to:
  /// **'Block'**
  String get phoneSmsBlock;

  /// No description provided for @phoneSmsUnblock.
  ///
  /// In en, this message translates to:
  /// **'Unblock'**
  String get phoneSmsUnblock;

  /// No description provided for @phoneSmsBlocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked {number}'**
  String phoneSmsBlocked(Object number);

  /// No description provided for @phoneSmsUnblocked.
  ///
  /// In en, this message translates to:
  /// **'Unblocked {number}'**
  String phoneSmsUnblocked(Object number);

  /// No description provided for @phoneSmsBlockFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not add this number to the block list.'**
  String get phoneSmsBlockFailed;

  /// No description provided for @phoneSmsUnblockFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not remove this number from the block list.'**
  String get phoneSmsUnblockFailed;

  /// No description provided for @phoneSmsBlockUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Blocking is not supported on this device.'**
  String get phoneSmsBlockUnsupported;

  /// No description provided for @phoneSmsBatchDelete.
  ///
  /// In en, this message translates to:
  /// **'Batch delete'**
  String get phoneSmsBatchDelete;

  /// No description provided for @phoneSmsSelectItems.
  ///
  /// In en, this message translates to:
  /// **'Tap to select'**
  String get phoneSmsSelectItems;

  /// No description provided for @phoneSmsSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get phoneSmsSelectAll;

  /// No description provided for @phoneSmsDeselectAll.
  ///
  /// In en, this message translates to:
  /// **'Deselect all'**
  String get phoneSmsDeselectAll;

  /// No description provided for @phoneSmsDeleteSelectedConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete {count} selected item(s)?'**
  String phoneSmsDeleteSelectedConfirm(Object count);

  /// No description provided for @phoneSmsDeletedSelected.
  ///
  /// In en, this message translates to:
  /// **'Deleted {count} item(s)'**
  String phoneSmsDeletedSelected(Object count);

  /// No description provided for @phoneSmsSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String phoneSmsSelectedCount(Object count);

  /// No description provided for @phoneSmsBackToTop.
  ///
  /// In en, this message translates to:
  /// **'Back to top'**
  String get phoneSmsBackToTop;

  /// No description provided for @phoneSmsAndroidOnly.
  ///
  /// In en, this message translates to:
  /// **'Phone & SMS requires Android 10 or later.'**
  String get phoneSmsAndroidOnly;

  /// No description provided for @phoneSmsCodeCopied.
  ///
  /// In en, this message translates to:
  /// **'Verification code copied'**
  String get phoneSmsCodeCopied;

  /// No description provided for @phoneSmsCopyNumber.
  ///
  /// In en, this message translates to:
  /// **'Copy number'**
  String get phoneSmsCopyNumber;

  /// No description provided for @phoneSmsNumberCopied.
  ///
  /// In en, this message translates to:
  /// **'Number copied'**
  String get phoneSmsNumberCopied;

  /// No description provided for @phoneSmsLinkFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the link'**
  String get phoneSmsLinkFailed;

  /// No description provided for @contacts.
  ///
  /// In en, this message translates to:
  /// **'Contacts'**
  String get contacts;

  /// No description provided for @contactsAndroidOnly.
  ///
  /// In en, this message translates to:
  /// **'Contacts requires Android 10 or later.'**
  String get contactsAndroidOnly;

  /// No description provided for @contactsPermTitle.
  ///
  /// In en, this message translates to:
  /// **'Contacts permission needed'**
  String get contactsPermTitle;

  /// No description provided for @contactsPermBody.
  ///
  /// In en, this message translates to:
  /// **'Allow access to contacts to view and manage them here.'**
  String get contactsPermBody;

  /// No description provided for @contactsPermWriteDenied.
  ///
  /// In en, this message translates to:
  /// **'Permission to modify contacts was not granted.'**
  String get contactsPermWriteDenied;

  /// No description provided for @contactsAdd.
  ///
  /// In en, this message translates to:
  /// **'New contact'**
  String get contactsAdd;

  /// No description provided for @contactSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search name or number'**
  String get contactSearchHint;

  /// No description provided for @contactsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No contacts yet.'**
  String get contactsEmpty;

  /// No description provided for @contactsNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No matching contacts.'**
  String get contactsNoMatches;

  /// No description provided for @contactsNoNumber.
  ///
  /// In en, this message translates to:
  /// **'No phone numbers'**
  String get contactsNoNumber;

  /// No description provided for @contactsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load contacts.'**
  String get contactsLoadFailed;

  /// No description provided for @contactsMissing.
  ///
  /// In en, this message translates to:
  /// **'This contact no longer exists.'**
  String get contactsMissing;

  /// No description provided for @contactEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit contact'**
  String get contactEditTitle;

  /// No description provided for @contactNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get contactNameLabel;

  /// No description provided for @contactNameHint.
  ///
  /// In en, this message translates to:
  /// **'Contact name'**
  String get contactNameHint;

  /// No description provided for @contactNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a name.'**
  String get contactNameRequired;

  /// No description provided for @contactPhoneLabel.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get contactPhoneLabel;

  /// No description provided for @contactPhoneHint.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get contactPhoneHint;

  /// No description provided for @contactAddPhone.
  ///
  /// In en, this message translates to:
  /// **'Add number'**
  String get contactAddPhone;

  /// No description provided for @contactRemovePhone.
  ///
  /// In en, this message translates to:
  /// **'Remove number'**
  String get contactRemovePhone;

  /// No description provided for @contactSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get contactSave;

  /// No description provided for @contactSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the contact.'**
  String get contactSaveFailed;

  /// No description provided for @contactDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete contact'**
  String get contactDeleteTitle;

  /// No description provided for @contactDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete “{name}”?'**
  String contactDeleteConfirm(Object name);

  /// No description provided for @contactDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the contact.'**
  String get contactDeleteFailed;

  /// No description provided for @contactCall.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get contactCall;

  /// No description provided for @contactCallFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not start the call.'**
  String get contactCallFailed;

  /// No description provided for @contactMessage.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get contactMessage;

  /// No description provided for @contactEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get contactEdit;

  /// No description provided for @contactsCountShort.
  ///
  /// In en, this message translates to:
  /// **'{count} contacts'**
  String contactsCountShort(Object count);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
