// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get language => 'Language';

  @override
  String get theme => 'Theme';

  @override
  String get languageSheetDesc =>
      'Text and date formats update after switching';

  @override
  String get languageZhMeta => 'Simplified';

  @override
  String languageSwitched(Object language) {
    return 'Language switched to $language';
  }

  @override
  String get cancel => 'Cancel';

  @override
  String get confirm => 'Confirm';

  @override
  String get chinese => 'Chinese';

  @override
  String get english => 'English';

  @override
  String get themeModeTitle => 'Display mode';

  @override
  String get themeDay => 'Day';

  @override
  String get themeNight => 'Night';

  @override
  String get themeDayThemes => 'Day themes';

  @override
  String get themeNightThemes => 'Night themes';

  @override
  String get themeActiveDaySubtitle => 'Day theme · Active';

  @override
  String get themeActiveNightSubtitle => 'Night theme · Active';

  @override
  String themeApplied(Object group, Object name) {
    return 'Applied “$name” · $group';
  }

  @override
  String get themeModeDayToast => 'Showing day themes only';

  @override
  String get themeModeNightToast => 'Showing night themes only';

  @override
  String get themeResetDefaults => 'Restore defaults';

  @override
  String get themeResetDone => 'Default theme restored';

  @override
  String get themeTokenMain => 'Main';

  @override
  String get themeTokenAccent => 'Accent';

  @override
  String get themeTokenBg => 'Background';

  @override
  String get themeTokenText => 'Text';

  @override
  String themeHexCopied(Object hex) {
    return 'Copied $hex';
  }

  @override
  String get themeRatioBodyBg => 'Text/BG';

  @override
  String get themeRatioBodyCard => 'Text/Card';

  @override
  String get themeRatioOnMain => 'On main';

  @override
  String get themeContrastLow => 'Low';

  @override
  String get themeFootnote =>
      'Themes only change colors and wallpaper, not layout, font size, or icon meaning; tap a color value to copy it.';

  @override
  String get meituanBike => 'Meituan Bike';

  @override
  String get helloBike => 'Hello Bike';

  @override
  String get meituanBikeUnavailable =>
      'Can’t open Meituan Bike. Install or update Meituan.';

  @override
  String get helloBikeUnavailable =>
      'Can’t open Hello Bike. Install or update Hello.';

  @override
  String get quickNotes => 'Quick notes';

  @override
  String notesCountShort(Object count) {
    return '$count';
  }

  @override
  String get notesAll => 'View all';

  @override
  String get notesQuickHint => 'Capture an idea or task';

  @override
  String get notesNew => 'New note';

  @override
  String get notesEdit => 'Edit note';

  @override
  String get notesLocked => 'Locked note';

  @override
  String get notesSetPassword => 'Set password';

  @override
  String get notesChangePassword => 'Change password';

  @override
  String get notesRemovePassword => 'Remove password';

  @override
  String get notesUnlock => 'Unlock';

  @override
  String get notesUnlockTitle => 'Unlock note';

  @override
  String get notesLockNow => 'Lock now';

  @override
  String get notesPassword => 'Note password';

  @override
  String get notesPasswordCurrent => 'Current password';

  @override
  String get notesPasswordNew => 'New password';

  @override
  String get notesPasswordRequired => 'Enter a password';

  @override
  String get notesPasswordIncorrect => 'Incorrect password or damaged note.';

  @override
  String get notesPasswordNotice =>
      'The title stays visible. Use at least 8 characters. If you forget the password, the note’s contents can’t be recovered.';

  @override
  String get notesRemovePasswordNotice =>
      'Anyone with access to this app will be able to read and edit this note.';

  @override
  String get notesUnlockFailed => 'Could not unlock this note. Try again.';

  @override
  String get notesRestoreProtected =>
      'Kept locked notes on this device and skipped their older, unencrypted copies.';

  @override
  String get notesActive => 'Notes';

  @override
  String get notesArchive => 'Archive';

  @override
  String get notesArchived => 'Archived';

  @override
  String get notesUnarchive => 'Unarchive';

  @override
  String get notesTrash => 'Trash';

  @override
  String get notesToTrash => 'Move to trash';

  @override
  String get notesTrashed => 'Moved to trash';

  @override
  String get notesRestore => 'Restore';

  @override
  String get notesRestored => 'Note restored';

  @override
  String get notesPurge => 'Delete forever';

  @override
  String get notesConfirmPurge => 'Delete this note forever?';

  @override
  String get notesPurgeHint => 'This action cannot be undone.';

  @override
  String get notesPin => 'Pin';

  @override
  String get notesUnpin => 'Unpin';

  @override
  String get notesColor => 'Color label';

  @override
  String get notesNone => 'No label';

  @override
  String get notesRed => 'Coral';

  @override
  String get notesYellow => 'Amber';

  @override
  String get notesGreen => 'Mint';

  @override
  String get notesBlue => 'Blue';

  @override
  String get notesPurple => 'Lilac';

  @override
  String get notesSearch => 'Search titles or text';

  @override
  String get notesNoMatch => 'No matching notes here';

  @override
  String get notesEmpty => 'No notes yet';

  @override
  String get notesEmptyArchive => 'No archived notes';

  @override
  String get notesEmptyTrash => 'Trash is empty';

  @override
  String get notesTitle => 'Title';

  @override
  String get notesUntitled => 'Untitled';

  @override
  String get notesText => 'Text';

  @override
  String get notesChecklist => 'Checklist';

  @override
  String get notesAddTask => 'Add task';

  @override
  String get notesTaskHint => 'Task';

  @override
  String get notesRemoveTask => 'Remove task';

  @override
  String get notesHint => 'Write a note…';

  @override
  String get notesMarkdownHint => 'Write in Markdown and tap Preview';

  @override
  String get notesPreview => 'Preview';

  @override
  String get notesSource => 'Edit source';

  @override
  String get notesDetails => 'Note details';

  @override
  String get notesCreated => 'Created';

  @override
  String get notesModified => 'Modified';

  @override
  String get notesAutoSaved => 'Saved';

  @override
  String get notesSaving => 'Saving…';

  @override
  String get notesSaveFailed => 'Could not save. Try again.';

  @override
  String get notesLoadFailed => 'Could not load notes';

  @override
  String get notesUnreadable =>
      'Some notes could not be read. The original files were kept.';

  @override
  String get notesRetry => 'Retry';

  @override
  String get notesDiscard => 'Discard changes';

  @override
  String get notesKeepEditing => 'Keep editing';

  @override
  String get notesUnsaved => 'Leaving now will discard unsaved changes.';

  @override
  String get notesActions => 'More actions';

  @override
  String get notesDone => 'Done';

  @override
  String get settings => 'Settings';

  @override
  String get settingsSheetHint => 'Language, theme and backups';

  @override
  String get backupMenuTitle => 'Backup & restore';

  @override
  String get exitApp => 'Exit';

  @override
  String get confirmExit => 'Confirm exit';

  @override
  String get exitQuestion => 'Are you sure you want to exit the app?';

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
  String get callBlockerRoleRevoked =>
      'Call screening authorization was lost. Re-authorize to keep blocking calls.';

  @override
  String get callBlockerEnableHint =>
      'Android asks for call screening permission when you turn this on. It keeps working after you leave this screen.';

  @override
  String get callBlockerPrivacy =>
      'Saved contacts always ring. All matching happens on this device.';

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
  String get callBlockerCityClearConfirm => 'Clear all selected city rules?';

  @override
  String get callBlockerCityNoMatches => 'No matching cities.';

  @override
  String get callBlockerCityDataMissing => 'City data could not be loaded.';

  @override
  String get callBlockerCityUnknown =>
      'If the location is unknown, other enabled rules still apply.';

  @override
  String callBlockerDataCredit(Object license, Object source, Object version) {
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
  String callBlockerLogDetail(Object detail) {
    return 'Matched: $detail';
  }

  @override
  String get callBlockerRefresh => 'Refresh';

  @override
  String get callBlockerRemoveRuleTitle => 'Remove rule';

  @override
  String callBlockerRemoveRuleConfirm(Object value) {
    return 'Remove “$value”?';
  }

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
  String get greetingLateNight => 'It\'s late — time to rest';

  @override
  String greetingMorning(Object name) {
    return 'Good morning, $name';
  }

  @override
  String greetingNoon(Object name) {
    return 'Good afternoon, $name';
  }

  @override
  String greetingAfternoon(Object name) {
    return 'Good afternoon, $name';
  }

  @override
  String greetingEvening(Object name) {
    return 'Good evening, $name';
  }

  @override
  String splashDate(Object date, Object weekday) {
    return '$weekday, $date';
  }

  @override
  String splashDateLunar(Object date, Object lunar, Object weekday) {
    return '$weekday, $date · Lunar $lunar';
  }

  @override
  String get splashBlessingLabel => 'TODAY’S BLESSING';

  @override
  String splashDayPill(Object day, Object year) {
    return 'Day $day of $year';
  }

  @override
  String get dataSet => 'Set data plan';

  @override
  String get dataTitle => 'Mobile data';

  @override
  String get usageTitle => 'Daily data usage';

  @override
  String usageMonthTotal(String amount) {
    return '$amount used this month';
  }

  @override
  String get dataCalculated => 'Automatic';

  @override
  String get dataGrantBalance => 'Allow usage access';

  @override
  String get usageToday => 'Today';

  @override
  String get usageDownload => 'Download';

  @override
  String get usageUpload => 'Upload';

  @override
  String get usageSource => 'All SIMs on this device · Wi-Fi excluded';

  @override
  String get usageGrantInfo =>
      'Allow usage access for this app to see daily mobile data use this month.';

  @override
  String get usageGrant => 'Open settings';

  @override
  String get usageUnavailable =>
      'Daily data usage is unavailable on this device.';

  @override
  String get usageFailed => 'Could not load mobile data usage.';

  @override
  String get usageRetry => 'Retry';

  @override
  String get usageSettingsFailed =>
      'Could not open settings. Search for Usage access in system settings.';

  @override
  String get dataTotal => 'Total data';

  @override
  String get dataLeft => 'Data left';

  @override
  String dataRemaining(String amount) {
    return '$amount GB left';
  }

  @override
  String get dataInvalid =>
      'Enter a positive total and a balance between zero and the total, with up to three decimal places.';

  @override
  String get dataSave => 'Save';

  @override
  String get dataClear => 'Clear data';

  @override
  String get dataSaveFailed => 'Could not update data. Please try again.';

  @override
  String get holidayNewYear => 'New Year';

  @override
  String get holidaySpringFestival => 'Spring Festival';

  @override
  String get holidayQingming => 'Qingming';

  @override
  String get holidayLabourDay => 'Labour Day';

  @override
  String get holidayDragonBoat => 'Dragon Boat Festival';

  @override
  String get holidayMidAutumn => 'Mid-Autumn Festival';

  @override
  String get holidayNationalDay => 'National Day';

  @override
  String holidayCountdown(int days, String holiday) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days to $holiday',
      one: '1 day to $holiday',
    );
    return '$_temp0';
  }

  @override
  String holidayToday(Object holiday) {
    return 'Today is $holiday';
  }

  @override
  String holidayUnderway(Object holiday) {
    return '$holiday holiday';
  }

  @override
  String get holidayCombined => 'Mid-Autumn & National Day';

  @override
  String get holidayListTitle => 'Public holidays';

  @override
  String holidayYear(int year) {
    return '$year';
  }

  @override
  String get holidayPreviousYear => 'Previous year';

  @override
  String get holidayNextYear => 'Next year';

  @override
  String get holidayCurrentYear => 'This year';

  @override
  String holidayDaysUntil(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'In $days days',
      one: 'In 1 day',
    );
    return '$_temp0';
  }

  @override
  String holidayDaysPast(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days ago',
      one: '1 day ago',
    );
    return '$_temp0';
  }

  @override
  String get holidayOngoing => 'In progress';

  @override
  String get holidayIsToday => 'Today';

  @override
  String holidayBreakLength(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days off',
      one: '1 day off',
    );
    return '$_temp0';
  }

  @override
  String holidayMakeup(String dates) {
    return 'Work on $dates';
  }

  @override
  String get holidayNoMakeup => 'No make-up workdays';

  @override
  String get holidayDatesOnly =>
      'Festival dates only. Schedule unavailable for this year.';

  @override
  String get networkControl => 'Network control';

  @override
  String get networkBlock => 'Block internet access';

  @override
  String get networkAllow => 'Internet allowed';

  @override
  String get networkUserApps => 'Uninstallable apps';

  @override
  String get networkSystemApps => 'System apps';

  @override
  String get networkAll => 'All';

  @override
  String get networkData => 'Data';

  @override
  String get networkWifi => 'WLAN';

  @override
  String networkAppsCount(Object count, Object restricted) {
    return '$count apps · $restricted restricted';
  }

  @override
  String get networkFilterData => 'Data restricted';

  @override
  String get networkFilterWifi => 'WLAN restricted';

  @override
  String get networkSearchHint => 'Search app names';

  @override
  String get networkEmptyTitle => 'No matching apps';

  @override
  String get networkEmptyHint => 'Try another name or clear the filters';

  @override
  String get networkHint =>
      'After you turn off a permission, the app cannot send or receive data on that network.';

  @override
  String get networkMobileData => 'Mobile data';

  @override
  String get networkMobileDataHint => 'Use cellular networks';

  @override
  String get networkWifiHint => 'Use wireless networks';

  @override
  String get networkBackgroundData => 'Background data';

  @override
  String get networkBackgroundDataHint =>
      'Allow internet access in the background';

  @override
  String get networkRoamingData => 'Roaming data';

  @override
  String get networkRoamingDataHint => 'Allow data while roaming abroad';

  @override
  String get networkRestoreDefaults => 'Restore defaults';

  @override
  String get networkRestoredDefaults => 'Default permissions restored';

  @override
  String get networkSearch => 'Search apps';

  @override
  String get networkNoApps => 'No apps to show';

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
  String get myNovels => 'Novels';

  @override
  String get mine => 'Me';

  @override
  String get novelShelfEmpty =>
      'Import TXT, EPUB, PDF or DOCX files from your device.';

  @override
  String get novelExpandImage => 'Zoom image';

  @override
  String get novelExpandTable => 'View full table';

  @override
  String get novelPdfOriginal => 'Original';

  @override
  String get novelPdfReflow => 'Reading mode';

  @override
  String novelPdfPage(int page) {
    return 'Page $page';
  }

  @override
  String get novelPdfNoText =>
      'No extractable text on this page. Switch to the original to view it.';

  @override
  String get novelPdfPrev => 'Previous page';

  @override
  String get novelPdfNext => 'Next page';

  @override
  String get novelPdfSlider => 'Drag to change page';

  @override
  String get novelInvalidFile =>
      'This file has an invalid format, is encrypted or is damaged.';

  @override
  String novelImportPartial(Object count, Object failed) {
    return 'Imported $count books. Could not read $failed files.';
  }

  @override
  String get novelStartReading => 'Start reading';

  @override
  String novelContinueReading(Object percent) {
    return 'Continue · $percent%';
  }

  @override
  String novelChapterProgress(Object current, Object total) {
    return 'Chapter $current of $total';
  }

  @override
  String get novelPreviousChapter => 'Previous chapter';

  @override
  String get novelNextChapter => 'Next chapter';

  @override
  String get novelCatalog => 'Chapters';

  @override
  String get novelNoChapters => 'No table of contents available.';

  @override
  String get novelLoading => 'Loading novel…';

  @override
  String novelLoadFailed(Object error) {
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
  String novelImportSuccess(Object count) {
    return 'Imported $count novel(s)';
  }

  @override
  String novelImportFailed(Object error) {
    return 'Import failed: $error';
  }

  @override
  String get novelSettings => 'Settings';

  @override
  String get novelFont => 'Font';

  @override
  String get novelFontDefault => 'System default';

  @override
  String get novelFontImport => 'Import font';

  @override
  String get novelFontInvalid =>
      'Choose a Chinese font in TTF, OTF or TTC format (up to 64 MB).';

  @override
  String get novelFontUnavailable =>
      'Unable to load this font. Choose another font.';

  @override
  String get novelAppearance => 'Appearance';

  @override
  String get novelBack => 'Back';

  @override
  String get novelPageTurn => 'Page turn';

  @override
  String get novelPageTurnHorizontal => 'Swipe left/right';

  @override
  String get novelPageTurnVertical => 'Swipe up/down';

  @override
  String get novelPageTurnSimulation => 'Page curl';

  @override
  String get novelLineSpacing => 'Line spacing';

  @override
  String get novelLineSpacingCompact => 'Compact';

  @override
  String get novelLineSpacingNormal => 'Normal';

  @override
  String get novelLineSpacingLoose => 'Loose';

  @override
  String get novelFirstLineIndent => 'First-line indent';

  @override
  String get novelFirstLineFlush => 'Flush left';

  @override
  String get novelFirstLineIndentOn => 'Indented';

  @override
  String get novelResetDefaults => 'Reset to default';

  @override
  String get novelReaderSettings => 'Reader settings';

  @override
  String get novelChapterSlider => 'Drag to switch chapters';

  @override
  String get novelCatalogGoCurrent => 'Go to current';

  @override
  String get novelCatalogGoBottom => 'Go to bottom';

  @override
  String get novelCatalogGoTop => 'Go to top';

  @override
  String get novelDelete => 'Delete';

  @override
  String novelDeleteConfirm(Object title) {
    return 'Delete \"$title\"? This cannot be undone.';
  }

  @override
  String get novelDeleteSuccess => 'Novel deleted';

  @override
  String novelDeleteFailed(Object error) {
    return 'Delete failed: $error';
  }

  @override
  String get novelSearchHint => 'Search title or author';

  @override
  String get novelAddBook => 'Add book';

  @override
  String novelReadPercent(Object percent) {
    return 'Read $percent%';
  }

  @override
  String get novelNotStarted => 'Not started';

  @override
  String get novelContinue => 'Continue reading';

  @override
  String get novelUnknownAuthor => 'Unknown author';

  @override
  String get novelSearchEmpty => 'No matching book';

  @override
  String get novelSearchEmptyHint => 'Try another title or author keyword';

  @override
  String get novelMoreActions => 'More actions';

  @override
  String get novelRefresh => 'Refresh shelf';

  @override
  String get phoneSms => 'Comms';

  @override
  String get phoneSmsModeCall => 'Calls';

  @override
  String get phoneSmsModeSms => 'Messages';

  @override
  String get phoneSmsCallLog => 'Recents';

  @override
  String get phoneSmsCallFilter => 'Filter calls';

  @override
  String get phoneSmsAllCalls => 'All';

  @override
  String get phoneSmsNoMissedCalls => 'No missed calls.';

  @override
  String get phoneSmsCallBack => 'Call back';

  @override
  String get phoneSmsAddContact => 'Add';

  @override
  String get phoneSmsCallBackConfirm => 'Call this number back?';

  @override
  String get phoneSmsUnsavedNumber => 'Unsaved number';

  @override
  String get phoneSmsSaveContact => 'Save contact';

  @override
  String get phoneSmsNoCalls => 'No recent calls.';

  @override
  String get phoneSmsIncoming => 'Incoming';

  @override
  String get phoneSmsOutgoing => 'Outgoing';

  @override
  String get phoneSmsMissed => 'Missed';

  @override
  String get phoneSmsToday => 'Today';

  @override
  String get phoneSmsYesterday => 'Yesterday';

  @override
  String get phoneSmsDialPad => 'Dial pad';

  @override
  String get phoneSmsBackspace => 'Delete';

  @override
  String get phoneSmsSendSms => 'Message';

  @override
  String get phoneSmsNumberInvalid => 'Enter a valid number.';

  @override
  String get phoneSmsConversations => 'Conversations';

  @override
  String get phoneSmsNoConversations => 'No messages yet.';

  @override
  String get phoneSmsNewSms => 'New message';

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
  String get phoneSmsPermContactsTitle => 'Contacts permission needed';

  @override
  String get phoneSmsPermContactsBody =>
      'Allow access to contacts to show saved names for calls and messages.';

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
  String get phoneSmsDeleteCallTitle => 'Delete call record';

  @override
  String get phoneSmsDeleteCallConfirm => 'Delete this call record?';

  @override
  String get phoneSmsDeleteConversationTitle => 'Delete conversation';

  @override
  String get phoneSmsDeleteConversationConfirm => 'Delete this conversation?';

  @override
  String get phoneSmsDeleteMessageTitle => 'Delete message';

  @override
  String get phoneSmsDeleteMessageConfirm => 'Delete this message?';

  @override
  String get phoneSmsCopyMessage => 'Copy message';

  @override
  String get phoneSmsMessageCopied => 'Message copied';

  @override
  String get phoneSmsBlock => 'Block';

  @override
  String get phoneSmsUnblock => 'Unblock';

  @override
  String phoneSmsBlocked(Object number) {
    return 'Blocked $number';
  }

  @override
  String phoneSmsUnblocked(Object number) {
    return 'Unblocked $number';
  }

  @override
  String get phoneSmsBlockFailed =>
      'Could not add this number to the block list.';

  @override
  String get phoneSmsUnblockFailed =>
      'Could not remove this number from the block list.';

  @override
  String get phoneSmsBlockUnsupported =>
      'Blocking is not supported on this device.';

  @override
  String get phoneSmsBatchDelete => 'Batch delete';

  @override
  String get phoneSmsSelectItems => 'Tap to select';

  @override
  String get phoneSmsSelectAll => 'Select all';

  @override
  String get phoneSmsDeselectAll => 'Deselect all';

  @override
  String phoneSmsDeleteSelectedConfirm(Object count) {
    return 'Delete $count selected item(s)?';
  }

  @override
  String phoneSmsDeletedSelected(Object count) {
    return 'Deleted $count item(s)';
  }

  @override
  String phoneSmsSelectedCount(Object count) {
    return '$count selected';
  }

  @override
  String get phoneSmsBackToTop => 'Back to top';

  @override
  String get phoneSmsAndroidOnly => 'Phone & SMS requires Android 10 or later.';

  @override
  String get phoneSmsCodeCopied => 'Verification code copied';

  @override
  String get phoneSmsVerificationMessage => 'Verification message';

  @override
  String get phoneSmsVerificationCode => 'Verification code';

  @override
  String get phoneSmsCopyCode => 'Copy code';

  @override
  String get phoneSmsShowOriginal => 'Show original';

  @override
  String get phoneSmsShowCard => 'Show card';

  @override
  String get phoneSmsUpdateContact => 'Add to existing contact';

  @override
  String get phoneSmsAddToBlacklist => 'Add to blocklist';

  @override
  String get phoneSmsRemoveFromBlacklist => 'Remove from blocklist';

  @override
  String get phoneSmsBlockInactive =>
      'Added to the blocklist. Turn on SMS blocking in spam settings.';

  @override
  String phoneSmsDeleteThreadWarning(String address) {
    return 'Delete all messages with $address? This cannot be undone.';
  }

  @override
  String get phoneSmsCopyNumber => 'Copy number';

  @override
  String get phoneSmsNumberCopied => 'Number copied';

  @override
  String get phoneSmsLinkFailed => 'Could not open the link';

  @override
  String get contacts => 'Contacts';

  @override
  String get contactsAndroidOnly => 'Contacts requires Android 10 or later.';

  @override
  String get contactsPermTitle => 'Contacts permission needed';

  @override
  String get contactsPermBody =>
      'Allow access to contacts to view and manage them here.';

  @override
  String get contactsPermWriteDenied =>
      'Permission to modify contacts was not granted.';

  @override
  String get contactsAdd => 'New contact';

  @override
  String get contactSearchHint => 'Search name or number';

  @override
  String get contactsEmpty => 'No contacts yet.';

  @override
  String get contactsNoMatches => 'No matching contacts.';

  @override
  String get contactsNoNumber => 'No phone numbers';

  @override
  String get contactsLoadFailed => 'Could not load contacts.';

  @override
  String get contactsMissing => 'This contact no longer exists.';

  @override
  String get contactEditTitle => 'Edit contact';

  @override
  String get contactNameLabel => 'Name';

  @override
  String get contactNameHint => 'Contact name';

  @override
  String get contactNameRequired => 'Enter a name.';

  @override
  String get contactPhoneLabel => 'Phone';

  @override
  String get contactPhoneHint => 'Phone number';

  @override
  String get contactAddPhone => 'Add number';

  @override
  String get contactRemovePhone => 'Remove number';

  @override
  String get contactSave => 'Save';

  @override
  String get contactSaveFailed => 'Could not save the contact.';

  @override
  String get contactDeleteTitle => 'Delete contact';

  @override
  String contactDeleteConfirm(Object name) {
    return 'Delete “$name”?';
  }

  @override
  String get contactDeleteFailed => 'Could not delete the contact.';

  @override
  String get contactCall => 'Call';

  @override
  String get contactCallFailed => 'Could not start the call.';

  @override
  String get contactMessage => 'Message';

  @override
  String get contactEdit => 'Edit';

  @override
  String contactsCountShort(Object count) {
    return '$count contacts';
  }

  @override
  String get backupSecurityTitle => 'Backup security';

  @override
  String get backupSecurityNotice =>
      'You’ll need your password on a new device or after reinstalling. Keep it safe. Encrypted backups can’t be recovered without it.';

  @override
  String get backupSecurityEncryption => 'Encrypt backup files';

  @override
  String get backupSecurityRemember =>
      'Remember backup password on this device';

  @override
  String get backupSecurityRemembered => 'Saved';

  @override
  String get backupSecurityNotRemembered => 'Not saved';

  @override
  String get backupSecuritySet => 'Set backup password';

  @override
  String get backupSecurityChange => 'Change backup password';

  @override
  String get backupSecurityChangeNotice =>
      'The new password applies only to future backups. Keep your old password to restore earlier backups.';

  @override
  String get backupSecurityForget => 'Forget saved password';

  @override
  String get backupSecurityForgetNotice =>
      'You’ll need to enter the original password to restore encrypted backups. Make sure you have it saved elsewhere.';

  @override
  String get backupSecurityDisable => 'Turn off backup encryption';

  @override
  String get backupSecurityDisableNotice =>
      'Anyone with the exported file will be able to read its contents. Only encrypted files can be uploaded to Nutstore.';

  @override
  String get backupSecurityUnlock => 'Unlock backup';

  @override
  String get backupSecurityUnlockNotice =>
      'Enter the password you used to create this backup.';

  @override
  String get backupSecurityPassword => 'Backup password';

  @override
  String get backupSecurityRepeat => 'Confirm password';

  @override
  String get backupSecurityMinLength => 'Use at least 8 characters';

  @override
  String get backupSecurityMismatch => 'Passwords don’t match';

  @override
  String get backupSecurityRequired => 'Enter your backup password';

  @override
  String get backupSecurityIncorrect =>
      'The password is incorrect or the backup is damaged. Try again.';

  @override
  String get backupSecurityShow => 'Show password';

  @override
  String get backupSecurityHide => 'Hide password';

  @override
  String get backupExport => 'Export';

  @override
  String get backupImport => 'Import';

  @override
  String get backupExportHint =>
      'Documents/inTaroAdo\nEncrypted, including trash';

  @override
  String get backupPlainHint =>
      'Documents/inTaroAdo\nUnencrypted, including trash';

  @override
  String get backupEncrypted => 'Encrypted';

  @override
  String get backupUnencrypted => 'Unencrypted';

  @override
  String get backupProtectionOn => 'On';

  @override
  String get backupProtectionOff => 'Off · Local plaintext only';

  @override
  String get backupSecuritySaved => 'Backup security settings updated';

  @override
  String get backupKeyFailed =>
      'Could not save or remove the password. Check your device security settings.';

  @override
  String get backupKeyNotSaved =>
      'Done, but this device could not remember the password. Keep it safe.';

  @override
  String get backupRejected => 'Invalid, damaged or unsupported backup';

  @override
  String get backupTooLarge => 'Backup contents exceed 64 MiB';

  @override
  String get backupPickFile => 'Choose a backup file';

  @override
  String get backupConverting => 'Encrypting backup…';

  @override
  String get backupConvert => 'Save encrypted copy';

  @override
  String get backupConverted =>
      'Encrypted copy saved. The original is still unencrypted.';

  @override
  String get backupConvertUpload =>
      'The latest backup is unencrypted. Save and sync an encrypted copy to Nutstore? The original will be kept.';

  @override
  String get backupEncryptedOnly =>
      'Saved locally without encryption. Nothing uploaded to Nutstore.';

  @override
  String get backupSyncedCopy =>
      'Encrypted copy synced. The original is still unencrypted.';

  @override
  String get backupCloudSyncFailed =>
      'Sync failed. Check your Nutstore settings and connection.';

  @override
  String get backupNoRecords => 'No saved backups';

  @override
  String backupLatestRecord(String time) {
    return 'Latest: $time';
  }

  @override
  String get backupImportHint => 'Select a saved backup to restore';

  @override
  String get backupLatestBadge => 'Latest';

  @override
  String get backupExporting => 'Exporting…';

  @override
  String backupExportSuccess(String name) {
    return 'Exported: $name';
  }

  @override
  String backupExportFailed(String error) {
    return 'Export failed: $error';
  }

  @override
  String get backupImporting => 'Restoring…';

  @override
  String backupImportSuccess(String name) {
    return 'Restored: $name';
  }

  @override
  String get backupNotesRestored => 'Backup restored';

  @override
  String backupImportFailed(String error) {
    return 'Import failed: $error';
  }

  @override
  String backupRestoreConfirm(String time) {
    return 'Restore the backup from $time? This replaces your settings and matching notes with the saved versions. Other local notes are kept.';
  }

  @override
  String get backupConfirm => 'Restore';

  @override
  String get backupPartialWarning =>
      'Some data could not be restored; check permissions.';

  @override
  String get backupStorageUnavailable =>
      'Backup storage is unavailable on this device';

  @override
  String get cloudSync => 'Nutstore';

  @override
  String get cloudNotConfigured => 'Not configured';

  @override
  String cloudConfigured(String user) {
    return 'Connected: $user';
  }

  @override
  String get cloudAutoUploadOn => 'Auto-upload on';

  @override
  String get cloudAutoUploadOff => 'Auto-upload off';

  @override
  String get cloudServerLabel => 'Server URL';

  @override
  String get cloudDirLabel => 'Remote folder';

  @override
  String get cloudUserLabel => 'Account (email)';

  @override
  String get cloudPasswordLabel => 'App password';

  @override
  String get cloudPasswordHint =>
      'Generate in Nutstore Account → Security → Third-party apps, not your login password';

  @override
  String get cloudAutoUpload => 'Auto-upload to Nutstore after export';

  @override
  String get cloudTest => 'Test connection';

  @override
  String get cloudTesting => 'Connecting…';

  @override
  String get cloudTestOk => 'Nutstore connection OK';

  @override
  String get cloudSaved => 'Nutstore settings saved';

  @override
  String get cloudSyncNow => 'Sync latest backup to Nutstore';

  @override
  String get cloudSynced => 'Latest backup synced to Nutstore';

  @override
  String get cloudNoLocalBackup => 'No local backup yet; export first';

  @override
  String get cloudTestFailed =>
      'Connection failed; check URL, account and app password';

  @override
  String get cloudSave => 'Save';

  @override
  String get cloudClear => 'Clear';

  @override
  String get cloudCleared => 'Nutstore config cleared';

  @override
  String get cloudPrivacyNote =>
      'Only encrypted backups are uploaded. They include notes, trash, contacts and settings. Keep the original backup password for recovery.';

  @override
  String get cloudExportedAndUploaded => 'Exported and synced to Nutstore';

  @override
  String get cloudUploadFailed => 'Exported, but Nutstore sync failed';

  @override
  String get cloudOnlyBadge => 'Cloud';

  @override
  String get cloudRequiredFields => 'Enter account and app password';

  @override
  String get backupDelete => 'Delete';

  @override
  String backupDeleteFailed(String error) {
    return 'Delete failed: $error';
  }
}
