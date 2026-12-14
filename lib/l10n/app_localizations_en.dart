// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get hello => 'Hello';

  @override
  String get welcome => 'Welcome to Flutter';

  @override
  String get settings => 'Settings';

  @override
  String get language => 'Language';

  @override
  String get theme => 'Theme';

  @override
  String get logout => 'Logout';

  @override
  String userWelcome(String name) {
    return 'Hello $name!';
  }

  @override
  String unreadMessages(int count) {
    return 'You have $count unread messages';
  }

  @override
  String get selectLanguage => 'Select language';

  @override
  String get cancel => 'Cancel';

  @override
  String get confirm => 'Confirm';

  @override
  String get chinese => 'Chinese';

  @override
  String get english => 'English';

  @override
  String get home => 'Home';

  @override
  String get form => 'Form';

  @override
  String get myVideos => 'My videos';

  @override
  String get menuTitle => 'Menu';

  @override
  String get personalProfile => 'Personal profile';

  @override
  String get photos => 'Photos';

  @override
  String get chat => 'Chat';

  @override
  String get oneTimePassword => 'One-time password';

  @override
  String get productDetails => 'Product details';

  @override
  String get webPage => 'Web page';

  @override
  String get notes => 'Notes';

  @override
  String get video => 'Video';

  @override
  String get exitApp => 'Exit';

  @override
  String get confirmExit => 'Confirm exit';

  @override
  String get exitQuestion => 'Are you sure you want to exit the app?';

  @override
  String currentLanguage(String name) {
    return 'Current language: $name';
  }

  @override
  String get history => 'History';

  @override
  String get images => 'Images';

  @override
  String get historyContent => 'History content';

  @override
  String get imageList => 'Image list';

  @override
  String get searchHint => 'Enter a search term...';

  @override
  String get headlineLakers =>
      'Anthony Davis declines Lakers extension | Wuhan reports pneumonia outbreak';

  @override
  String get headlineIran =>
      'Iran may launch a third round of attacks | Photos of older Volkswagen CC models';

  @override
  String get headlineApple =>
      'How to set up Apple\'s breathing light | Hongqi H9 makes its global debut';

  @override
  String get headlineVolvo =>
      'Update on the Wuhan pneumonia outbreak | Volvo XC70 photos';

  @override
  String get headlineBeijing =>
      'Beijing household registration requirements | Hongqi H9 sedan';

  @override
  String get headlineSpurs => 'Wuhan novel coronavirus | San Antonio Spurs';

  @override
  String get flutterDevelopment => 'Flutter development';

  @override
  String get flutterDescription => 'A cross-platform app framework';

  @override
  String get dartLanguage => 'Dart language';

  @override
  String get dartDescription => 'An object-oriented programming language';

  @override
  String get uiDesign => 'UI design';

  @override
  String get uiDesignDescription => 'Beautiful user interfaces';

  @override
  String get invalidNoteFormat => 'Invalid JSON format';

  @override
  String noteLoadFailed(String error) {
    return 'Failed to load notes: $error';
  }

  @override
  String get noNotesFound => 'No notes found';

  @override
  String get untitled => 'Untitled';

  @override
  String get callBlocker => 'Call blocker';

  @override
  String get callBlockerAndroidOnly =>
      'Call blocking is available on Android 10 and later (SIM calls).';

  @override
  String get callBlockerLoadFailed => 'Could not read call blocker settings.';

  @override
  String get callBlockerRetry => 'Retry';

  @override
  String get callBlockerRoleMissing => 'Call screening is not authorized';

  @override
  String get callBlockerRoleHeld => 'Call screening authorized';

  @override
  String get callBlockerEnabled => 'On · Rules run before the phone rings';

  @override
  String get callBlockerDisabled => 'Off';

  @override
  String get callBlockerRoleRevoked =>
      'Call screening authorization was lost. Re-authorize to keep blocking calls.';

  @override
  String get callBlockerEnableHint =>
      'Android asks for call screening permission when you turn this on. It keeps working after you leave this screen.';

  @override
  String get callBlockerPrivacy =>
      'No contacts permission. Android skips calls from saved contacts. All matching happens on this device.';

  @override
  String get callBlockerFailOpen =>
      'Calls are allowed if rules cannot be read or time out.';

  @override
  String get callBlockerMatchOrder =>
      'Match order: whitelist → full number → prefixes → city.';

  @override
  String get callBlockerRoleDenied =>
      'Call screening was not authorized, so blocking stays off.';

  @override
  String get callBlockerRoleFailed =>
      'Could not request call screening permission. Try again.';

  @override
  String get callBlockerRoleUnavailable =>
      'This device does not provide the call screening role.';

  @override
  String get callBlockerSaveFailed => 'Could not save rules. Try again.';

  @override
  String get callBlockerSettings => 'Default apps settings';

  @override
  String get callBlockerReauthorize => 'Re-authorize';

  @override
  String get callBlockerRoleRevokeTitle => 'Revoke authorization';

  @override
  String get callBlockerRoleRevokeBodyCall =>
      'Apps cannot revoke the call screening role themselves. In Settings → Default apps, set the Caller ID & spam app to None or another app. Turning off the switch above also stops blocking.';

  @override
  String get callBlockerRoleRevokeBodySms =>
      'Apps cannot revoke the default SMS app role themselves. In Settings → Default apps, choose another SMS app. Turning off the switch above also stops message blocking.';

  @override
  String get callBlockerNumbers => 'Numbers';

  @override
  String get callBlockerNumbersTab => 'Segments';

  @override
  String get callBlockerPrefixes => 'Custom prefixes';

  @override
  String get callBlockerPrefixesHint =>
      'Matches numbers that start with these digits. Enter 2–10 digits, for example 17, 400 or 95.';

  @override
  String get callBlockerAddPrefix => 'Add prefix';

  @override
  String get callBlockerPrefixInputHint => 'Digits only, for example 17 or 400';

  @override
  String get callBlockerPrefixInvalid => 'Enter a prefix with 2–10 digits.';

  @override
  String get callBlockerPrefixDuplicate =>
      'This prefix is already in the list.';

  @override
  String get callBlockerNoPrefixes => 'No prefixes added yet.';

  @override
  String get callBlockerExactNumbers => 'Full numbers';

  @override
  String get callBlockerExactHint =>
      'Matches the complete number, for example 10016.';

  @override
  String get callBlockerAddNumber => 'Add number';

  @override
  String get callBlockerNumberInputHint => 'Accepts +86, spaces and hyphens';

  @override
  String get callBlockerNumberInvalid =>
      'Enter a valid number with 3–15 digits.';

  @override
  String get callBlockerNumberDuplicate =>
      'This number is already in the list.';

  @override
  String get callBlockerNoNumbers => 'No numbers added yet.';

  @override
  String get callBlockerCities => 'Cities';

  @override
  String get callBlockerCitiesHint =>
      'Matches the number\'s registered location, not the caller\'s current city. Mobile numbers use the first 7 digits; landlines use the area code.';

  @override
  String get callBlockerCitySearch => 'Search city or province';

  @override
  String get callBlockerCityMobile => 'Mobile';

  @override
  String get callBlockerCityLandline => 'Landline';

  @override
  String get callBlockerCitySelected => 'Selected cities';

  @override
  String get callBlockerCityClear => 'Clear city rules';

  @override
  String get callBlockerCityNoMatches => 'No matching cities.';

  @override
  String get callBlockerCityDataMissing => 'City data could not be loaded.';

  @override
  String get callBlockerCityUnknown =>
      'If the location is unknown, other enabled rules still apply.';

  @override
  String callBlockerDataCredit(String source, String version, String license) {
    return 'Location data: $source · $version · $license';
  }

  @override
  String get callBlockerWhitelist => 'Whitelist';

  @override
  String get callBlockerWhitelistAdd => 'Add whitelisted number';

  @override
  String get callBlockerWhitelistHint =>
      'Whitelisted numbers always ring, ahead of every blocking rule.';

  @override
  String get callBlockerWhitelistEmpty => 'No whitelisted numbers yet.';

  @override
  String get callBlockerLog => 'Block log';

  @override
  String get callBlockerLogTab => 'Log';

  @override
  String get callBlockerLogEmpty => 'No blocked calls yet.';

  @override
  String get callBlockerLogClear => 'Clear log';

  @override
  String get callBlockerLogClearConfirm => 'Clear all blocked-call records?';

  @override
  String get callBlockerLogCleared => 'Block log cleared.';

  @override
  String get callBlockerLogRuleExact => 'Full number';

  @override
  String get callBlockerLogRuleSegment17x => '17x prefix';

  @override
  String get callBlockerLogRule400 => '400 number';

  @override
  String get callBlockerLogRulePrefix => 'Number prefix';

  @override
  String get callBlockerLogRuleCityMobile => 'City · Mobile';

  @override
  String get callBlockerLogRuleCityLandline => 'City · Landline';

  @override
  String get callBlockerLogRuleSmsKeyword => 'Keyword';

  @override
  String callBlockerLogDetail(String detail) {
    return 'Matched: $detail';
  }

  @override
  String get callBlockerRefresh => 'Refresh';

  @override
  String get callBlockerSystemRole => 'Android 10+ · SIM calls';

  @override
  String get callBlockerModeCall => 'Phone';

  @override
  String get callBlockerModeSms => 'SMS';

  @override
  String get callBlockerSmsRoleHeld => 'Default SMS app authorized';

  @override
  String get callBlockerSmsRoleMissing => 'Not the default SMS app';

  @override
  String get callBlockerSmsRoleDenied =>
      'The app is not the default SMS app, so SMS blocking stays inactive.';

  @override
  String get callBlockerSmsRoleBody =>
      'Android only lets the default SMS app block messages. Once set as default, matching messages are dropped and logged; all other messages are saved and notified as usual. MMS is not supported yet.';

  @override
  String get callBlockerSmsRoleAction => 'Set as default SMS app';

  @override
  String get callBlockerSmsRoleUnavailable =>
      'This device does not provide the SMS app role.';

  @override
  String get callBlockerSmsSharedRules =>
      'SMS shares the prefix, full-number and whitelist rules with calls. City rules apply to calls only.';

  @override
  String get callBlockerSmsMatchOrder =>
      'SMS match order: whitelist → full number → prefixes → keywords.';

  @override
  String get callBlockerKeywords => 'Blocked keywords';

  @override
  String get callBlockerKeywordsTab => 'Keywords';

  @override
  String get callBlockerKeywordsHint =>
      'Blocks any message that contains one of these keywords, for example “拒收请回复R” in marketing texts.';

  @override
  String get callBlockerAddKeyword => 'Add keyword';

  @override
  String get callBlockerKeywordInputHint => 'For example 拒收请回复R';

  @override
  String get callBlockerKeywordInvalid =>
      'Enter a keyword with 1–30 characters.';

  @override
  String get callBlockerKeywordDuplicate =>
      'This keyword is already in the list.';

  @override
  String get callBlockerNoKeywords => 'No keywords added yet.';

  @override
  String get callBlockerSmsLogEmpty => 'No blocked messages yet.';

  @override
  String get callBlockerSmsLogClearConfirm =>
      'Clear all blocked-message records?';

  @override
  String get callBlockerSmsContentTitle => 'Message';

  @override
  String get callBlockerSmsContentHint =>
      'Long-press a record to read the full message.';

  @override
  String get close => 'Close';

  @override
  String get photoTitle => 'Photos';

  @override
  String get photoPrompt => 'Choose a photo or take one';

  @override
  String get photoTake => 'Take a photo';

  @override
  String get photoChoose => 'Choose a photo';

  @override
  String videoLoadFailed(String error) {
    return 'Could not load video: $error';
  }

  @override
  String get videoTitle => 'Video';

  @override
  String get videoRetry => 'Retry';

  @override
  String get videoNotReady => 'The video player is not ready';

  @override
  String get profileVideos => 'Videos';

  @override
  String get profileIntro => 'Browse the video collection';

  @override
  String get profileQuark => 'Quark';

  @override
  String get profileViewDetails => 'Tap for details';

  @override
  String get notFoundTitle => 'Lost in Space!';

  @override
  String get notFoundDescription =>
      'The page you are looking for seems to be missing. Please go back or visit the homepage.';

  @override
  String get notFoundHome => 'Back to home';

  @override
  String splashVersion(String version) {
    return 'Version $version';
  }

  @override
  String rechargePrimaryAccount(String amount) {
    return 'Primary account (balance: $amount)';
  }

  @override
  String rechargeReserveAccount(String amount) {
    return 'Reserve account (balance: $amount)';
  }

  @override
  String get rechargeVipAccount => 'VIP account';

  @override
  String get rechargeStandardAccount => 'Standard account';

  @override
  String get rechargePromotionAccount => 'Promotional account';

  @override
  String get rechargePayment => 'Payment account';

  @override
  String get rechargeDestination => 'Recharge account';

  @override
  String get rechargeSelectPayment => 'Select a payment account';

  @override
  String get rechargeSelectDestination => 'Select a recharge account';

  @override
  String get rechargeAmount => 'Recharge amount';

  @override
  String get rechargeEnterAmount => 'Enter the recharge amount';

  @override
  String get rechargeCurrency => 'CNY';

  @override
  String get rechargeInvalidNumber => 'Enter a valid number';

  @override
  String get rechargePositiveAmount => 'The amount must be greater than zero';

  @override
  String get rechargeExceedsBalance => 'The amount exceeds the account balance';

  @override
  String get rechargeReceived => 'Amount received';

  @override
  String get rechargeSubmit => 'Confirm recharge';

  @override
  String get rechargeUseBalance => 'Use full balance';

  @override
  String get rechargeSelectPaymentFirst => 'Select a payment account first';

  @override
  String get rechargeConfirmTitle => 'Confirm recharge';

  @override
  String get rechargeConfirmQuestion =>
      'Do you want to proceed with this recharge?';

  @override
  String get rechargeSuccess => 'Recharge successful';

  @override
  String get rechargeToggle => 'Toggle';

  @override
  String get rechargeActive => 'Active';

  @override
  String get rechargeFailed => 'Failed';

  @override
  String rechargePaymentSummary(String account) {
    return 'Payment account: $account';
  }

  @override
  String rechargeDestinationSummary(String account) {
    return 'Recharge account: $account';
  }

  @override
  String rechargeAmountSummary(String amount) {
    return 'Recharge amount: $amount CNY';
  }

  @override
  String rechargeReceivedSummary(String amount) {
    return 'Amount received: $amount CNY';
  }

  @override
  String get chatSupport => 'Technical support';

  @override
  String get chatOnline => 'Online';

  @override
  String get chatStart => 'Start a conversation';

  @override
  String get chatMessageHint => 'Type a message…';

  @override
  String get chatChooseEmoji => 'Choose an emoji';

  @override
  String get otpTitle => 'OTP Verification';

  @override
  String get otpResend => 'Resend code';

  @override
  String get otpContinue => 'Continue';

  @override
  String otpCodeSent(String phoneNumber, String timeRemaining) {
    return 'We sent your code to $phoneNumber.\nIt expires in $timeRemaining.';
  }

  @override
  String get myProfileSales => 'Your Overall Sales';

  @override
  String get myProfileBrandBank => 'Brand Bank';

  @override
  String get myProfileBranches => 'Number Of Branches';

  @override
  String get myProfileRedeemed => 'Total Redeemed Cards';

  @override
  String get myProfileReceived => 'Received';

  @override
  String get myProfileSent => 'Sent';

  @override
  String get myProfileFriends => 'Friends';

  @override
  String get myProfileHistory => 'History';

  @override
  String get productAddToCart => 'Add to cart';

  @override
  String get productMoreDetails => 'See more details';

  @override
  String get getWidgetAppBar => 'GF Appbar';

  @override
  String get getWidgetPrimary => 'Primary';

  @override
  String get getWidgetTitle => 'Title';

  @override
  String get getWidgetSubtitle => 'Sample list item description';

  @override
  String get getWidgetShowToast => 'Show toast with trailing icon';

  @override
  String get getWidgetToastMessage =>
      'GetFlutter is an open source library with 1000+ UI components.';

  @override
  String get counterTitle => 'Counter';

  @override
  String get counterDecrement => 'Decrement';

  @override
  String get counterIncrement => 'Increment';

  @override
  String counterValue(String value) {
    return 'Count: $value';
  }

  @override
  String get wordFavorites => 'Favorites';

  @override
  String get wordLike => 'Like';

  @override
  String get wordNext => 'Next';

  @override
  String get wordNoFavorites => 'No favorites yet.';

  @override
  String wordFavoritesCount(String count) {
    return 'Favorites ($count)';
  }

  @override
  String get peopleName => 'Name';

  @override
  String get peopleAge => 'Age';

  @override
  String get peopleOccupation => 'Occupation';

  @override
  String get peopleEngineer => 'Engineer';

  @override
  String get peopleDesigner => 'Designer';

  @override
  String get productDemoController => 'Wireless Controller for PS4™';

  @override
  String get productDemoPants => 'Nike Sport White - Man Pant';

  @override
  String get productDemoGloves => 'Gloves XC Omega - Polygon';

  @override
  String get productDemoControllerDescription =>
      'The wireless controller for PS4™ lets you play with precision and share your gameplay…';

  @override
  String get networkControl => 'Network control';

  @override
  String get networkAllowAll => 'Allow all';

  @override
  String get networkBlockAll => 'Block all';

  @override
  String get networkBlock => 'Block internet access';

  @override
  String get networkAllow => 'Internet allowed';

  @override
  String get networkNotInstalled => 'Not installed';

  @override
  String get networkJd => 'JD';

  @override
  String get networkMeituan => 'Meituan';

  @override
  String get networkTaobao => 'Taobao';

  @override
  String get networkFlash => 'Taobao Instant Commerce';

  @override
  String get networkTaobaoDeals => 'Taobao Deals';

  @override
  String get networkBaiduDrive => 'Baidu Netdisk';

  @override
  String get networkQuark => 'Quark';

  @override
  String get networkNeteaseMusic => 'NetEase Cloud Music';

  @override
  String get networkXunlei => 'Xunlei';

  @override
  String get networkInactive => 'No apps are blocked';

  @override
  String networkActive(int count) {
    return 'Internet blocked for $count apps';
  }

  @override
  String get networkInterrupted =>
      'Network control was interrupted. Restore saved rules to resume.';

  @override
  String get networkRestore => 'Restore rules';

  @override
  String get networkSettings => 'VPN settings';

  @override
  String get networkLockdown =>
      'Turn off “Block connections without VPN” in Android settings to allow other apps to connect.';

  @override
  String get networkPermissionDenied => 'VPN permission was not granted.';

  @override
  String get networkApplyFailed =>
      'Could not update network access. Try again.';

  @override
  String get networkLoadFailed => 'Could not read network control status.';

  @override
  String get networkRetry => 'Retry';

  @override
  String get networkAndroidOnly => 'Network control is available on Android.';

  @override
  String get myNovels => 'My novels';

  @override
  String get novelShelfEmpty =>
      'No imported txt novels yet. Tap the bottom-right button to import one.';

  @override
  String get novelStartReading => 'Start reading';

  @override
  String novelContinueReading(int percent) {
    return 'Continue · $percent%';
  }

  @override
  String novelChapterProgress(int current, int total) {
    return 'Chapter $current of $total';
  }

  @override
  String get novelPreviousChapter => 'Previous chapter';

  @override
  String get novelNextChapter => 'Next chapter';

  @override
  String get novelCatalog => 'Chapters';

  @override
  String get novelLoading => 'Loading novel…';

  @override
  String novelLoadFailed(String error) {
    return 'Could not load the novel: $error';
  }

  @override
  String get novelRetry => 'Retry';

  @override
  String get novelFontSize => 'Font size';

  @override
  String get novelTheme => 'Background';

  @override
  String get novelNoContent => 'This chapter is empty.';

  @override
  String get novelImport => 'Import novel';

  @override
  String novelImportSuccess(int count) {
    return 'Imported $count novel(s)';
  }

  @override
  String novelImportFailed(String error) {
    return 'Import failed: $error';
  }

  @override
  String get novelSettings => 'Settings';

  @override
  String get novelFont => 'Font';

  @override
  String get novelAppearance => 'Appearance';

  @override
  String get novelLineSpacing => 'Line spacing';

  @override
  String get novelLineSpacingCompact => 'Compact';

  @override
  String get novelLineSpacingNormal => 'Normal';

  @override
  String get novelLineSpacingLoose => 'Loose';

  @override
  String get novelResetDefaults => 'Reset to default';

  @override
  String get novelReaderSettings => 'Reader settings';

  @override
  String get novelChapterSlider => 'Drag to switch chapters';

  @override
  String get novelDelete => 'Delete';

  @override
  String novelDeleteConfirm(String title) {
    return 'Delete \"$title\"? This cannot be undone.';
  }

  @override
  String get novelDeleteSuccess => 'Novel deleted';

  @override
  String novelDeleteFailed(String error) {
    return 'Delete failed: $error';
  }

  @override
  String get phoneSms => 'Phone & SMS';

  @override
  String get phoneSmsModeCall => 'Calls';

  @override
  String get phoneSmsModeSms => 'Messages';

  @override
  String get phoneSmsCallLog => 'Recents';

  @override
  String get phoneSmsCallLogHint =>
      'Tap the call icon to call back; long-press to confirm.';

  @override
  String get phoneSmsCallBack => 'Call back';

  @override
  String get phoneSmsCallBackConfirm => 'Call this number back?';

  @override
  String get phoneSmsNoCalls => 'No recent calls.';

  @override
  String get phoneSmsIncoming => 'Incoming';

  @override
  String get phoneSmsOutgoing => 'Outgoing';

  @override
  String get phoneSmsMissed => 'Missed';

  @override
  String get phoneSmsDial => 'Call';

  @override
  String get phoneSmsDialPad => 'Dial pad';

  @override
  String get phoneSmsDialPadEntryHint => 'Enter a number to call or message.';

  @override
  String get phoneSmsDialPadEmpty => 'Enter a number';

  @override
  String get phoneSmsBackspace => 'Delete';

  @override
  String get phoneSmsSendSms => 'Message';

  @override
  String get phoneSmsNumberInvalid => 'Enter a valid number.';

  @override
  String get phoneSmsConversations => 'Conversations';

  @override
  String get phoneSmsConversationsHint =>
      'Tap a conversation to read and reply.';

  @override
  String get phoneSmsNoConversations => 'No messages yet.';

  @override
  String get phoneSmsNewSms => 'New message';

  @override
  String get phoneSmsNewSmsEntryHint =>
      'Enter a number to start a conversation.';

  @override
  String get phoneSmsRecipient => 'Recipient number';

  @override
  String get phoneSmsMessageHint => 'Type a message';

  @override
  String get phoneSmsSend => 'Send';

  @override
  String get phoneSmsSendFailed => 'Could not send the message.';

  @override
  String get phoneSmsEmptyThread => 'No messages yet. Send the first one.';

  @override
  String get phoneSmsRoleMissing => 'Not the default phone app';

  @override
  String get phoneSmsRoleBody =>
      'As the default phone app, this app provides the incoming and outgoing call screens, replacing the system dialer. Until then, calls are handed to the system phone app.';

  @override
  String get phoneSmsRoleAction => 'Set as default phone app';

  @override
  String get phoneSmsSmsRoleAction => 'Set as default SMS app';

  @override
  String get phoneSmsSmsRoleBody =>
      'Setting this app as the default SMS app is required to receive and send messages; call blocking depends on it too.';

  @override
  String get phoneSmsRoleDenied => 'Authorization was not granted.';

  @override
  String get phoneSmsPermCallLogTitle => 'Call log permission needed';

  @override
  String get phoneSmsPermCallLogBody =>
      'Allow access to the call log to see recent calls here.';

  @override
  String get phoneSmsPermSmsTitle => 'Messages permission needed';

  @override
  String get phoneSmsPermSmsBody =>
      'Allow access to messages to see conversations here.';

  @override
  String get phoneSmsPermAction => 'Allow access';

  @override
  String get phoneSmsLoadFailed => 'Could not load phone & SMS data.';

  @override
  String get phoneSmsRefreshFailed => 'Could not refresh the data.';

  @override
  String get phoneSmsDelete => 'Delete';

  @override
  String get phoneSmsDeleteFailed => 'Could not delete the record.';

  @override
  String get phoneSmsAndroidOnly => 'Phone & SMS requires Android 10 or later.';

  @override
  String get phoneSmsCodeCopied => 'Verification code copied';

  @override
  String get phoneSmsLinkFailed => 'Could not open the link';
}
