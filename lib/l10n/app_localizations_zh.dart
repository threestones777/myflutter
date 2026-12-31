// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get language => '语言';

  @override
  String get theme => '主题';

  @override
  String get languageSheetDesc => '切换后界面文案与日期格式随之更新';

  @override
  String get languageZhMeta => '简体';

  @override
  String languageSwitched(Object language) {
    return '语言已切换为 $language';
  }

  @override
  String get cancel => '取消';

  @override
  String get confirm => '确认';

  @override
  String get chinese => '中文';

  @override
  String get english => '英文';

  @override
  String get themeModeTitle => '显示模式';

  @override
  String get themeDay => '白天';

  @override
  String get themeNight => '夜晚';

  @override
  String get themeDayThemes => '白天主题';

  @override
  String get themeNightThemes => '夜晚主题';

  @override
  String get themeActiveDaySubtitle => '白天主题 · 当前生效';

  @override
  String get themeActiveNightSubtitle => '夜晚主题 · 当前生效';

  @override
  String themeApplied(Object group, Object name) {
    return '已应用「$name」· $group';
  }

  @override
  String get themeModeDayToast => '仅显示白天主题';

  @override
  String get themeModeNightToast => '仅显示夜晚主题';

  @override
  String get themeResetDefaults => '恢复默认';

  @override
  String get themeResetDone => '已恢复默认主题';

  @override
  String get themeTokenMain => '主色';

  @override
  String get themeTokenAccent => '辅色';

  @override
  String get themeTokenBg => '背景';

  @override
  String get themeTokenText => '正文';

  @override
  String themeHexCopied(Object hex) {
    return '已复制 $hex';
  }

  @override
  String get themeRatioBodyBg => '正文/背景';

  @override
  String get themeRatioBodyCard => '正文/卡片';

  @override
  String get themeRatioOnMain => '主色白字';

  @override
  String get themeContrastLow => '不足';

  @override
  String get themeFootnote => '主题只改变配色与壁纸，不改动布局、字号与图标语义；点击色值可复制';

  @override
  String get meituanBike => '美团单车';

  @override
  String get helloBike => '哈啰骑行';

  @override
  String get meituanBikeUnavailable => '无法打开美团单车，请安装或更新美团';

  @override
  String get helloBikeUnavailable => '无法打开哈啰骑行，请安装或更新哈啰';

  @override
  String get quickNotes => '快速便签';

  @override
  String notesCountShort(Object count) {
    return '$count 条';
  }

  @override
  String get notesAll => '全部';

  @override
  String get notesQuickHint => '随手记下想法和待办';

  @override
  String get notesNew => '新建便签';

  @override
  String get notesEdit => '编辑便签';

  @override
  String get notesLocked => '已加密便签';

  @override
  String get notesSetPassword => '设置密码';

  @override
  String get notesChangePassword => '修改密码';

  @override
  String get notesRemovePassword => '移除密码';

  @override
  String get notesUnlock => '解锁';

  @override
  String get notesUnlockTitle => '解锁便签';

  @override
  String get notesLockNow => '立即锁定';

  @override
  String get notesPassword => '便签密码';

  @override
  String get notesPasswordCurrent => '原密码';

  @override
  String get notesPasswordNew => '新密码';

  @override
  String get notesPasswordRequired => '请输入密码';

  @override
  String get notesPasswordIncorrect => '密码错误或便签已损坏';

  @override
  String get notesPasswordNotice => '加密后标题仍可见。密码至少 8 个字符，忘记密码将无法找回正文。';

  @override
  String get notesRemovePasswordNotice => '移除后，打开应用即可查看和编辑这条便签。';

  @override
  String get notesUnlockFailed => '解锁失败，请重试';

  @override
  String get notesRestoreProtected => '已保留本机加密便签，跳过对应的未加密旧版本。';

  @override
  String get notesActive => '便签';

  @override
  String get notesArchive => '归档';

  @override
  String get notesArchived => '已归档';

  @override
  String get notesUnarchive => '取消归档';

  @override
  String get notesTrash => '回收站';

  @override
  String get notesToTrash => '移入回收站';

  @override
  String get notesTrashed => '已移入回收站';

  @override
  String get notesRestore => '恢复';

  @override
  String get notesRestored => '便签已恢复';

  @override
  String get notesPurge => '永久删除';

  @override
  String get notesConfirmPurge => '永久删除这条便签？';

  @override
  String get notesPurgeHint => '删除后无法恢复便签内容。';

  @override
  String get notesPin => '置顶';

  @override
  String get notesUnpin => '取消置顶';

  @override
  String get notesColor => '颜色标签';

  @override
  String get notesNone => '无标签';

  @override
  String get notesRed => '珊瑚红';

  @override
  String get notesYellow => '琥珀黄';

  @override
  String get notesGreen => '薄荷绿';

  @override
  String get notesBlue => '湖水蓝';

  @override
  String get notesPurple => '丁香紫';

  @override
  String get notesSearch => '搜索标题或正文';

  @override
  String get notesNoMatch => '此处没有匹配的便签';

  @override
  String get notesEmpty => '还没有便签';

  @override
  String get notesEmptyArchive => '还没有归档的便签';

  @override
  String get notesEmptyTrash => '回收站为空';

  @override
  String get notesTitle => '标题';

  @override
  String get notesUntitled => '无标题';

  @override
  String get notesText => '纯文本';

  @override
  String get notesChecklist => '待办清单';

  @override
  String get notesAddTask => '添加待办';

  @override
  String get notesTaskHint => '待办事项';

  @override
  String get notesRemoveTask => '删除待办';

  @override
  String get notesHint => '写点什么…';

  @override
  String get notesMarkdownHint => '用 Markdown 写作，点预览查看效果';

  @override
  String get notesPreview => '预览';

  @override
  String get notesSource => '编辑源码';

  @override
  String get notesDetails => '便签信息';

  @override
  String get notesCreated => '创建时间';

  @override
  String get notesModified => '修改时间';

  @override
  String get notesAutoSaved => '已自动保存';

  @override
  String get notesSaving => '正在保存…';

  @override
  String get notesSaveFailed => '保存失败，请重试';

  @override
  String get notesLoadFailed => '无法读取便签';

  @override
  String get notesUnreadable => '部分便签无法读取，原文件已保留。';

  @override
  String get notesRetry => '重试';

  @override
  String get notesDiscard => '放弃更改';

  @override
  String get notesKeepEditing => '继续编辑';

  @override
  String get notesUnsaved => '更改尚未保存，退出会丢失这些更改。';

  @override
  String get notesActions => '更多操作';

  @override
  String get notesDone => '完成';

  @override
  String get settings => '设置';

  @override
  String get settingsSheetHint => '语言、主题、备份与恢复';

  @override
  String get backupMenuTitle => '备份与恢复';

  @override
  String get exitApp => '退出';

  @override
  String get confirmExit => '确认退出';

  @override
  String get exitQuestion => '您确定要退出应用吗？';

  @override
  String get callBlocker => '骚扰拦截';

  @override
  String get callBlockerAndroidOnly => '骚扰拦截仅支持 Android 10 及以上的 SIM 来电。';

  @override
  String get callBlockerLoadFailed => '无法读取骚扰拦截设置。';

  @override
  String get callBlockerRetry => '重试';

  @override
  String get callBlockerRoleMissing => '未获得来电筛选授权';

  @override
  String get callBlockerRoleHeld => '来电筛选已授权';

  @override
  String get callBlockerRoleRevoked => '来电筛选授权已失效，重新授权后才能继续拦截。';

  @override
  String get callBlockerEnableHint => '首次开启时需在 Android 系统弹窗中授权来电筛选；退出本页面后仍会生效。';

  @override
  String get callBlockerPrivacy => '已保存的联系人始终放行；所有规则仅在本机匹配。';

  @override
  String get callBlockerFailOpen => '读取失败或超时会自动放行。';

  @override
  String get callBlockerMatchOrder => '匹配顺序：白名单 → 完整号码 → 号段 → 城市。';

  @override
  String get callBlockerRoleDenied => '未获得来电筛选授权，拦截未开启。';

  @override
  String get callBlockerRoleFailed => '无法请求来电筛选授权，请稍后重试。';

  @override
  String get callBlockerRoleUnavailable => '当前系统不支持来电筛选授权。';

  @override
  String get callBlockerSaveFailed => '保存规则失败，请重试。';

  @override
  String get callBlockerSettings => '系统默认应用设置';

  @override
  String get callBlockerReauthorize => '重新授权';

  @override
  String get callBlockerRoleRevokeTitle => '取消授权';

  @override
  String get callBlockerRoleRevokeBodyCall =>
      '应用无法自行取消来电筛选授权。请在系统设置 → 默认应用中，将来电筛选应用改为「无」或其他应用。关闭上方开关也会停止拦截。';

  @override
  String get callBlockerRoleRevokeBodySms =>
      '应用无法自行取消默认短信应用。请在系统设置 → 默认应用中，将短信应用切换为其他应用。关闭上方开关也会停止短信拦截。';

  @override
  String get callBlockerNumbersTab => '号段';

  @override
  String get callBlockerPrefixes => '自定义号段';

  @override
  String get callBlockerPrefixesHint => '按号码开头匹配，可填 2–10 位数字，例如 17、400、95。';

  @override
  String get callBlockerAddPrefix => '添加号段';

  @override
  String get callBlockerPrefixInputHint => '只填数字，例如 17 或 400';

  @override
  String get callBlockerPrefixInvalid => '请输入 2–10 位数字的号段。';

  @override
  String get callBlockerPrefixDuplicate => '该号段已存在。';

  @override
  String get callBlockerNoPrefixes => '还没有添加号段。';

  @override
  String get callBlockerExactNumbers => '完整号码';

  @override
  String get callBlockerExactHint => '按完整号码精确匹配，例如 10016。';

  @override
  String get callBlockerAddNumber => '添加号码';

  @override
  String get callBlockerNumberInputHint => '支持 +86、空格和连字符';

  @override
  String get callBlockerNumberInvalid => '请输入 3–15 位有效号码。';

  @override
  String get callBlockerNumberDuplicate => '该号码已存在。';

  @override
  String get callBlockerNoNumbers => '还没有添加号码。';

  @override
  String get callBlockerCities => '城市';

  @override
  String get callBlockerCitiesHint => '按号码归属地判断，与来电人所在城市无关。手机号查前 7 位归属地，固话查区号。';

  @override
  String get callBlockerCitySearch => '搜索城市或省份';

  @override
  String get callBlockerCityMobile => '手机号';

  @override
  String get callBlockerCityLandline => '固话';

  @override
  String get callBlockerCitySelected => '已选城市';

  @override
  String get callBlockerCityClear => '清除城市规则';

  @override
  String get callBlockerCityClearConfirm => '确定清除所有已选的城市规则吗？';

  @override
  String get callBlockerCityNoMatches => '没有匹配的城市。';

  @override
  String get callBlockerCityDataMissing => '无法加载城市归属地数据。';

  @override
  String get callBlockerCityUnknown => '查不到归属地时，按其他已启用规则判断。';

  @override
  String callBlockerDataCredit(Object license, Object source, Object version) {
    return '归属地数据：$source · $version · $license';
  }

  @override
  String get callBlockerWhitelist => '白名单';

  @override
  String get callBlockerWhitelistAdd => '添加白名单号码';

  @override
  String get callBlockerWhitelistHint => '白名单优先于所有拦截规则，命中即放行。';

  @override
  String get callBlockerWhitelistEmpty => '还没有添加白名单号码。';

  @override
  String get callBlockerLog => '拦截记录';

  @override
  String get callBlockerLogTab => '记录';

  @override
  String get callBlockerLogEmpty => '还没有拦截记录。';

  @override
  String get callBlockerLogClear => '清空记录';

  @override
  String get callBlockerLogClearConfirm => '确定清空所有拦截记录吗？';

  @override
  String get callBlockerLogCleared => '已清空拦截记录。';

  @override
  String get callBlockerLogRuleExact => '完整号码';

  @override
  String get callBlockerLogRuleSegment17x => '17x 号段';

  @override
  String get callBlockerLogRule400 => '400 号码';

  @override
  String get callBlockerLogRulePrefix => '号段';

  @override
  String get callBlockerLogRuleCityMobile => '城市 · 手机号';

  @override
  String get callBlockerLogRuleCityLandline => '城市 · 固话';

  @override
  String get callBlockerLogRuleSmsKeyword => '关键字';

  @override
  String callBlockerLogDetail(Object detail) {
    return '命中：$detail';
  }

  @override
  String get callBlockerRefresh => '刷新';

  @override
  String get callBlockerRemoveRuleTitle => '移除规则';

  @override
  String callBlockerRemoveRuleConfirm(Object value) {
    return '确定移除「$value」吗？';
  }

  @override
  String get callBlockerModeCall => '电话';

  @override
  String get callBlockerModeSms => '短信';

  @override
  String get callBlockerSmsRoleHeld => '默认短信应用已授权';

  @override
  String get callBlockerSmsRoleMissing => '未设为默认短信应用';

  @override
  String get callBlockerSmsRoleDenied => '未设为默认短信应用，短信拦截不会生效。';

  @override
  String get callBlockerSmsRoleBody =>
      '系统只允许默认短信应用拦截短信。设为默认后，命中规则的短信会被丢弃并记录，其余短信照常保存并通知。本应用暂不支持彩信。';

  @override
  String get callBlockerSmsRoleAction => '设为默认短信应用';

  @override
  String get callBlockerSmsRoleUnavailable => '当前系统不支持短信应用授权。';

  @override
  String get callBlockerSmsSharedRules => '短信与电话共用号段、完整号码和白名单规则；城市规则仅作用于电话。';

  @override
  String get callBlockerSmsMatchOrder => '短信匹配顺序：白名单 → 完整号码 → 号段 → 关键字。';

  @override
  String get callBlockerKeywords => '拦截关键字';

  @override
  String get callBlockerKeywordsTab => '关键字';

  @override
  String get callBlockerKeywordsHint => '短信内容包含任一关键字即拦截，例如商业短信里的「拒收请回复R」。';

  @override
  String get callBlockerAddKeyword => '添加关键字';

  @override
  String get callBlockerKeywordInputHint => '例如 拒收请回复R';

  @override
  String get callBlockerKeywordInvalid => '请输入 1–30 个字符的关键字。';

  @override
  String get callBlockerKeywordDuplicate => '该关键字已存在。';

  @override
  String get callBlockerNoKeywords => '还没有添加关键字。';

  @override
  String get callBlockerSmsLogEmpty => '还没有拦截短信。';

  @override
  String get callBlockerSmsLogClearConfirm => '确定清空所有短信拦截记录吗？';

  @override
  String get callBlockerSmsContentTitle => '短信内容';

  @override
  String get callBlockerSmsContentHint => '长按记录可查看完整短信内容。';

  @override
  String get close => '关闭';

  @override
  String get greetingLateNight => '夜深了，早点休息';

  @override
  String greetingMorning(Object name) {
    return '早上好，$name';
  }

  @override
  String greetingNoon(Object name) {
    return '中午好，$name';
  }

  @override
  String greetingAfternoon(Object name) {
    return '下午好，$name';
  }

  @override
  String greetingEvening(Object name) {
    return '晚上好，$name';
  }

  @override
  String splashDate(Object date, Object weekday) {
    return '$date $weekday';
  }

  @override
  String splashDateLunar(Object date, Object lunar, Object weekday) {
    return '$date $weekday · 农历$lunar';
  }

  @override
  String get splashBlessingLabel => '今日祝福';

  @override
  String splashDayPill(Object day, Object year) {
    return '$year 第 $day 天';
  }

  @override
  String get dataSet => '设置流量';

  @override
  String get dataTitle => '流量设置';

  @override
  String get usageTitle => '每日流量';

  @override
  String usageMonthTotal(String amount) {
    return '本月已用 $amount';
  }

  @override
  String get dataCalculated => '自动计算';

  @override
  String get dataGrantBalance => '授权查看余量';

  @override
  String get usageToday => '今天';

  @override
  String get usageDownload => '下载';

  @override
  String get usageUpload => '上传';

  @override
  String get usageSource => '本机所有 SIM 卡 · 不含 Wi-Fi';

  @override
  String get usageGrantInfo => '请为本应用开启「使用情况访问权限」，以查看本月每天的移动流量。';

  @override
  String get usageGrant => '去授权';

  @override
  String get usageUnavailable => '此设备暂不支持查看每日流量。';

  @override
  String get usageFailed => '暂时无法读取移动流量。';

  @override
  String get usageRetry => '重试';

  @override
  String get usageSettingsFailed => '无法打开系统设置，请在系统设置中搜索「使用情况访问权限」。';

  @override
  String get dataTotal => '总流量';

  @override
  String get dataLeft => '剩余流量';

  @override
  String dataRemaining(String amount) {
    return '剩余 $amount GB';
  }

  @override
  String get dataInvalid => '总流量须大于 0，剩余流量须在 0 和总流量之间，最多保留三位小数。';

  @override
  String get dataSave => '保存';

  @override
  String get dataClear => '清除数据';

  @override
  String get dataSaveFailed => '更新流量失败，请重试。';

  @override
  String get holidayNewYear => '元旦';

  @override
  String get holidaySpringFestival => '春节';

  @override
  String get holidayQingming => '清明节';

  @override
  String get holidayLabourDay => '劳动节';

  @override
  String get holidayDragonBoat => '端午节';

  @override
  String get holidayMidAutumn => '中秋节';

  @override
  String get holidayNationalDay => '国庆节';

  @override
  String holidayCountdown(int days, String holiday) {
    return '距$holiday还有 $days 天';
  }

  @override
  String holidayToday(Object holiday) {
    return '今天是$holiday';
  }

  @override
  String holidayUnderway(Object holiday) {
    return '$holiday假期中';
  }

  @override
  String get holidayCombined => '中秋国庆';

  @override
  String get holidayListTitle => '法定节假日';

  @override
  String holidayYear(int year) {
    return '$year年';
  }

  @override
  String get holidayPreviousYear => '上一年';

  @override
  String get holidayNextYear => '下一年';

  @override
  String get holidayCurrentYear => '回到今年';

  @override
  String holidayDaysUntil(int days) {
    return '还有 $days 天';
  }

  @override
  String holidayDaysPast(int days) {
    return '已过 $days 天';
  }

  @override
  String get holidayOngoing => '假期中';

  @override
  String get holidayIsToday => '今天';

  @override
  String holidayBreakLength(int days) {
    return '放假 $days 天';
  }

  @override
  String holidayMakeup(String dates) {
    return '补班 $dates';
  }

  @override
  String get holidayNoMakeup => '无需补班';

  @override
  String get holidayDatesOnly => '仅显示节日日期，暂未收录该年调休安排';

  @override
  String get networkControl => '联网控制';

  @override
  String get networkBlock => '禁止联网';

  @override
  String get networkAllow => '允许联网';

  @override
  String get networkUserApps => '可卸载应用';

  @override
  String get networkSystemApps => '系统应用';

  @override
  String get networkAll => '全部';

  @override
  String get networkData => '数据';

  @override
  String get networkWifi => 'WLAN';

  @override
  String networkAppsCount(Object count, Object restricted) {
    return '$count 个应用 · $restricted 个受限';
  }

  @override
  String get networkFilterData => '数据受限';

  @override
  String get networkFilterWifi => 'WLAN 受限';

  @override
  String get networkSearchHint => '搜索应用名称';

  @override
  String get networkEmptyTitle => '没有匹配的应用';

  @override
  String get networkEmptyHint => '换个名称或清除筛选条件试试';

  @override
  String get networkHint => '关闭某个应用的权限后，它将无法在对应网络下收发数据。';

  @override
  String get networkMobileData => '移动数据';

  @override
  String get networkMobileDataHint => '使用蜂窝网络访问';

  @override
  String get networkWifiHint => '使用无线网络访问';

  @override
  String get networkBackgroundData => '后台数据';

  @override
  String get networkBackgroundDataHint => '应用切到后台后仍可联网';

  @override
  String get networkRoamingData => '漫游数据';

  @override
  String get networkRoamingDataHint => '境外漫游时是否可用';

  @override
  String get networkRestoreDefaults => '恢复默认';

  @override
  String get networkRestoredDefaults => '已恢复默认权限';

  @override
  String get networkSearch => '搜索应用';

  @override
  String get networkNoApps => '没有可显示的应用';

  @override
  String get networkInterrupted => '联网控制已中断，可恢复已保存的规则。';

  @override
  String get networkRestore => '恢复规则';

  @override
  String get networkSettings => 'VPN 设置';

  @override
  String get networkLockdown =>
      '请在 Android 的 VPN 设置中关闭「无 VPN 时阻止连接」，让其他应用正常联网。';

  @override
  String get networkPermissionDenied => '未获得 VPN 授权。';

  @override
  String get networkApplyFailed => '更新联网权限失败，请重试。';

  @override
  String get networkLoadFailed => '无法读取联网控制状态。';

  @override
  String get networkRetry => '重试';

  @override
  String get networkAndroidOnly => '联网控制支持 Android。';

  @override
  String get myNovels => '小说';

  @override
  String get mine => '我的';

  @override
  String get novelShelfEmpty => '可从本地导入 TXT、EPUB、PDF 和 DOCX 文件。';

  @override
  String get novelExpandImage => '放大图片';

  @override
  String get novelExpandTable => '查看完整表格';

  @override
  String get novelPdfOriginal => '原版';

  @override
  String get novelPdfReflow => '阅读模式';

  @override
  String novelPdfPage(int page) {
    return '第 $page 页';
  }

  @override
  String get novelPdfNoText => '该页没有可提取的文字，请切换到原版查看。';

  @override
  String get novelPdfPrev => '上一页';

  @override
  String get novelPdfNext => '下一页';

  @override
  String get novelPdfSlider => '拖动切换页码';

  @override
  String get novelInvalidFile => '文件格式不正确、已加密或内容损坏。';

  @override
  String novelImportPartial(Object count, Object failed) {
    return '成功导入 $count 本，$failed 本无法读取。';
  }

  @override
  String get novelStartReading => '开始阅读';

  @override
  String novelContinueReading(Object percent) {
    return '继续阅读 · $percent%';
  }

  @override
  String novelChapterProgress(Object current, Object total) {
    return '第 $current / $total 章';
  }

  @override
  String get novelPreviousChapter => '上一章';

  @override
  String get novelNextChapter => '下一章';

  @override
  String get novelCatalog => '目录';

  @override
  String get novelNoChapters => '暂无目录。';

  @override
  String get novelLoading => '正在加载小说…';

  @override
  String novelLoadFailed(Object error) {
    return '加载小说失败：$error';
  }

  @override
  String get novelRetry => '重试';

  @override
  String get novelFontSize => '字号';

  @override
  String get novelTheme => '背景';

  @override
  String get novelNoContent => '本章暂无内容。';

  @override
  String get novelImport => '导入小说';

  @override
  String novelImportSuccess(Object count) {
    return '已导入 $count 本小说';
  }

  @override
  String novelImportFailed(Object error) {
    return '导入失败：$error';
  }

  @override
  String get novelSettings => '设置';

  @override
  String get novelFont => '字体';

  @override
  String get novelFontDefault => '跟随系统';

  @override
  String get novelFontImport => '导入字体';

  @override
  String get novelFontInvalid => '请选择可用的中文字体文件（TTF、OTF 或 TTC，最大 64 MB）。';

  @override
  String get novelFontUnavailable => '无法加载该字体，请重新选择。';

  @override
  String get novelAppearance => '外观';

  @override
  String get novelBack => '返回';

  @override
  String get novelPageTurn => '翻页方式';

  @override
  String get novelPageTurnHorizontal => '左右滑动';

  @override
  String get novelPageTurnVertical => '上下滑动';

  @override
  String get novelPageTurnSimulation => '仿真翻页';

  @override
  String get novelLineSpacing => '行距';

  @override
  String get novelLineSpacingCompact => '紧凑';

  @override
  String get novelLineSpacingNormal => '标准';

  @override
  String get novelLineSpacingLoose => '宽松';

  @override
  String get novelFirstLineIndent => '首行缩进';

  @override
  String get novelFirstLineFlush => '首行顶格';

  @override
  String get novelFirstLineIndentOn => '首行缩进';

  @override
  String get novelResetDefaults => '恢复默认';

  @override
  String get novelReaderSettings => '阅读设置';

  @override
  String get novelChapterSlider => '拖动切换章节';

  @override
  String get novelCatalogGoCurrent => '去当前';

  @override
  String get novelCatalogGoBottom => '去底部';

  @override
  String get novelCatalogGoTop => '去顶部';

  @override
  String get novelDelete => '删除';

  @override
  String novelDeleteConfirm(Object title) {
    return '确定删除《$title》吗？删除后无法恢复。';
  }

  @override
  String get novelDeleteSuccess => '已删除小说';

  @override
  String novelDeleteFailed(Object error) {
    return '删除失败：$error';
  }

  @override
  String get novelSearchHint => '搜索书名或作者';

  @override
  String get novelAddBook => '添加书籍';

  @override
  String novelReadPercent(Object percent) {
    return '读过 $percent%';
  }

  @override
  String get novelNotStarted => '未开始';

  @override
  String get novelContinue => '继续阅读';

  @override
  String get novelUnknownAuthor => '未知作者';

  @override
  String get novelSearchEmpty => '没有找到这本书';

  @override
  String get novelSearchEmptyHint => '换个书名或作者关键词试试';

  @override
  String get novelMoreActions => '更多操作';

  @override
  String get novelRefresh => '刷新书架';

  @override
  String get phoneSms => '通讯';

  @override
  String get phoneSmsModeCall => '电话';

  @override
  String get phoneSmsModeSms => '短信';

  @override
  String get phoneSmsCallLog => '通话记录';

  @override
  String get phoneSmsCallFilter => '筛选通话记录';

  @override
  String get phoneSmsAllCalls => '全部';

  @override
  String get phoneSmsNoMissedCalls => '还没有未接来电。';

  @override
  String get phoneSmsCallBack => '回拨';

  @override
  String get phoneSmsAddContact => '添加';

  @override
  String get phoneSmsCallBackConfirm => '是否回拨该号码？';

  @override
  String get phoneSmsUnsavedNumber => '未保存的号码';

  @override
  String get phoneSmsSaveContact => '保存联系人';

  @override
  String get phoneSmsNoCalls => '还没有通话记录。';

  @override
  String get phoneSmsIncoming => '呼入';

  @override
  String get phoneSmsOutgoing => '呼出';

  @override
  String get phoneSmsMissed => '未接';

  @override
  String get phoneSmsToday => '今天';

  @override
  String get phoneSmsYesterday => '昨天';

  @override
  String get phoneSmsDialPad => '拨号盘';

  @override
  String get phoneSmsBackspace => '删除';

  @override
  String get phoneSmsSendSms => '发短信';

  @override
  String get phoneSmsNumberInvalid => '请输入有效号码。';

  @override
  String get phoneSmsConversations => '短信会话';

  @override
  String get phoneSmsNoConversations => '还没有短信。';

  @override
  String get phoneSmsNewSms => '新短信';

  @override
  String get phoneSmsRecipient => '收件人号码';

  @override
  String get phoneSmsMessageHint => '输入短信内容';

  @override
  String get phoneSmsSend => '发送';

  @override
  String get phoneSmsSendFailed => '短信发送失败。';

  @override
  String get phoneSmsEmptyThread => '还没有消息，发一条短信吧。';

  @override
  String get phoneSmsRoleMissing => '未设为默认电话应用';

  @override
  String get phoneSmsRoleBody =>
      '设为默认电话应用后，来电与去电界面由本应用提供，从而替换系统自带的电话。未设置时，拨号会交给系统电话处理。';

  @override
  String get phoneSmsRoleAction => '设为默认电话应用';

  @override
  String get phoneSmsSmsRoleAction => '设为默认短信应用';

  @override
  String get phoneSmsSmsRoleBody => '设为默认短信应用后才能接收与发送短信，骚扰拦截也依赖该授权。';

  @override
  String get phoneSmsRoleDenied => '未获得默认应用授权。';

  @override
  String get phoneSmsPermCallLogTitle => '需要通话记录权限';

  @override
  String get phoneSmsPermCallLogBody => '授权读取通话记录后，这里会显示最近的通话。';

  @override
  String get phoneSmsPermSmsTitle => '需要短信权限';

  @override
  String get phoneSmsPermSmsBody => '授权读取短信后，这里会显示短信会话。';

  @override
  String get phoneSmsPermContactsTitle => '需要通讯录权限';

  @override
  String get phoneSmsPermContactsBody => '授权读取联系人后，通话记录和短信中会显示保存的联系人名称。';

  @override
  String get phoneSmsPermAction => '授予权限';

  @override
  String get phoneSmsLoadFailed => '无法读取电话短信数据。';

  @override
  String get phoneSmsRefreshFailed => '无法刷新数据。';

  @override
  String get phoneSmsDelete => '删除';

  @override
  String get phoneSmsDeleteFailed => '删除失败。';

  @override
  String get phoneSmsDeleteCallTitle => '删除通话记录';

  @override
  String get phoneSmsDeleteCallConfirm => '确定删除这条通话记录吗？';

  @override
  String get phoneSmsDeleteConversationTitle => '删除短信会话';

  @override
  String get phoneSmsDeleteConversationConfirm => '确定删除这条短信会话吗？';

  @override
  String get phoneSmsDeleteMessageTitle => '删除短信';

  @override
  String get phoneSmsDeleteMessageConfirm => '确定删除这条短信吗？';

  @override
  String get phoneSmsCopyMessage => '复制短信';

  @override
  String get phoneSmsMessageCopied => '短信内容已复制';

  @override
  String get phoneSmsBlock => '骚扰拦截';

  @override
  String get phoneSmsUnblock => '移除拦截';

  @override
  String phoneSmsBlocked(Object number) {
    return '已将 $number 加入骚扰拦截';
  }

  @override
  String phoneSmsUnblocked(Object number) {
    return '已将 $number 移出骚扰拦截';
  }

  @override
  String get phoneSmsBlockFailed => '加入骚扰拦截失败。';

  @override
  String get phoneSmsUnblockFailed => '移出骚扰拦截失败。';

  @override
  String get phoneSmsBlockUnsupported => '当前设备不支持骚扰拦截。';

  @override
  String get phoneSmsBatchDelete => '批量删除';

  @override
  String get phoneSmsSelectItems => '点按进行选择';

  @override
  String get phoneSmsSelectAll => '全选';

  @override
  String get phoneSmsDeselectAll => '取消全选';

  @override
  String phoneSmsDeleteSelectedConfirm(Object count) {
    return '确定删除选中的 $count 项吗？';
  }

  @override
  String phoneSmsDeletedSelected(Object count) {
    return '已删除 $count 项';
  }

  @override
  String phoneSmsSelectedCount(Object count) {
    return '已选 $count 项';
  }

  @override
  String get phoneSmsBackToTop => '回到顶部';

  @override
  String get phoneSmsAndroidOnly => '电话短信仅支持 Android 10 及以上。';

  @override
  String get phoneSmsCodeCopied => '验证码已复制';

  @override
  String get phoneSmsVerificationMessage => '验证消息';

  @override
  String get phoneSmsVerificationCode => '验证码';

  @override
  String get phoneSmsCopyCode => '复制验证码';

  @override
  String get phoneSmsShowOriginal => '显示原文';

  @override
  String get phoneSmsShowCard => '显示卡片';

  @override
  String get phoneSmsUpdateContact => '更新已有联系人';

  @override
  String get phoneSmsAddToBlacklist => '添加到黑名单';

  @override
  String get phoneSmsRemoveFromBlacklist => '移出黑名单';

  @override
  String get phoneSmsBlockInactive => '已加入黑名单。请在骚扰拦截中开启短信拦截。';

  @override
  String phoneSmsDeleteThreadWarning(String address) {
    return '确定删除与 $address 的全部短信吗？删除后无法恢复。';
  }

  @override
  String get phoneSmsCopyNumber => '复制号码';

  @override
  String get phoneSmsNumberCopied => '号码已复制';

  @override
  String get phoneSmsLinkFailed => '无法打开链接';

  @override
  String get contacts => '联系人';

  @override
  String get contactsAndroidOnly => '联系人仅支持 Android 10 及以上。';

  @override
  String get contactsPermTitle => '需要通讯录权限';

  @override
  String get contactsPermBody => '授权读取联系人后，可以在这里查看和管理联系人。';

  @override
  String get contactsPermWriteDenied => '未获得修改联系人的权限。';

  @override
  String get contactsAdd => '新建联系人';

  @override
  String get contactSearchHint => '搜索姓名或号码';

  @override
  String get contactsEmpty => '还没有联系人。';

  @override
  String get contactsNoMatches => '没有匹配的联系人。';

  @override
  String get contactsNoNumber => '没有电话号码';

  @override
  String get contactsLoadFailed => '无法读取联系人。';

  @override
  String get contactsMissing => '联系人不存在或已删除。';

  @override
  String get contactEditTitle => '编辑联系人';

  @override
  String get contactNameLabel => '姓名';

  @override
  String get contactNameHint => '联系人姓名';

  @override
  String get contactNameRequired => '请输入姓名。';

  @override
  String get contactPhoneLabel => '电话';

  @override
  String get contactPhoneHint => '电话号码';

  @override
  String get contactAddPhone => '添加号码';

  @override
  String get contactRemovePhone => '删除号码';

  @override
  String get contactSave => '保存';

  @override
  String get contactSaveFailed => '保存联系人失败。';

  @override
  String get contactDeleteTitle => '删除联系人';

  @override
  String contactDeleteConfirm(Object name) {
    return '确定删除「$name」吗？';
  }

  @override
  String get contactDeleteFailed => '删除联系人失败。';

  @override
  String get contactCall => '拨打';

  @override
  String get contactCallFailed => '无法拨打电话。';

  @override
  String get contactMessage => '发短信';

  @override
  String get contactEdit => '编辑';

  @override
  String contactsCountShort(Object count) {
    return '$count 位';
  }

  @override
  String get backupSecurityTitle => '备份安全';

  @override
  String get backupSecurityNotice => '换机或重新安装后，需要输入备份密码。请妥善保管，忘记密码将无法恢复加密备份。';

  @override
  String get backupSecurityEncryption => '备份文件加密';

  @override
  String get backupSecurityRemember => '在此设备记住备份密码';

  @override
  String get backupSecurityRemembered => '已记住';

  @override
  String get backupSecurityNotRemembered => '未记住';

  @override
  String get backupSecuritySet => '设置备份密码';

  @override
  String get backupSecurityChange => '修改备份密码';

  @override
  String get backupSecurityChangeNotice => '新密码仅用于之后的备份。恢复历史备份仍需原密码，忘记密码将无法恢复。';

  @override
  String get backupSecurityForget => '清除已记住的密码';

  @override
  String get backupSecurityForgetNotice => '清除后，恢复加密备份需手动输入原密码。请先确认已妥善保存密码。';

  @override
  String get backupSecurityDisable => '关闭备份加密';

  @override
  String get backupSecurityDisableNotice =>
      '本地导出将是明文，任何拿到文件的人都能读取其中的数据。坚果云仅允许加密文件。';

  @override
  String get backupSecurityUnlock => '解密备份';

  @override
  String get backupSecurityUnlockNotice => '请输入导出这份备份时使用的密码。';

  @override
  String get backupSecurityPassword => '备份密码';

  @override
  String get backupSecurityRepeat => '确认密码';

  @override
  String get backupSecurityMinLength => '密码至少需要 8 个字符';

  @override
  String get backupSecurityMismatch => '两次输入的密码不一致';

  @override
  String get backupSecurityRequired => '请输入备份密码';

  @override
  String get backupSecurityIncorrect => '密码错误或备份文件已损坏，请重试。';

  @override
  String get backupSecurityShow => '显示密码';

  @override
  String get backupSecurityHide => '隐藏密码';

  @override
  String get backupExport => '导出';

  @override
  String get backupImport => '导入';

  @override
  String get backupExportHint => 'Documents/inTaroAdo\n加密保存，含便签和回收站';

  @override
  String get backupPlainHint => 'Documents/inTaroAdo\n明文保存，含便签和回收站';

  @override
  String get backupEncrypted => '已加密';

  @override
  String get backupUnencrypted => '未加密';

  @override
  String get backupProtectionOn => '已开启';

  @override
  String get backupProtectionOff => '已关闭，仅本地明文导出';

  @override
  String get backupSecuritySaved => '备份安全设置已更新';

  @override
  String get backupKeyFailed => '无法在本机保存或清除密码，请检查设备安全设置。';

  @override
  String get backupKeyNotSaved => '操作已完成，但本机未能记住密码，请妥善保管。';

  @override
  String get backupRejected => '备份格式无效、文件损坏或版本不支持';

  @override
  String get backupTooLarge => '备份内容超过 64 MiB，无法处理';

  @override
  String get backupPickFile => '从设备选择备份文件';

  @override
  String get backupConverting => '正在加密备份…';

  @override
  String get backupConvert => '另存为加密备份';

  @override
  String get backupConverted => '已保存加密副本，原明文文件仍保留';

  @override
  String get backupConvertUpload => '最新备份未加密。要先生成加密副本并同步到坚果云吗？原明文文件会保留。';

  @override
  String get backupEncryptedOnly => '明文备份仅保存在本机，未上传坚果云';

  @override
  String get backupSyncedCopy => '加密副本已同步，原明文文件仍保留';

  @override
  String get backupCloudSyncFailed => '同步失败，请检查坚果云配置或网络。';

  @override
  String get backupNoRecords => '暂无保存记录';

  @override
  String backupLatestRecord(String time) {
    return '最近：$time';
  }

  @override
  String get backupImportHint => '选择一条保存记录进行恢复';

  @override
  String get backupLatestBadge => '最新';

  @override
  String get backupExporting => '正在导出…';

  @override
  String backupExportSuccess(String name) {
    return '已导出：$name';
  }

  @override
  String backupExportFailed(String error) {
    return '导出失败：$error';
  }

  @override
  String get backupImporting => '正在恢复…';

  @override
  String backupImportSuccess(String name) {
    return '已恢复：$name';
  }

  @override
  String get backupNotesRestored => '已恢复备份';

  @override
  String backupImportFailed(String error) {
    return '导入失败：$error';
  }

  @override
  String backupRestoreConfirm(String time) {
    return '恢复「$time」的备份吗？设置和同一条便签会恢复到备份时的版本，其他本地便签保留。';
  }

  @override
  String get backupConfirm => '恢复';

  @override
  String get backupPartialWarning => '部分数据恢复失败，请检查相关权限。';

  @override
  String get backupStorageUnavailable => '当前设备不支持备份文件读写';

  @override
  String get cloudSync => '坚果云';

  @override
  String get cloudNotConfigured => '未配置';

  @override
  String cloudConfigured(String user) {
    return '已连接：$user';
  }

  @override
  String get cloudAutoUploadOn => '自动上传已开启';

  @override
  String get cloudAutoUploadOff => '自动上传已关闭';

  @override
  String get cloudServerLabel => '服务器地址';

  @override
  String get cloudDirLabel => '云端目录';

  @override
  String get cloudUserLabel => '账号（邮箱）';

  @override
  String get cloudPasswordLabel => '应用密码';

  @override
  String get cloudPasswordHint => '在坚果云「账户信息 → 安全选项 → 第三方应用管理」生成，不是登录密码';

  @override
  String get cloudAutoUpload => '导出后自动上传到坚果云';

  @override
  String get cloudTest => '测试连接';

  @override
  String get cloudTesting => '正在连接…';

  @override
  String get cloudTestOk => '坚果云连接成功';

  @override
  String get cloudSaved => '坚果云配置已保存';

  @override
  String get cloudSyncNow => '同步最新备份到坚果云';

  @override
  String get cloudSynced => '已同步最新备份到坚果云';

  @override
  String get cloudNoLocalBackup => '本地暂无备份，请先导出';

  @override
  String get cloudTestFailed => '连接失败，请检查地址、账号与应用密码';

  @override
  String get cloudSave => '保存配置';

  @override
  String get cloudClear => '清除配置';

  @override
  String get cloudCleared => '已清除坚果云配置';

  @override
  String get cloudPrivacyNote => '仅上传加密备份，包含便签（含回收站）、联系人及各项设置。换机恢复需要原备份密码。';

  @override
  String get cloudExportedAndUploaded => '已导出并同步到坚果云';

  @override
  String get cloudUploadFailed => '已导出，但坚果云同步失败';

  @override
  String get cloudOnlyBadge => '云端';

  @override
  String get cloudRequiredFields => '请填写账号和应用密码';

  @override
  String get backupDelete => '删除';

  @override
  String backupDeleteFailed(String error) {
    return '删除失败：$error';
  }
}
