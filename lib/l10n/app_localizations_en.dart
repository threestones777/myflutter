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
  String get githubUsers => 'GitHub users';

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
  String searchLoadFailed(String error) {
    return 'Could not load users: $error';
  }

  @override
  String get searchNotice => 'Notice';

  @override
  String get searchEnterQuery => 'Enter a search term';

  @override
  String get searchTitle => 'GitHub user search';

  @override
  String get githubSearchHint => 'Search by username';

  @override
  String get searchButton => 'Search';

  @override
  String get searchNoUsers => 'No matching users found';

  @override
  String searchTotal(String count) {
    return 'Total: $count';
  }

  @override
  String get searchLinkUnavailable => 'Could not open the link';

  @override
  String searchLinkError(String error) {
    return 'An error occurred: $error';
  }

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
      'No imported txt novels yet. Tap the top-right button to import one.';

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
}
