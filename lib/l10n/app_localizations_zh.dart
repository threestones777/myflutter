// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get hello => '你好';

  @override
  String get welcome => '欢迎使用Flutter';

  @override
  String get settings => '设置';

  @override
  String get language => '语言';

  @override
  String get theme => '主题';

  @override
  String get logout => '退出登录';

  @override
  String userWelcome(String name) {
    return '你好$name！';
  }

  @override
  String unreadMessages(int count) {
    return '你有$count条未读消息';
  }

  @override
  String get selectLanguage => '选择语言';

  @override
  String get cancel => '取消';

  @override
  String get confirm => '确认';

  @override
  String get chinese => '中文';

  @override
  String get english => '英文';

  @override
  String get home => '首页';

  @override
  String get form => '表单';

  @override
  String get myVideos => '我的视频';

  @override
  String get menuTitle => '菜单标题';

  @override
  String get personalProfile => '个人资料';

  @override
  String get photos => '照片';

  @override
  String get chat => '聊天';

  @override
  String get oneTimePassword => '一次性密码';

  @override
  String get productDetails => '产品详情';

  @override
  String get webPage => '网页';

  @override
  String get notes => '笔记';

  @override
  String get video => '视频';

  @override
  String get exitApp => '退出';

  @override
  String get confirmExit => '确认退出';

  @override
  String get exitQuestion => '您确定要退出应用吗？';

  @override
  String currentLanguage(String name) {
    return '当前语言: $name';
  }

  @override
  String get history => '历史';

  @override
  String get images => '图片';

  @override
  String get historyContent => '历史内容';

  @override
  String get imageList => '图片列表';

  @override
  String get searchHint => '请输入搜索内容...';

  @override
  String get headlineLakers => '浓眉哥拒绝湖人续约 | 武汉通报肺炎事件';

  @override
  String get headlineIran => '伊朗或有第三轮袭击 | 大众cc老款图片';

  @override
  String get headlineApple => '苹果呼吸灯怎么设置 | 红旗H9全球首秀';

  @override
  String get headlineVolvo => '武汉肺炎事件后续 | 沃尔沃xc70图片';

  @override
  String get headlineBeijing => '北京户口申请条件 | 红旗H9汽车';

  @override
  String get headlineSpurs => '武汉新型冠状病毒 | 马刺';

  @override
  String get flutterDevelopment => 'Flutter开发';

  @override
  String get flutterDescription => '跨平台应用开发框架';

  @override
  String get dartLanguage => 'Dart语言';

  @override
  String get dartDescription => '面向对象的编程语言';

  @override
  String get uiDesign => 'UI设计';

  @override
  String get uiDesignDescription => '美观的用户界面';

  @override
  String get invalidNoteFormat => '无效的 JSON 格式';

  @override
  String noteLoadFailed(String error) {
    return '加载失败: $error';
  }

  @override
  String get noNotesFound => '没有找到笔记';

  @override
  String get untitled => '无标题';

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
  String get callBlockerEnabled => '已开启 · 响铃前按规则判断';

  @override
  String get callBlockerDisabled => '已关闭';

  @override
  String get callBlockerRoleRevoked => '来电筛选授权已失效，重新授权后才能继续拦截。';

  @override
  String get callBlockerEnableHint => '首次开启时需在 Android 系统弹窗中授权来电筛选；退出本页面后仍会生效。';

  @override
  String get callBlockerPrivacy => '不申请通讯录权限，系统会跳过已保存的联系人；所有规则仅在本机匹配。';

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
  String get callBlockerNumbers => '号码和号段';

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
  String get callBlockerCityNoMatches => '没有匹配的城市。';

  @override
  String get callBlockerCityDataMissing => '无法加载城市归属地数据。';

  @override
  String get callBlockerCityUnknown => '查不到归属地时，按其他已启用规则判断。';

  @override
  String callBlockerDataCredit(String source, String version, String license) {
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
  String callBlockerLogDetail(String detail) {
    return '命中：$detail';
  }

  @override
  String get callBlockerRefresh => '刷新';

  @override
  String get callBlockerSystemRole => 'Android 10+ · SIM 来电';

  @override
  String get photoTitle => '照片';

  @override
  String get photoPrompt => '请选择图片或拍照';

  @override
  String get photoTake => '拍照';

  @override
  String get photoChoose => '选择照片';

  @override
  String videoLoadFailed(String error) {
    return '视频加载失败: $error';
  }

  @override
  String get videoTitle => '视频';

  @override
  String get videoRetry => '重试';

  @override
  String get videoNotReady => '视频控制器未就绪';

  @override
  String get profileVideos => '视频';

  @override
  String get profileIntro => '阿斯UN搜没下来司机时代楷模那些';

  @override
  String get profileQuark => '夸克';

  @override
  String get profileViewDetails => '点击查看详情';

  @override
  String get notFoundTitle => '页面走丢了！';

  @override
  String get notFoundDescription => '找不到你要访问的页面，请返回上一页或前往首页。';

  @override
  String get notFoundHome => '返回首页';

  @override
  String splashVersion(String version) {
    return '版本 $version';
  }

  @override
  String rechargePrimaryAccount(String amount) {
    return '主账户 (余额: $amount)';
  }

  @override
  String rechargeReserveAccount(String amount) {
    return '备用账户 (余额: $amount)';
  }

  @override
  String get rechargeVipAccount => 'VIP专户';

  @override
  String get rechargeStandardAccount => '普通专户';

  @override
  String get rechargePromotionAccount => '活动专户';

  @override
  String get rechargePayment => '扣款账户';

  @override
  String get rechargeDestination => '充值专户';

  @override
  String get rechargeSelectPayment => '请选择扣款账户';

  @override
  String get rechargeSelectDestination => '请选择充值专户';

  @override
  String get rechargeAmount => '充值金额';

  @override
  String get rechargeEnterAmount => '请输入充值金额';

  @override
  String get rechargeCurrency => '元';

  @override
  String get rechargeInvalidNumber => '请输入有效的数字';

  @override
  String get rechargePositiveAmount => '充值金额必须大于0';

  @override
  String get rechargeExceedsBalance => '充值金额不能超过账户余额';

  @override
  String get rechargeReceived => '到账金额';

  @override
  String get rechargeSubmit => '确认充值';

  @override
  String get rechargeUseBalance => '全部充值';

  @override
  String get rechargeSelectPaymentFirst => '请先选择扣款账户';

  @override
  String get rechargeConfirmTitle => '充值确认';

  @override
  String get rechargeConfirmQuestion => '确定要进行充值操作吗？';

  @override
  String get rechargeSuccess => '充值成功';

  @override
  String get rechargeToggle => '切换';

  @override
  String get rechargeActive => '激活';

  @override
  String get rechargeFailed => '失败';

  @override
  String rechargePaymentSummary(String account) {
    return '扣款账户: $account';
  }

  @override
  String rechargeDestinationSummary(String account) {
    return '充值专户: $account';
  }

  @override
  String rechargeAmountSummary(String amount) {
    return '充值金额: $amount 元';
  }

  @override
  String rechargeReceivedSummary(String amount) {
    return '到账金额: $amount 元';
  }

  @override
  String get chatSupport => '技术支持';

  @override
  String get chatOnline => '在线';

  @override
  String get chatStart => '开始对话';

  @override
  String get chatMessageHint => '输入消息...';

  @override
  String get chatChooseEmoji => '选择表情';

  @override
  String get otpTitle => '验证码验证';

  @override
  String get otpResend => '重新发送验证码';

  @override
  String get otpContinue => '继续';

  @override
  String otpCodeSent(String phoneNumber, String timeRemaining) {
    return '验证码已发送至 $phoneNumber。\n有效时间还剩 $timeRemaining。';
  }

  @override
  String get myProfileSales => '销售总额';

  @override
  String get myProfileBrandBank => '品牌库';

  @override
  String get myProfileBranches => '分店数量';

  @override
  String get myProfileRedeemed => '已兑换卡片总数';

  @override
  String get myProfileReceived => '已收到';

  @override
  String get myProfileSent => '已发送';

  @override
  String get myProfileFriends => '好友';

  @override
  String get myProfileHistory => '历史记录';

  @override
  String get productAddToCart => '加入购物车';

  @override
  String get productMoreDetails => '查看更多详情';

  @override
  String get getWidgetAppBar => 'GF 应用栏';

  @override
  String get getWidgetPrimary => '主要按钮';

  @override
  String get getWidgetTitle => '标题';

  @override
  String get getWidgetSubtitle => '示例列表项说明';

  @override
  String get getWidgetShowToast => '显示带图标的提示';

  @override
  String get getWidgetToastMessage => 'GetFlutter 是一个开源库，提供 1000 多个界面组件。';

  @override
  String get counterTitle => '计数器';

  @override
  String get counterDecrement => '减一';

  @override
  String get counterIncrement => '加一';

  @override
  String counterValue(String value) {
    return '计数：$value';
  }

  @override
  String get wordFavorites => '收藏';

  @override
  String get wordLike => '喜欢';

  @override
  String get wordNext => '下一组';

  @override
  String get wordNoFavorites => '暂无收藏。';

  @override
  String wordFavoritesCount(String count) {
    return '收藏（$count）';
  }

  @override
  String get peopleName => '姓名';

  @override
  String get peopleAge => '年龄';

  @override
  String get peopleOccupation => '职业';

  @override
  String get peopleEngineer => '工程师';

  @override
  String get peopleDesigner => '设计师';

  @override
  String get productDemoController => 'PS4™ 无线控制器';

  @override
  String get productDemoPants => 'Nike 男士白色运动裤';

  @override
  String get productDemoGloves => 'Polygon XC Omega 手套';

  @override
  String get productDemoControllerDescription =>
      '使用 PS4™ 无线控制器，既能精准操控游戏，也能分享游戏过程……';

  @override
  String get networkControl => '联网控制';

  @override
  String get networkAllowAll => '全部允许联网';

  @override
  String get networkBlockAll => '全部禁止联网';

  @override
  String get networkBlock => '禁止联网';

  @override
  String get networkAllow => '允许联网';

  @override
  String get networkNotInstalled => '未安装';

  @override
  String get networkJd => '京东';

  @override
  String get networkMeituan => '美团';

  @override
  String get networkTaobao => '淘宝';

  @override
  String get networkFlash => '淘宝闪购';

  @override
  String get networkTaobaoDeals => '淘宝特价版';

  @override
  String get networkBaiduDrive => '百度网盘';

  @override
  String get networkQuark => '夸克';

  @override
  String get networkNeteaseMusic => '网易云音乐';

  @override
  String get networkXunlei => '迅雷';

  @override
  String get networkInactive => '当前没有应用被断网';

  @override
  String networkActive(int count) {
    return '已阻止 $count 个应用联网';
  }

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
  String get myNovels => '我的小说';

  @override
  String get novelShelfEmpty => '还没有导入 txt 小说，点击右上角按钮导入。';

  @override
  String get novelStartReading => '开始阅读';

  @override
  String novelContinueReading(int percent) {
    return '继续阅读 · $percent%';
  }

  @override
  String novelChapterProgress(int current, int total) {
    return '第 $current / $total 章';
  }

  @override
  String get novelPreviousChapter => '上一章';

  @override
  String get novelNextChapter => '下一章';

  @override
  String get novelCatalog => '目录';

  @override
  String get novelLoading => '正在加载小说…';

  @override
  String novelLoadFailed(String error) {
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
  String novelImportSuccess(int count) {
    return '已导入 $count 本小说';
  }

  @override
  String novelImportFailed(String error) {
    return '导入失败：$error';
  }
}
