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

  /// No description provided for @hello.
  ///
  /// In en, this message translates to:
  /// **'Hello'**
  String get hello;

  /// No description provided for @welcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Flutter'**
  String get welcome;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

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

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get logout;

  /// Welcome message with user name
  ///
  /// In en, this message translates to:
  /// **'Hello {name}!'**
  String userWelcome(String name);

  /// Message count notification
  ///
  /// In en, this message translates to:
  /// **'You have {count} unread messages'**
  String unreadMessages(int count);

  /// No description provided for @selectLanguage.
  ///
  /// In en, this message translates to:
  /// **'Select language'**
  String get selectLanguage;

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

  /// No description provided for @home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get home;

  /// No description provided for @form.
  ///
  /// In en, this message translates to:
  /// **'Form'**
  String get form;

  /// No description provided for @myVideos.
  ///
  /// In en, this message translates to:
  /// **'My videos'**
  String get myVideos;

  /// No description provided for @menuTitle.
  ///
  /// In en, this message translates to:
  /// **'Menu'**
  String get menuTitle;

  /// No description provided for @personalProfile.
  ///
  /// In en, this message translates to:
  /// **'Personal profile'**
  String get personalProfile;

  /// No description provided for @photos.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get photos;

  /// No description provided for @chat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get chat;

  /// No description provided for @oneTimePassword.
  ///
  /// In en, this message translates to:
  /// **'One-time password'**
  String get oneTimePassword;

  /// No description provided for @productDetails.
  ///
  /// In en, this message translates to:
  /// **'Product details'**
  String get productDetails;

  /// No description provided for @webPage.
  ///
  /// In en, this message translates to:
  /// **'Web page'**
  String get webPage;

  /// No description provided for @notes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get notes;

  /// No description provided for @video.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get video;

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

  /// No description provided for @currentLanguage.
  ///
  /// In en, this message translates to:
  /// **'Current language: {name}'**
  String currentLanguage(String name);

  /// No description provided for @history.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get history;

  /// No description provided for @images.
  ///
  /// In en, this message translates to:
  /// **'Images'**
  String get images;

  /// No description provided for @historyContent.
  ///
  /// In en, this message translates to:
  /// **'History content'**
  String get historyContent;

  /// No description provided for @imageList.
  ///
  /// In en, this message translates to:
  /// **'Image list'**
  String get imageList;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Enter a search term...'**
  String get searchHint;

  /// No description provided for @headlineLakers.
  ///
  /// In en, this message translates to:
  /// **'Anthony Davis declines Lakers extension | Wuhan reports pneumonia outbreak'**
  String get headlineLakers;

  /// No description provided for @headlineIran.
  ///
  /// In en, this message translates to:
  /// **'Iran may launch a third round of attacks | Photos of older Volkswagen CC models'**
  String get headlineIran;

  /// No description provided for @headlineApple.
  ///
  /// In en, this message translates to:
  /// **'How to set up Apple\'s breathing light | Hongqi H9 makes its global debut'**
  String get headlineApple;

  /// No description provided for @headlineVolvo.
  ///
  /// In en, this message translates to:
  /// **'Update on the Wuhan pneumonia outbreak | Volvo XC70 photos'**
  String get headlineVolvo;

  /// No description provided for @headlineBeijing.
  ///
  /// In en, this message translates to:
  /// **'Beijing household registration requirements | Hongqi H9 sedan'**
  String get headlineBeijing;

  /// No description provided for @headlineSpurs.
  ///
  /// In en, this message translates to:
  /// **'Wuhan novel coronavirus | San Antonio Spurs'**
  String get headlineSpurs;

  /// No description provided for @flutterDevelopment.
  ///
  /// In en, this message translates to:
  /// **'Flutter development'**
  String get flutterDevelopment;

  /// No description provided for @flutterDescription.
  ///
  /// In en, this message translates to:
  /// **'A cross-platform app framework'**
  String get flutterDescription;

  /// No description provided for @dartLanguage.
  ///
  /// In en, this message translates to:
  /// **'Dart language'**
  String get dartLanguage;

  /// No description provided for @dartDescription.
  ///
  /// In en, this message translates to:
  /// **'An object-oriented programming language'**
  String get dartDescription;

  /// No description provided for @uiDesign.
  ///
  /// In en, this message translates to:
  /// **'UI design'**
  String get uiDesign;

  /// No description provided for @uiDesignDescription.
  ///
  /// In en, this message translates to:
  /// **'Beautiful user interfaces'**
  String get uiDesignDescription;

  /// No description provided for @invalidNoteFormat.
  ///
  /// In en, this message translates to:
  /// **'Invalid JSON format'**
  String get invalidNoteFormat;

  /// No description provided for @noteLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load notes: {error}'**
  String noteLoadFailed(String error);

  /// No description provided for @noNotesFound.
  ///
  /// In en, this message translates to:
  /// **'No notes found'**
  String get noNotesFound;

  /// No description provided for @untitled.
  ///
  /// In en, this message translates to:
  /// **'Untitled'**
  String get untitled;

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

  /// No description provided for @callBlockerEnabled.
  ///
  /// In en, this message translates to:
  /// **'On · Rules run before the phone rings'**
  String get callBlockerEnabled;

  /// No description provided for @callBlockerDisabled.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get callBlockerDisabled;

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
  /// **'No contacts permission. Android skips calls from saved contacts. All matching happens on this device.'**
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

  /// No description provided for @callBlockerNumbers.
  ///
  /// In en, this message translates to:
  /// **'Numbers'**
  String get callBlockerNumbers;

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
  String callBlockerDataCredit(String source, String version, String license);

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
  String callBlockerLogDetail(String detail);

  /// No description provided for @callBlockerRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get callBlockerRefresh;

  /// No description provided for @callBlockerSystemRole.
  ///
  /// In en, this message translates to:
  /// **'Android 10+ · SIM calls'**
  String get callBlockerSystemRole;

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

  /// No description provided for @photoTitle.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get photoTitle;

  /// No description provided for @photoPrompt.
  ///
  /// In en, this message translates to:
  /// **'Choose a photo or take one'**
  String get photoPrompt;

  /// No description provided for @photoTake.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get photoTake;

  /// No description provided for @photoChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose a photo'**
  String get photoChoose;

  /// No description provided for @videoLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load video: {error}'**
  String videoLoadFailed(String error);

  /// No description provided for @videoTitle.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get videoTitle;

  /// No description provided for @videoRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get videoRetry;

  /// No description provided for @videoNotReady.
  ///
  /// In en, this message translates to:
  /// **'The video player is not ready'**
  String get videoNotReady;

  /// No description provided for @profileVideos.
  ///
  /// In en, this message translates to:
  /// **'Videos'**
  String get profileVideos;

  /// No description provided for @profileIntro.
  ///
  /// In en, this message translates to:
  /// **'Browse the video collection'**
  String get profileIntro;

  /// No description provided for @profileQuark.
  ///
  /// In en, this message translates to:
  /// **'Quark'**
  String get profileQuark;

  /// No description provided for @profileViewDetails.
  ///
  /// In en, this message translates to:
  /// **'Tap for details'**
  String get profileViewDetails;

  /// No description provided for @notFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'Lost in Space!'**
  String get notFoundTitle;

  /// No description provided for @notFoundDescription.
  ///
  /// In en, this message translates to:
  /// **'The page you are looking for seems to be missing. Please go back or visit the homepage.'**
  String get notFoundDescription;

  /// No description provided for @notFoundHome.
  ///
  /// In en, this message translates to:
  /// **'Back to home'**
  String get notFoundHome;

  /// No description provided for @splashVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String splashVersion(String version);

  /// No description provided for @rechargePrimaryAccount.
  ///
  /// In en, this message translates to:
  /// **'Primary account (balance: {amount})'**
  String rechargePrimaryAccount(String amount);

  /// No description provided for @rechargeReserveAccount.
  ///
  /// In en, this message translates to:
  /// **'Reserve account (balance: {amount})'**
  String rechargeReserveAccount(String amount);

  /// No description provided for @rechargeVipAccount.
  ///
  /// In en, this message translates to:
  /// **'VIP account'**
  String get rechargeVipAccount;

  /// No description provided for @rechargeStandardAccount.
  ///
  /// In en, this message translates to:
  /// **'Standard account'**
  String get rechargeStandardAccount;

  /// No description provided for @rechargePromotionAccount.
  ///
  /// In en, this message translates to:
  /// **'Promotional account'**
  String get rechargePromotionAccount;

  /// No description provided for @rechargePayment.
  ///
  /// In en, this message translates to:
  /// **'Payment account'**
  String get rechargePayment;

  /// No description provided for @rechargeDestination.
  ///
  /// In en, this message translates to:
  /// **'Recharge account'**
  String get rechargeDestination;

  /// No description provided for @rechargeSelectPayment.
  ///
  /// In en, this message translates to:
  /// **'Select a payment account'**
  String get rechargeSelectPayment;

  /// No description provided for @rechargeSelectDestination.
  ///
  /// In en, this message translates to:
  /// **'Select a recharge account'**
  String get rechargeSelectDestination;

  /// No description provided for @rechargeAmount.
  ///
  /// In en, this message translates to:
  /// **'Recharge amount'**
  String get rechargeAmount;

  /// No description provided for @rechargeEnterAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter the recharge amount'**
  String get rechargeEnterAmount;

  /// No description provided for @rechargeCurrency.
  ///
  /// In en, this message translates to:
  /// **'CNY'**
  String get rechargeCurrency;

  /// No description provided for @rechargeInvalidNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid number'**
  String get rechargeInvalidNumber;

  /// No description provided for @rechargePositiveAmount.
  ///
  /// In en, this message translates to:
  /// **'The amount must be greater than zero'**
  String get rechargePositiveAmount;

  /// No description provided for @rechargeExceedsBalance.
  ///
  /// In en, this message translates to:
  /// **'The amount exceeds the account balance'**
  String get rechargeExceedsBalance;

  /// No description provided for @rechargeReceived.
  ///
  /// In en, this message translates to:
  /// **'Amount received'**
  String get rechargeReceived;

  /// No description provided for @rechargeSubmit.
  ///
  /// In en, this message translates to:
  /// **'Confirm recharge'**
  String get rechargeSubmit;

  /// No description provided for @rechargeUseBalance.
  ///
  /// In en, this message translates to:
  /// **'Use full balance'**
  String get rechargeUseBalance;

  /// No description provided for @rechargeSelectPaymentFirst.
  ///
  /// In en, this message translates to:
  /// **'Select a payment account first'**
  String get rechargeSelectPaymentFirst;

  /// No description provided for @rechargeConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm recharge'**
  String get rechargeConfirmTitle;

  /// No description provided for @rechargeConfirmQuestion.
  ///
  /// In en, this message translates to:
  /// **'Do you want to proceed with this recharge?'**
  String get rechargeConfirmQuestion;

  /// No description provided for @rechargeSuccess.
  ///
  /// In en, this message translates to:
  /// **'Recharge successful'**
  String get rechargeSuccess;

  /// No description provided for @rechargeToggle.
  ///
  /// In en, this message translates to:
  /// **'Toggle'**
  String get rechargeToggle;

  /// No description provided for @rechargeActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get rechargeActive;

  /// No description provided for @rechargeFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get rechargeFailed;

  /// No description provided for @rechargePaymentSummary.
  ///
  /// In en, this message translates to:
  /// **'Payment account: {account}'**
  String rechargePaymentSummary(String account);

  /// No description provided for @rechargeDestinationSummary.
  ///
  /// In en, this message translates to:
  /// **'Recharge account: {account}'**
  String rechargeDestinationSummary(String account);

  /// No description provided for @rechargeAmountSummary.
  ///
  /// In en, this message translates to:
  /// **'Recharge amount: {amount} CNY'**
  String rechargeAmountSummary(String amount);

  /// No description provided for @rechargeReceivedSummary.
  ///
  /// In en, this message translates to:
  /// **'Amount received: {amount} CNY'**
  String rechargeReceivedSummary(String amount);

  /// No description provided for @chatSupport.
  ///
  /// In en, this message translates to:
  /// **'Technical support'**
  String get chatSupport;

  /// No description provided for @chatOnline.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get chatOnline;

  /// No description provided for @chatStart.
  ///
  /// In en, this message translates to:
  /// **'Start a conversation'**
  String get chatStart;

  /// No description provided for @chatMessageHint.
  ///
  /// In en, this message translates to:
  /// **'Type a message…'**
  String get chatMessageHint;

  /// No description provided for @chatChooseEmoji.
  ///
  /// In en, this message translates to:
  /// **'Choose an emoji'**
  String get chatChooseEmoji;

  /// No description provided for @otpTitle.
  ///
  /// In en, this message translates to:
  /// **'OTP Verification'**
  String get otpTitle;

  /// No description provided for @otpResend.
  ///
  /// In en, this message translates to:
  /// **'Resend code'**
  String get otpResend;

  /// No description provided for @otpContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get otpContinue;

  /// No description provided for @otpCodeSent.
  ///
  /// In en, this message translates to:
  /// **'We sent your code to {phoneNumber}.\nIt expires in {timeRemaining}.'**
  String otpCodeSent(String phoneNumber, String timeRemaining);

  /// No description provided for @myProfileSales.
  ///
  /// In en, this message translates to:
  /// **'Your Overall Sales'**
  String get myProfileSales;

  /// No description provided for @myProfileBrandBank.
  ///
  /// In en, this message translates to:
  /// **'Brand Bank'**
  String get myProfileBrandBank;

  /// No description provided for @myProfileBranches.
  ///
  /// In en, this message translates to:
  /// **'Number Of Branches'**
  String get myProfileBranches;

  /// No description provided for @myProfileRedeemed.
  ///
  /// In en, this message translates to:
  /// **'Total Redeemed Cards'**
  String get myProfileRedeemed;

  /// No description provided for @myProfileReceived.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get myProfileReceived;

  /// No description provided for @myProfileSent.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get myProfileSent;

  /// No description provided for @myProfileFriends.
  ///
  /// In en, this message translates to:
  /// **'Friends'**
  String get myProfileFriends;

  /// No description provided for @myProfileHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get myProfileHistory;

  /// No description provided for @productAddToCart.
  ///
  /// In en, this message translates to:
  /// **'Add to cart'**
  String get productAddToCart;

  /// No description provided for @productMoreDetails.
  ///
  /// In en, this message translates to:
  /// **'See more details'**
  String get productMoreDetails;

  /// No description provided for @getWidgetAppBar.
  ///
  /// In en, this message translates to:
  /// **'GF Appbar'**
  String get getWidgetAppBar;

  /// No description provided for @getWidgetPrimary.
  ///
  /// In en, this message translates to:
  /// **'Primary'**
  String get getWidgetPrimary;

  /// No description provided for @getWidgetTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get getWidgetTitle;

  /// No description provided for @getWidgetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sample list item description'**
  String get getWidgetSubtitle;

  /// No description provided for @getWidgetShowToast.
  ///
  /// In en, this message translates to:
  /// **'Show toast with trailing icon'**
  String get getWidgetShowToast;

  /// No description provided for @getWidgetToastMessage.
  ///
  /// In en, this message translates to:
  /// **'GetFlutter is an open source library with 1000+ UI components.'**
  String get getWidgetToastMessage;

  /// No description provided for @counterTitle.
  ///
  /// In en, this message translates to:
  /// **'Counter'**
  String get counterTitle;

  /// No description provided for @counterDecrement.
  ///
  /// In en, this message translates to:
  /// **'Decrement'**
  String get counterDecrement;

  /// No description provided for @counterIncrement.
  ///
  /// In en, this message translates to:
  /// **'Increment'**
  String get counterIncrement;

  /// No description provided for @counterValue.
  ///
  /// In en, this message translates to:
  /// **'Count: {value}'**
  String counterValue(String value);

  /// No description provided for @wordFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get wordFavorites;

  /// No description provided for @wordLike.
  ///
  /// In en, this message translates to:
  /// **'Like'**
  String get wordLike;

  /// No description provided for @wordNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get wordNext;

  /// No description provided for @wordNoFavorites.
  ///
  /// In en, this message translates to:
  /// **'No favorites yet.'**
  String get wordNoFavorites;

  /// No description provided for @wordFavoritesCount.
  ///
  /// In en, this message translates to:
  /// **'Favorites ({count})'**
  String wordFavoritesCount(String count);

  /// No description provided for @peopleName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get peopleName;

  /// No description provided for @peopleAge.
  ///
  /// In en, this message translates to:
  /// **'Age'**
  String get peopleAge;

  /// No description provided for @peopleOccupation.
  ///
  /// In en, this message translates to:
  /// **'Occupation'**
  String get peopleOccupation;

  /// No description provided for @peopleEngineer.
  ///
  /// In en, this message translates to:
  /// **'Engineer'**
  String get peopleEngineer;

  /// No description provided for @peopleDesigner.
  ///
  /// In en, this message translates to:
  /// **'Designer'**
  String get peopleDesigner;

  /// No description provided for @productDemoController.
  ///
  /// In en, this message translates to:
  /// **'Wireless Controller for PS4™'**
  String get productDemoController;

  /// No description provided for @productDemoPants.
  ///
  /// In en, this message translates to:
  /// **'Nike Sport White - Man Pant'**
  String get productDemoPants;

  /// No description provided for @productDemoGloves.
  ///
  /// In en, this message translates to:
  /// **'Gloves XC Omega - Polygon'**
  String get productDemoGloves;

  /// No description provided for @productDemoControllerDescription.
  ///
  /// In en, this message translates to:
  /// **'The wireless controller for PS4™ lets you play with precision and share your gameplay…'**
  String get productDemoControllerDescription;

  /// No description provided for @networkControl.
  ///
  /// In en, this message translates to:
  /// **'Network control'**
  String get networkControl;

  /// No description provided for @networkAllowAll.
  ///
  /// In en, this message translates to:
  /// **'Allow all'**
  String get networkAllowAll;

  /// No description provided for @networkBlockAll.
  ///
  /// In en, this message translates to:
  /// **'Block all'**
  String get networkBlockAll;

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

  /// No description provided for @networkNotInstalled.
  ///
  /// In en, this message translates to:
  /// **'Not installed'**
  String get networkNotInstalled;

  /// No description provided for @networkJd.
  ///
  /// In en, this message translates to:
  /// **'JD'**
  String get networkJd;

  /// No description provided for @networkMeituan.
  ///
  /// In en, this message translates to:
  /// **'Meituan'**
  String get networkMeituan;

  /// No description provided for @networkTaobao.
  ///
  /// In en, this message translates to:
  /// **'Taobao'**
  String get networkTaobao;

  /// No description provided for @networkFlash.
  ///
  /// In en, this message translates to:
  /// **'Taobao Instant Commerce'**
  String get networkFlash;

  /// No description provided for @networkTaobaoDeals.
  ///
  /// In en, this message translates to:
  /// **'Taobao Deals'**
  String get networkTaobaoDeals;

  /// No description provided for @networkBaiduDrive.
  ///
  /// In en, this message translates to:
  /// **'Baidu Netdisk'**
  String get networkBaiduDrive;

  /// No description provided for @networkQuark.
  ///
  /// In en, this message translates to:
  /// **'Quark'**
  String get networkQuark;

  /// No description provided for @networkNeteaseMusic.
  ///
  /// In en, this message translates to:
  /// **'NetEase Cloud Music'**
  String get networkNeteaseMusic;

  /// No description provided for @networkXunlei.
  ///
  /// In en, this message translates to:
  /// **'Xunlei'**
  String get networkXunlei;

  /// No description provided for @networkInactive.
  ///
  /// In en, this message translates to:
  /// **'No apps are blocked'**
  String get networkInactive;

  /// No description provided for @networkActive.
  ///
  /// In en, this message translates to:
  /// **'Internet blocked for {count} apps'**
  String networkActive(int count);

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
  /// **'My novels'**
  String get myNovels;

  /// No description provided for @novelShelfEmpty.
  ///
  /// In en, this message translates to:
  /// **'No imported txt novels yet. Tap the bottom-right button to import one.'**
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
  String novelContinueReading(int percent);

  /// No description provided for @novelChapterProgress.
  ///
  /// In en, this message translates to:
  /// **'Chapter {current} of {total}'**
  String novelChapterProgress(int current, int total);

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

  /// No description provided for @novelLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading novel…'**
  String get novelLoading;

  /// No description provided for @novelLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the novel: {error}'**
  String novelLoadFailed(String error);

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
  String novelImportSuccess(int count);

  /// No description provided for @novelImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Import failed: {error}'**
  String novelImportFailed(String error);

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

  /// No description provided for @novelAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get novelAppearance;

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

  /// No description provided for @novelDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get novelDelete;

  /// No description provided for @novelDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{title}\"? This cannot be undone.'**
  String novelDeleteConfirm(String title);

  /// No description provided for @novelDeleteSuccess.
  ///
  /// In en, this message translates to:
  /// **'Novel deleted'**
  String get novelDeleteSuccess;

  /// No description provided for @novelDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Delete failed: {error}'**
  String novelDeleteFailed(String error);

  /// No description provided for @phoneSms.
  ///
  /// In en, this message translates to:
  /// **'Phone & SMS'**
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

  /// No description provided for @phoneSmsCallLogHint.
  ///
  /// In en, this message translates to:
  /// **'Tap the call icon to call back; long-press to confirm.'**
  String get phoneSmsCallLogHint;

  /// No description provided for @phoneSmsCallBack.
  ///
  /// In en, this message translates to:
  /// **'Call back'**
  String get phoneSmsCallBack;

  /// No description provided for @phoneSmsCallBackConfirm.
  ///
  /// In en, this message translates to:
  /// **'Call this number back?'**
  String get phoneSmsCallBackConfirm;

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

  /// No description provided for @phoneSmsDial.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get phoneSmsDial;

  /// No description provided for @phoneSmsDialPad.
  ///
  /// In en, this message translates to:
  /// **'Dial pad'**
  String get phoneSmsDialPad;

  /// No description provided for @phoneSmsDialPadEntryHint.
  ///
  /// In en, this message translates to:
  /// **'Enter a number to call or message.'**
  String get phoneSmsDialPadEntryHint;

  /// No description provided for @phoneSmsDialPadEmpty.
  ///
  /// In en, this message translates to:
  /// **'Enter a number'**
  String get phoneSmsDialPadEmpty;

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

  /// No description provided for @phoneSmsConversationsHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a conversation to read and reply.'**
  String get phoneSmsConversationsHint;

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

  /// No description provided for @phoneSmsNewSmsEntryHint.
  ///
  /// In en, this message translates to:
  /// **'Enter a number to start a conversation.'**
  String get phoneSmsNewSmsEntryHint;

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

  /// No description provided for @phoneSmsLinkFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the link'**
  String get phoneSmsLinkFailed;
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
