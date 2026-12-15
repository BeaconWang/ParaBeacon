// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'ParaBeacon';

  @override
  String get close => '关闭';

  @override
  String get cancel => '取消';

  @override
  String get clear => '清除';

  @override
  String get delete => '删除';

  @override
  String get save => '保存';

  @override
  String get done => '完成';

  @override
  String get add => '添加';

  @override
  String get edit => '编辑';

  @override
  String get refresh => '刷新';

  @override
  String get submit => '提交';

  @override
  String get preferences => '偏好设置';

  @override
  String get about => '关于';

  @override
  String get aboutSubtitle => '应用详情、版本与许可证';

  @override
  String get aboutDescription => '一款跨平台滑翔伞飞行助手，提供实时升降音、蓝牙低功耗传感器、地图和飞行记录功能。';

  @override
  String get aboutApplicationDetails => '应用详情';

  @override
  String get aboutVersion => '版本';

  @override
  String get aboutBuildNumber => '构建号';

  @override
  String get aboutPackageId => '应用包名';

  @override
  String get aboutPlatform => '运行平台';

  @override
  String get aboutAuthor => '作者';

  @override
  String get aboutPlatformWeb => '网页';

  @override
  String get aboutPlatformAndroid => 'Android';

  @override
  String get aboutPlatformIos => 'iOS';

  @override
  String get aboutPlatformLinux => 'Linux';

  @override
  String get aboutPlatformMacos => 'macOS';

  @override
  String get aboutPlatformWindows => 'Windows';

  @override
  String get aboutPlatformFuchsia => 'Fuchsia';

  @override
  String get aboutOpenSourceLicenses => '开源许可证';

  @override
  String get aboutOpenSourceLicensesSubtitle => '查看本应用及其依赖项的许可证';

  @override
  String get aboutLoading => '正在加载应用详情…';

  @override
  String get aboutSphereTitle => '贡献者';

  @override
  String get aboutSphereHint => '拖动即可旋转 · 球体也会缓慢自动转动';

  @override
  String get aboutSphereSemantics => '可交互的 3D 信息球体。';

  @override
  String get preferencesSectionAccountFlight => '账户与飞行';

  @override
  String get preferencesSectionMapDisplay => '地图与显示';

  @override
  String get preferencesSectionSensorsRecording => '传感器与记录';

  @override
  String get preferencesSectionAudio => '声音与播报';

  @override
  String get interfaceConfiguration => '仪表盘布局';

  @override
  String get interfaceConfigurationImport => '导入仪表盘布局';

  @override
  String get interfaceConfigurationExport => '导出仪表盘布局';

  @override
  String get interfaceConfigurationImportTitle => '替换仪表盘布局？';

  @override
  String get interfaceConfigurationImportConfirmation =>
      '导入的布局将替换所有仪表盘页面和控件；不会更改主题、语言、账户设置或飞行记录。';

  @override
  String get interfaceConfigurationImported => '仪表盘布局已导入。';

  @override
  String get interfaceConfigurationImportFailed => '无法导入此仪表盘布局，请检查文件是否有效且兼容。';

  @override
  String get interfaceConfigurationExported => '仪表盘布局已准备好分享。';

  @override
  String get interfaceConfigurationExportFailed => '无法导出仪表盘布局。';

  @override
  String get units => '单位';

  @override
  String get unitsSubtitle => '选择仪表控件的默认单位';

  @override
  String get displaySettings => '显示设置';

  @override
  String get displaySettingsSubtitle => '配置数值的默认精度';

  @override
  String get defaultPrecision => '默认精度';

  @override
  String get defaultPrecisionDescription =>
      '开启时，GPS 精度、高度、速度、爬升/下降率和风速默认显示 1 位小数；关闭时默认显示整数。自定义精度不受影响。';

  @override
  String get largerFont => '更大字体';

  @override
  String get largerFontDescription => '放大仪表盘数值读数，并缩小控件内部间距。';

  @override
  String get otherSettings => '其他设置';

  @override
  String get otherSettingsSubtitle => '更多偏好设置';

  @override
  String get networkUserAgentTitle => '网络 User-Agent';

  @override
  String get networkUserAgentSubtitle =>
      '应用网络请求将使用此值。Nominatim 请求仍会附加 ParaBeacon 标识；浏览器和原生地图 SDK 可能会覆盖此设置。';

  @override
  String get networkUserAgentInvalid => '请输入有效的 User-Agent（1–512 个字符，不含控制字符）。';

  @override
  String get networkUserAgentReset => '使用 Chrome 默认值';

  @override
  String get paraBeaconServerAddressTitle => 'ParaBeacon 服务器地址';

  @override
  String get paraBeaconServerAddressSubtitle =>
      '请输入公网服务器源地址。建议使用 HTTPS；HTTP 不会加密传输数据，仅应连接可信服务器。本地和私有网络地址会被阻止。地址会立即保存，并在下次启动应用时生效；在此之前仍使用当前服务器。';

  @override
  String get paraBeaconServerAddressSaved => '服务器地址已保存，将在下次启动应用时生效。';

  @override
  String get paraBeaconServerAddressInvalid =>
      '请输入可访问的公网 HTTP 或 HTTPS 地址，例如 https://www.parabeacon.icu；不要包含路径、用户名或查询参数。';

  @override
  String get paraBeaconServerAddressReset => '使用默认服务器';

  @override
  String get shareCardMapSource => '分享卡片地图源';

  @override
  String get shareCardMapSourceSubtitle =>
      '选择飞行轨迹下方的底图。选择“无”将关闭地图瓦片；分享时可能会下载所选地图瓦片。';

  @override
  String get verticalSpeedAverageWindow => '垂直速度平均时长';

  @override
  String get competitionTaskRadiusReduction => '竞赛绕点半径缩减';

  @override
  String get competitionTaskRadiusReductionSubtitle =>
      '用于导航和航线几何计算；显示和导出的任务半径保持不变。';

  @override
  String verticalSpeedAverageWindowBadge(String seconds) {
    return '平均 · $seconds 秒';
  }

  @override
  String get flightDetailOutlierFilter => '过滤爬升/下降异常值';

  @override
  String get flightDetailOutlierFilterSubtitle =>
      '仅在飞行详情中使用局部中位数/MAD 检测；不会更改已保存的样本。';

  @override
  String get flightDetailOutlierSensitivity => 'MAD 灵敏度';

  @override
  String get flightDetailOutlierWindow => '对比时间窗口';

  @override
  String get flightDetailOutlierMaximumRate => '垂直速度上限';

  @override
  String get unitAltitude => '高度';

  @override
  String get unitSpeed => '速度';

  @override
  String get unitVerticalSpeed => '垂直速度';

  @override
  String get unitDistance => '距离';

  @override
  String get unitPressure => '气压';

  @override
  String get unitTemperature => '温度';

  @override
  String get settingDisplayUnit => '显示单位';

  @override
  String get settingUnitDefault => '使用偏好设置中的默认值';

  @override
  String get unitMeters => '米（m）';

  @override
  String get unitFeet => '英尺（ft）';

  @override
  String get unitKilometersPerHour => '千米/时（km/h）';

  @override
  String get unitMetersPerSecond => '米/秒（m/s）';

  @override
  String get unitMilesPerHour => '英里/时（mph）';

  @override
  String get unitKnots => '节（kn）';

  @override
  String get unitFeetPerMinute => '英尺/分钟（ft/min）';

  @override
  String get unitAutomaticDistance => '自动（m/km）';

  @override
  String get unitKilometers => '千米（km）';

  @override
  String get unitMiles => '英里（mi）';

  @override
  String get unitHectopascals => '百帕（hPa）';

  @override
  String get unitInchesOfMercury => '英寸汞柱（inHg）';

  @override
  String get unitCelsius => '摄氏度（°C）';

  @override
  String get unitFahrenheit => '华氏度（°F）';

  @override
  String get accounts => '账户';

  @override
  String get accountsSubtitle => '管理 ParaBeacon、ASFC 和 XContest 账户';

  @override
  String get paraBeaconAccount => 'ParaBeacon 账户';

  @override
  String get paraBeaconAccountSubtitle => '登录或创建 ParaBeacon 账户';

  @override
  String get accountSignedIn => '已登录';

  @override
  String get accountNotSignedIn => '未登录';

  @override
  String get accountSignIn => '登录';

  @override
  String get accountCreate => '创建账户';

  @override
  String get accountUsername => '用户名';

  @override
  String get accountIdentifier => '用户名或电子邮箱';

  @override
  String get accountEmailOptional => '电子邮箱（可选）';

  @override
  String get accountUsernameRequired => '请输入用户名或电子邮箱。';

  @override
  String get accountUsernameLength => '用户名需为 3–32 个字符。';

  @override
  String get accountEmailInvalid => '请输入有效的电子邮箱地址。';

  @override
  String get accountPassword => '密码';

  @override
  String get accountPasswordRequired => '请输入密码。';

  @override
  String get accountPasswordMinimum => '密码至少需要 6 个字符。';

  @override
  String get accountPasswordMaximum => '密码不能超过 72 个 UTF-8 字节。';

  @override
  String get accountCurrentPassword => '当前密码';

  @override
  String get accountCurrentPasswordIncorrect => '当前密码不正确。';

  @override
  String get accountSessionExpired => '登录状态已失效，请重新登录后重试。';

  @override
  String get accountNewPassword => '新密码';

  @override
  String get accountPasswordUnchanged => '新密码必须与当前密码不同。';

  @override
  String get accountChangePassword => '修改密码';

  @override
  String get accountPasswordChanged => '密码已修改，请使用新密码重新登录。';

  @override
  String get accountConfirmPassword => '确认密码';

  @override
  String get accountPasswordMismatch => '两次输入的密码不一致。';

  @override
  String get accountMemberSince => '注册时间';

  @override
  String get accountDisplayName => '实时追踪显示名称';

  @override
  String get accountDisplayNameSubtitle => '可选，最多 48 个字符。留空则使用账号名称。';

  @override
  String get accountDisplayNameInvalid => '请输入不超过 48 个字符且不含换行或控制字符的名称。';

  @override
  String get accountDisplayNameSaved => '显示名称已保存。';

  @override
  String get accountProfileDetailsButton => '个人资料';

  @override
  String get accountProfileDetailsTitle => '我的资料';

  @override
  String get accountProfileSignInRequired => '请登录以查看个人资料。';

  @override
  String get accountProfileName => '名字';

  @override
  String get accountProfileIntroduction => '简介';

  @override
  String get accountProfileGender => '性别';

  @override
  String get accountProfileBirthday => '生日';

  @override
  String get accountProfileNotSet => '未设置';

  @override
  String get accountGenderMale => '男';

  @override
  String get accountGenderFemale => '女';

  @override
  String get accountGenderOther => '其他';

  @override
  String get accountGenderPreferNotToSay => '不愿透露';

  @override
  String get accountIntroductionHint => '添加简短介绍';

  @override
  String get accountProfileFieldSaved => '个人资料已更新。';

  @override
  String get accountProfileFieldInvalid => '请检查资料内容后重试。';

  @override
  String get accountProfileImage => '个人资料图片';

  @override
  String get accountChangeProfileImage => '更改个人资料图片';

  @override
  String get accountCropProfileImage => '编辑个人资料图片';

  @override
  String get accountCropInstructions => '拖动图片调整位置，双指捏合缩放。';

  @override
  String get accountCropAndUpload => '裁剪并上传';

  @override
  String get accountRemoveProfileImage => '移除个人资料图片';

  @override
  String get accountResetProfileImage => '重置';

  @override
  String get accountDownloadProfileImage => '下载';

  @override
  String get accountDownloadingProfileImage => '正在下载…';

  @override
  String get accountProfileImageDownloaded => '个人资料图片已保存到相册。';

  @override
  String get accountProfileImageDownloadFailed => '无法保存个人资料图片。';

  @override
  String get accountProfileImageSaved => '个人资料图片已更新。';

  @override
  String get accountProfileImageRemoved => '个人资料图片已移除。';

  @override
  String get accountInvalidProfileImage =>
      '请选择受支持的图片，文件需小于 32 MB 且不超过 1200 万像素。';

  @override
  String get accountSignOut => '退出登录';

  @override
  String get accountSignOutOtherDevices => '退出其他设备';

  @override
  String get accountSignOutOtherDevicesConfirmTitle => '退出其他设备？';

  @override
  String get accountSignOutOtherDevicesConfirmBody =>
      '其他登录此账户的设备都将退出登录，当前设备保持登录。';

  @override
  String get accountOtherDevicesSignedOut => '其他设备已退出登录。';

  @override
  String get accountNoOtherDevicesSignedIn => '没有其他设备处于登录状态。';

  @override
  String get accountPleaseWait => '请稍候……';

  @override
  String get accountSecureSession => '登录令牌仅安全保存在本设备上。';

  @override
  String get accountErrorInvalidCredentials => '用户名/电子邮箱或密码错误。';

  @override
  String get accountErrorAlreadyExists => '该用户名或电子邮箱已被使用。';

  @override
  String get accountErrorInvalidInput => '请检查填写的信息并重试。';

  @override
  String get accountErrorConnection => '无法连接 ParaBeacon，请重试。';

  @override
  String get accountErrorStorage => '无法在此设备上安全保存登录状态。';

  @override
  String get accountErrorService => '账户服务暂时不可用。';

  @override
  String get aircraft => '飞行器';

  @override
  String get aircraftSubtitle => '配置飞行器类型、机型和飞行性能';

  @override
  String get chatTitle => '飞行员聊天';

  @override
  String get chatSubtitle => '全球公开聊天、编号频道和飞行员私聊。';

  @override
  String get chatWorldwide => '全球';

  @override
  String get chatChannel => '频道';

  @override
  String get chatDirect => '私聊';

  @override
  String get chatConversations => '会话';

  @override
  String get chatPilotOnline => '在线';

  @override
  String get chatPilotOffline => '离线';

  @override
  String chatLastChatTime(String time) {
    return '最近聊天 $time';
  }

  @override
  String get chatNotificationChannelName => '飞行员聊天消息';

  @override
  String get chatNotificationChannelDescription => '其他飞行员发送新消息时提醒。';

  @override
  String get chatNotificationSettingsTitle => '飞行员聊天通知';

  @override
  String get chatNotificationSettingsSubtitle => '选择哪些新消息通过 Android 系统通知提醒。';

  @override
  String get chatNotificationWorldwide => '全球消息';

  @override
  String get chatNotificationChannel => '频道消息';

  @override
  String get chatNotificationDirect => '私聊消息';

  @override
  String chatNewMessageFrom(String sender) {
    return '收到 $sender 的新消息';
  }

  @override
  String chatUnreadMessages(int count) {
    return '$count 条未读消息';
  }

  @override
  String get chatRead => '已读';

  @override
  String get chatNotRead => '未读';

  @override
  String chatReaderCount(int count) {
    return '$count 人已读';
  }

  @override
  String get chatPinConversation => '置顶会话';

  @override
  String get chatUnpinConversation => '取消置顶';

  @override
  String get chatConnected => '已连接';

  @override
  String get chatConnecting => '正在连接聊天…';

  @override
  String get chatNoMessages => '还没有消息，来开启对话吧。';

  @override
  String get chatSignInRequired => '登录后即可发送和接收飞行员聊天消息。';

  @override
  String get chatMessageHint => '输入消息';

  @override
  String get chatEmojiPicker => '插入表情';

  @override
  String get chatChooseEmoji => '选择表情';

  @override
  String get chatAttachMedia => '添加到聊天';

  @override
  String get chatSendImage => '发送图片';

  @override
  String get chatShareLocation => '选择位置';

  @override
  String get chatRecordVoice => '录制语音消息';

  @override
  String get chatStopVoiceRecording => '发送语音消息';

  @override
  String get chatCancelVoiceRecording => '丢弃语音录音';

  @override
  String get chatRecordingVoice => '正在录制语音消息';

  @override
  String get chatVoicePaused => '录音已暂停';

  @override
  String get chatPauseVoice => '暂停录音';

  @override
  String get chatResumeVoice => '继续录音';

  @override
  String get chatSendingVoice => '正在发送语音消息…';

  @override
  String get chatDiscardingVoice => '正在丢弃录音…';

  @override
  String get chatJumpToLatest => '跳转到最新消息';

  @override
  String get chatToday => '今天';

  @override
  String get chatOpenLocation => '在地图中打开位置';

  @override
  String get chatOpenLocationFailed => '无法打开地图应用。';

  @override
  String get chatChooseLocation => '在地图上选择位置';

  @override
  String get chatNavigate => '开始导航';

  @override
  String get chatNavigateWith => '选择导航应用';

  @override
  String get chatNoNavigationApps => '没有可用的兼容导航应用。';

  @override
  String get chatNavigationLaunchFailed => '无法打开所选导航应用。';

  @override
  String get chatImageMessage => '图片';

  @override
  String get chatDownloadImage => '保存图片';

  @override
  String get chatDownloadingImage => '正在保存图片…';

  @override
  String get chatImageDownloaded => '图片已保存到相册。';

  @override
  String get chatImageDownloadFailed => '无法保存图片。';

  @override
  String get chatVoiceMessage => '语音消息';

  @override
  String get chatLocationMessage => '位置';

  @override
  String get chatMediaTooLarge => '文件过大或格式不受支持。';

  @override
  String get chatMediaSendFailed => '无法发送附件，请重试。';

  @override
  String get chatLocationUnavailable => '无法获取当前位置。';

  @override
  String get chatMicrophoneDenied => '录制语音消息需要麦克风权限。';

  @override
  String get chatVoiceRecordFailed => '无法录制语音消息。';

  @override
  String get chatSend => '发送消息';

  @override
  String get chatSearchAccounts => '查找飞行员';

  @override
  String get chatSearchAccountsHint => '按姓名或用户名搜索';

  @override
  String get chatSearchMinimum => '请输入至少 2 个字符进行搜索。';

  @override
  String get chatNoAccountsFound => '没有找到飞行员。';

  @override
  String get chatChangeRecipient => '选择其他飞行员';

  @override
  String get chatSelectRecipient => '请先选择一位飞行员，再发送私聊消息。';

  @override
  String chatChannelNumber(String number) {
    return '频道 $number';
  }

  @override
  String get chatUsesLiveTrackingFilter => '使用账号中设置的无线电频率频道。';

  @override
  String get chatOpenConversation => '打开';

  @override
  String get chatPilotNotFound => '该飞行员已不可用。';

  @override
  String get chatRateLimited => '请稍等片刻再发送下一条消息。';

  @override
  String get chatInvalidMessage => '消息无效或内容过长。';

  @override
  String get chatServiceUnavailable => '聊天服务暂时不可用。';

  @override
  String get chatPartnerSharingLocation => '该飞行员正在分享实时位置';

  @override
  String get chatPartnerNotSharingLocation => '该飞行员当前未分享位置';

  @override
  String get chatCheckingLocationStatus => '正在查询位置共享状态…';

  @override
  String get liveTracking => '实时追踪';

  @override
  String get liveTrackingSubtitle =>
      '登录 ParaBeacon 或 XContest 账户后，即可通过对应服务分享实时飞行数据。';

  @override
  String get positionSharingTitle => '位置共享';

  @override
  String get positionSharingShareAction => '共享我的位置';

  @override
  String positionSharingCountdown(int seconds) {
    return '此提示将在 $seconds 秒后关闭';
  }

  @override
  String get positionSharingPromptBody =>
      '选择共享后将恢复已启用的服务；首次选择时，会启用当前已登录的服务。实时数据仅在飞行期间发送。';

  @override
  String get positionSharingDisableAction => '停用位置共享';

  @override
  String get positionSharingDisableSubtitle => '暂时暂停共享；下次打开应用时会再次显示此提示。';

  @override
  String get liveTrackingXContestSync => '同步至 XContest';

  @override
  String get liveTrackingXContestSyncSubtitle => '将实时飞行数据发送到您的 XContest 账户。';

  @override
  String get liveTrackingXContestSignInRequired => '请登录 XContest 后启用此开关。';

  @override
  String get liveTrackingParaBeaconSync => '同步至 ParaBeacon';

  @override
  String get liveTrackingParaBeaconSyncSubtitle => '将实时飞行数据发送到 ParaBeacon。';

  @override
  String get liveTrackingParaBeaconSignInRequired => '请登录 ParaBeacon 后启用此开关。';

  @override
  String get liveTrackingRequiresXContest =>
      '请先登录 XContest 或 ParaBeacon，再启用对应的实时追踪目标。';

  @override
  String get liveTrackingNoDestinationSelected => '请至少启用一个已登录的同步目标，以分享实时数据。';

  @override
  String get liveTrackingProxyToken => '代理访问令牌';

  @override
  String get liveTrackingProxyTokenSubtitle =>
      '令牌仅安全保存在本设备，并只发送到已配置的 ParaBeacon 代理。';

  @override
  String get liveTrackingConfigInvalid => '无法加载实时追踪配置，请检查内置 JSON 配置文件。';

  @override
  String get liveTrackingProxyAuthRequired =>
      '开始追踪前，请输入 ParaBeacon 代理签发的 Bearer 令牌。';

  @override
  String get liveTrackingConnecting => '正在连接 XContest LiveTrack……';

  @override
  String get liveTrackingConnected => 'XContest LiveTrack 会话已建立，正在上传飞行点位。';

  @override
  String get liveTrackingRetrying => 'XContest LiveTrack 连接失败，已缓存的点位将自动重试。';

  @override
  String get liveTrackingFailed => '无法启动 XContest LiveTrack，请检查网络连接和账户。';

  @override
  String get liveTrackingClaimContest => '认领竞赛飞行';

  @override
  String get liveTrackingClaimContestSubtitle => '将飞行认领到 XContest 竞赛中';

  @override
  String get liveTrackingClaimContestLockedSubtitle =>
      '实时追踪开始后，当前飞行的竞赛认领状态将锁定；可为下一次飞行更改。';

  @override
  String get liveTrackingXContestAutoUpload => '自动认领到 XContest';

  @override
  String get liveTrackingXContestAutoUploadSubtitle =>
      '落地并稳定 60 秒后，以私有状态上传 IGC。待上传记录会在应用恢复联网或回到前台时自动重试。';

  @override
  String get liveTrackingXContestUploadNeedsRelogin =>
      '请先退出并重新登录 XContest，以启用此设备的飞行上传。';

  @override
  String get xcontestUploadStatusNotUploaded => '未上传';

  @override
  String get xcontestUploadStatusUploading => '上传中';

  @override
  String get xcontestUploadStatusPrivate => '私有';

  @override
  String get xcontestUploadStatusPublic => '公开';

  @override
  String get xcontestUploadStatusFailed => '上传失败';

  @override
  String get xcontestUploadStatusAlreadyUploaded => '已上传';

  @override
  String get xcontestUploadButton => '上传到 XContest';

  @override
  String get xcontestUploadTitle => '上传飞行到 XContest';

  @override
  String get xcontestUploadSignInRequired => '请先登录 XContest，再上传飞行记录。';

  @override
  String get xcontestUploadNeedsRelogin => '请退出并重新登录 XContest，以安全授权飞行记录上传。';

  @override
  String get xcontestUpload14DayWarning => '已超过 XContest 14 天有效认领期限，可能无法计入积分。';

  @override
  String get xcontestUploadExpiredDisabled => '飞行日期超过 14 天的记录无法再上传至 XContest。';

  @override
  String get xcontestUploadGlider => '滑翔伞型号';

  @override
  String get xcontestUploadTakeoff => '起飞场';

  @override
  String get xcontestUploadTakeoffHelper =>
      'XContest 认领航班必须填写起飞场名称，可直接输入或选择建议项';

  @override
  String get xcontestUploadPublic => '公开此飞行';

  @override
  String get xcontestUploadPrivateByDefault => '默认关闭；飞行记录将以私有状态上传。';

  @override
  String get xcontestUploadComment => '备注（可选）';

  @override
  String get xcontestUploadSuccessPrivate => '飞行记录已以私有状态上传到 XContest。';

  @override
  String get xcontestUploadSuccessPublic => '飞行记录已公开上传到 XContest。';

  @override
  String get xcontestUploadFailed => 'XContest 上传失败，飞行记录仍保存在本设备。';

  @override
  String get xcontestUploadAlreadySubmitted =>
      'XContest 已收录过这条航迹（IGC 重复提交），本次未重复上传。';

  @override
  String get xcontestUploadStagePreparing => '正在准备 IGC 文件…';

  @override
  String get xcontestUploadStageAuthorising => '正在获取上传票据…';

  @override
  String get xcontestUploadStageUploading => '正在上传航迹…';

  @override
  String get xcontestUploadStageClaiming => '正在向 XContest 确认认领…';

  @override
  String get xcontestUploadStageFinishing => '正在收尾…';

  @override
  String get liveTrackingShowPublic => '显示公开追踪';

  @override
  String get liveTrackingShowPublicSubtitle => '在地图上显示其他公开飞行员';

  @override
  String get liveTrackingFlightPublic => '公开飞行';

  @override
  String get liveTrackingFlightPublicSubtitle => '在 XContest 发布已完成的飞行';

  @override
  String get liveTrackingFlightPublicLockedSubtitle =>
      '实时追踪开始后，当前飞行的公开状态将锁定；可为下一次飞行更改。';

  @override
  String get liveTrackingShareLocationPublicly => '向其他 ParaBeacon 飞行员公开我的实时位置';

  @override
  String get liveTrackingShareLocationPubliclySubtitle =>
      '向已登录的 ParaBeacon 飞行员显示名称和最新位置。';

  @override
  String get liveTrackingShareLocationWhileNotFlying => '非飞行时也分享位置';

  @override
  String get liveTrackingShareLocationWhileNotFlyingSubtitle => '在飞行之间继续分享位置。';

  @override
  String get liveTrackingChannelNumber => '频道编号';

  @override
  String get liveTrackingChannelNumberSubtitle =>
      '按无线电频道筛选地图和频道聊天，000000 显示全部飞行员。';

  @override
  String get liveTrackingChannelNumberSaveFailed => '无法保存频道编号，请检查网络后重试。';

  @override
  String get liveTrackingTemporaryDisable => '暂时停止分享';

  @override
  String get liveTrackingTemporaryDisableSubtitle => '暂停所有已选服务的分享，但保留各服务开关状态。';

  @override
  String get liveTrackingTemporarilyDisabled => '实时追踪已暂时暂停。';

  @override
  String get liveTrackingReady => '飞行状态激活后将自动开始实时追踪。';

  @override
  String get liveTrackingServerTitle => 'ParaBeacon Server';

  @override
  String get liveTrackingServerAccountRequired => '请登录 ParaBeacon 账户以分享实时飞行数据。';

  @override
  String get liveTrackingServerSyncDisabled => 'ParaBeacon 同步已关闭。';

  @override
  String get liveTrackingServerPaused => '实时追踪设置已暂停服务端数据分享。';

  @override
  String get liveTrackingServerWaiting => '等待飞行状态激活。';

  @override
  String get liveTrackingServerConnecting => '正在创建 ParaBeacon Server 飞行会话……';

  @override
  String get liveTrackingServerActive => '正在向 ParaBeacon Server 分享实时飞行数据。';

  @override
  String get liveTrackingServerRetrying => '服务器连接失败，缓存的飞行数据将自动重试上传。';

  @override
  String get liveTrackingServerFailed => '无法分享飞行数据，请检查服务器连接和账户。';

  @override
  String get aircraftFaiClass => 'FAI级别';

  @override
  String get aircraftFaiParaglider => '滑翔伞(FAI-3)';

  @override
  String get aircraftFaiHangGlider => '滑翔翼(FAI-1)';

  @override
  String get aircraftFaiRigidWing => '硬翼（FAI-5）';

  @override
  String get aircraftFaiRigidWingFai2 => '硬翼（FAI-2）';

  @override
  String get aircraftFaiPoweredParagliderFoot => '动力伞 - 助跑起飞(RPF)';

  @override
  String get aircraftFaiPoweredParagliderTrike => '动力伞 - 三轮式启动(RPL)';

  @override
  String get aircraftFaiPoweredAircraft => 'RAL（飞机/操纵杆控制）';

  @override
  String get aircraftFaiRigidWingPowered => 'RWL（飞机/移动重心控制）';

  @override
  String get aircraftFaiRigidWingFootLaunched => 'RWF（助跑起飞/移动重心控制）';

  @override
  String get aircraftFaiRigidGlider => 'RGL（飞机/旋翼机）';

  @override
  String get aircraftCategoryStandard => '标准级';

  @override
  String get aircraftCategoryPerformance => '性能级';

  @override
  String get aircraftCategoryCompetition => '竞赛级';

  @override
  String get aircraftCategoryFlexWing => '柔性翼';

  @override
  String get aircraftCategoryRigidWing => '刚性翼';

  @override
  String get aircraftCategoryClass1 => '1 类';

  @override
  String get aircraftCategoryClass5 => '5 类';

  @override
  String get aircraftManufacturer => '制造商';

  @override
  String get aircraftSelectManufacturer => '输入或选择制造商';

  @override
  String get aircraftModel => '型号';

  @override
  String get aircraftSelectModel => '输入或选择型号';

  @override
  String get aircraftName => '飞行器名称';

  @override
  String get aircraftParagliderCategory => '滑翔伞类别';

  @override
  String get aircraftHangGliderCategory => '滑翔翼类别';

  @override
  String get aircraftTandem => '双人座 / 载客飞行';

  @override
  String get aircraftTandemSubtitle => '该飞行器用于搭载两人';

  @override
  String get aircraftEngineType => '发动机类型';

  @override
  String get aircraftEngineNone => '无';

  @override
  String get aircraftEngineElectric => '电动';

  @override
  String get aircraftEngineInternalCombustion => '内燃机';

  @override
  String get aircraftTrimSpeed => '配平速度（km/h）';

  @override
  String get aircraftGoalGlideRatio => '目标滑翔比';

  @override
  String get aircraftPositiveNumberRequired => '请输入正数。';

  @override
  String get aircraftSave => '保存飞行器';

  @override
  String get flightDetailAircraft => '飞行器';

  @override
  String get flightDetailAircraftEdit => '编辑飞行器';

  @override
  String get flightDetailAircraftClass => 'FAI级别';

  @override
  String get flightDetailAircraftManufacturer => '制造商';

  @override
  String get flightDetailAircraftModel => '型号';

  @override
  String get flightDetailAircraftName => '飞行器名称';

  @override
  String get flightDetailAircraftCategory => '类别';

  @override
  String get flightDetailAircraftTandem => '双人座';

  @override
  String get flightDetailAircraftEngine => '发动机';

  @override
  String get flightDetailAircraftTrimSpeed => '配平速度';

  @override
  String get flightDetailAircraftGlideRatio => '目标滑翔比';

  @override
  String get aircraftTandemYes => '是';

  @override
  String get aircraftTandemNo => '否';

  @override
  String get notSet => '未设置';

  @override
  String get saving => '保存中…';

  @override
  String get asfcAccount => 'ASFC 账户';

  @override
  String get asfcAccountSubtitle => '使用 ASFC / GoFly 账户登录';

  @override
  String get xcontestAccount => 'XContest 账户';

  @override
  String get xcontestAccountSubtitle => '使用 XContest 账户登录';

  @override
  String get xcontestUsername => '用户名';

  @override
  String get xcontestPassword => '密码';

  @override
  String get xcontestUserId => '用户 ID';

  @override
  String get xcontestFullName => '姓名';

  @override
  String get xcontestProfileInformation => '账户信息';

  @override
  String get xcontestSignedIn => '已登录 XContest';

  @override
  String get xcontestCredentialsRequired => '请输入 XContest 用户名和密码。';

  @override
  String get xcontestInvalidCredentials => 'XContest 用户名或密码不正确。';

  @override
  String get xcontestConnectionFailed => '无法连接 XContest，请检查网络后重试。';

  @override
  String get xcontestLoginFailed => 'XContest 登录失败，请重试。';

  @override
  String get asfcUsername => '用户名或手机号';

  @override
  String get asfcPassword => '密码';

  @override
  String get asfcPasswordLogin => '密码登录';

  @override
  String get asfcSmsLogin => '验证码登录';

  @override
  String get asfcMobile => '手机号';

  @override
  String get asfcSmsCode => '短信验证码';

  @override
  String get asfcCaptcha => '图形验证码';

  @override
  String get asfcRefreshCaptcha => '刷新图形验证码';

  @override
  String get asfcSendSmsCode => '发送验证码';

  @override
  String asfcSmsCountdown(int seconds) {
    return '$seconds 秒后重试';
  }

  @override
  String get asfcMobileRequired => '请输入手机号。';

  @override
  String get asfcCaptchaRequired => '请输入图形验证码。';

  @override
  String get asfcSmsCodeRequired => '请输入短信验证码。';

  @override
  String get asfcSmsCredentialsRequired => '请输入手机号和短信验证码。';

  @override
  String get asfcCaptchaLoadFailed => '图形验证码加载失败。';

  @override
  String get asfcSmsCodeSendFailed => '短信验证码发送失败。';

  @override
  String get login => '登录';

  @override
  String get loggingIn => '正在登录…';

  @override
  String get logout => '退出登录';

  @override
  String get asfcSignedIn => '已登录';

  @override
  String get asfcProfileInformation => '账户信息';

  @override
  String get asfcRefreshProfile => '刷新账户信息';

  @override
  String get asfcProfileLoadFailed => '账户信息加载失败。';

  @override
  String get asfcNoProfileInformation => '暂无账户信息。';

  @override
  String get asfcInformationAvailable => '已提供';

  @override
  String get applyForCertificate => '申请证书';

  @override
  String get certificateDetails => '证书详情';

  @override
  String get certificateDetailsView => '详情';

  @override
  String get certificateCardView => '卡片';

  @override
  String get certificateSwipeHint => '左右滑动切换视图';

  @override
  String get certificateCardTitle => '航空运动飞行员执照';

  @override
  String get certificateIssued => '已持有';

  @override
  String get certificatePendingApproval => '待审核';

  @override
  String get certificatePendingApprovalSubtitle => '您的证书申请正在审核中。';

  @override
  String get certificateNumber => '证书编号';

  @override
  String get certificateLevel => '等级';

  @override
  String get certificateSportCode => '运动编码';

  @override
  String get certificateValidityStatus => '证书状态';

  @override
  String get certificateValidity => '有效期';

  @override
  String get certificateIssueDate => '签发日期';

  @override
  String get certificatePhoto => '照片';

  @override
  String get certificateUpgrade => '执照升级';

  @override
  String get certificateSignInList => '签注列表';

  @override
  String get certificateSignInDate => '签注日期';

  @override
  String get certificateReviewUnit => '审核人';

  @override
  String get certificateNoSignIns => '暂无签注记录';

  @override
  String get pilotTrainingRecords => '飞行员训练记录';

  @override
  String get pilotTrainingNoRecords => '暂无飞行员训练记录';

  @override
  String get pilotTrainingLoadFailed => '无法加载飞行员训练记录。';

  @override
  String get pilotTrainingSignInRequired => '请登录后查看飞行员训练记录。';

  @override
  String get pilotTrainingRetry => '重试';

  @override
  String get pilotTrainingAdd => '新增训练记录';

  @override
  String get pilotTrainingSubmit => '保存记录';

  @override
  String get pilotTrainingSaveFailed => '训练记录保存失败。';

  @override
  String get pilotTrainingRequired => '此项为必填项。';

  @override
  String get pilotTrainingSelect => '请选择';

  @override
  String get pilotTrainingWindEast => '东';

  @override
  String get pilotTrainingWindSouthEast => '东南';

  @override
  String get pilotTrainingWindSouth => '南';

  @override
  String get pilotTrainingWindSouthWest => '西南';

  @override
  String get pilotTrainingWindWest => '西';

  @override
  String get pilotTrainingWindNorthWest => '西北';

  @override
  String get pilotTrainingWindNorth => '北';

  @override
  String get pilotTrainingWindNorthEast => '东北';

  @override
  String get pilotTrainingResultFine => '优秀';

  @override
  String get pilotTrainingResultStandard => '合格';

  @override
  String get pilotTrainingResultNotStandard => '不合格';

  @override
  String get pilotTrainingDate => '训练日期';

  @override
  String get pilotTrainingLocation => '地点';

  @override
  String get pilotTrainingVenueHeight => '场地高度';

  @override
  String get pilotTrainingMetersUnit => '米';

  @override
  String get pilotTrainingWindDirection => '风向';

  @override
  String get pilotTrainingWindSpeed => '风速';

  @override
  String get pilotTrainingSubject => '训练科目';

  @override
  String get pilotTrainingNumberOfTimes => '训练次数';

  @override
  String get pilotTrainingAirbornePeriod => '留空时间';

  @override
  String get pilotTrainingResult => '训练结果';

  @override
  String get pilotTrainingMinutesUnit => '分钟';

  @override
  String get asfcFlightRecords => 'ASFC 飞行记录';

  @override
  String get asfcFlightSubmit => '提交飞行记录';

  @override
  String get asfcFlightEdit => '编辑飞行记录';

  @override
  String get asfcFlightDetails => '飞行记录详情';

  @override
  String get asfcFlightNoRecords => '暂无 ASFC 飞行记录';

  @override
  String get asfcFlightDate => '训练日期';

  @override
  String get asfcFlightAddress => '训练地点';

  @override
  String get asfcFlightModel => '机型';

  @override
  String get asfcFlightTask => '飞行任务';

  @override
  String get asfcFlightStartTime => '开始时间';

  @override
  String get asfcFlightEndTime => '结束时间';

  @override
  String get asfcFlightTime => '飞行时间';

  @override
  String get asfcFlightSeatType => '座位类型';

  @override
  String get asfcFlightFrontSeat => '前座';

  @override
  String get asfcFlightBackSeat => '后座';

  @override
  String get asfcFlightTakeoffMode => '起飞方式';

  @override
  String get asfcFlightSortie => '起落次数';

  @override
  String get asfcFlightAgency => '培训机构';

  @override
  String get asfcFlightCoach => '教练员';

  @override
  String get asfcFlightSignin => '教练签到备注';

  @override
  String get asfcFlightSelectAgency => '请选择培训机构';

  @override
  String get asfcFlightSelectCoach => '请选择教练员';

  @override
  String get asfcFlightLoading => '加载中…';

  @override
  String get asfcFlightRequired => '此项为必填项。';

  @override
  String get asfcFlightSelectionRequired => '请选择培训机构、教练员和起飞方式。';

  @override
  String get asfcFlightSaveFailed => '飞行记录保存失败。';

  @override
  String get asfcFlightDeleted => '飞行记录已删除。';

  @override
  String get asfcFlightDeleteFailed => '飞行记录删除失败。';

  @override
  String get asfcFlightDeleteTitle => '删除飞行记录？';

  @override
  String get asfcFlightDeleteConfirmation => '此飞行记录将被永久删除。';

  @override
  String get certificateApplication => 'ASFC 证书申请';

  @override
  String get certificateApplicationSubtitle => '通过 ASFC 账户提交伞翼执照申请。';

  @override
  String get certificateFullName => '姓名';

  @override
  String get certificateGender => '性别';

  @override
  String get certificateMale => '男';

  @override
  String get certificateFemale => '女';

  @override
  String get certificateBirthday => '出生日期';

  @override
  String get certificateCountry => '国籍';

  @override
  String get certificateEthnicity => '民族';

  @override
  String get certificateIdNumber => '身份证号';

  @override
  String get certificateMobile => '手机号';

  @override
  String get certificateEmail => '邮箱';

  @override
  String get certificateAddress => '地址';

  @override
  String get certificateArea => '常住地';

  @override
  String get certificateAgency => '培训机构';

  @override
  String get certificateCoachId => '教练 ID（可选）';

  @override
  String get certificateCoach => '教练';

  @override
  String get certificateCoachSelect => '请选择教练（可选）';

  @override
  String get certificateCoachesLoading => '正在加载教练列表…';

  @override
  String get certificateDocuments => '证明材料';

  @override
  String get certificateGroupPhotoWithCoach => '学员与教练合影';

  @override
  String get certificateImagePreview => '预览图片';

  @override
  String get licensePhoto => '上传执照照片';

  @override
  String get groupPhoto => '上传培训合照';

  @override
  String get licensePhotoUploaded => '执照照片已上传';

  @override
  String get groupPhotoUploaded => '培训合照已上传';

  @override
  String get certificateEmergencyContact => '紧急联系人';

  @override
  String get certificateContactName => '联系人姓名';

  @override
  String get certificateContactPhone => '联系人电话';

  @override
  String get certificateBloodType => '血型';

  @override
  String get certificateRequired => '此项为必填项。';

  @override
  String get certificatePhotoRequired => '请先上传两张证件照片。';

  @override
  String get certificateNotSignedIn => '请先登录 ASFC 账户。';

  @override
  String get certificateImageInvalid => '请选择小于 10 MB 的图片。';

  @override
  String get certificateImageUploadFailed => '图片上传失败。';

  @override
  String get certificateApplicationFailed => '证书申请失败。';

  @override
  String get certificateApplicationSuccess => '证书申请已提交。';

  @override
  String get submitApplication => '提交申请';

  @override
  String get submitting => '提交中…';

  @override
  String get asfcLoginFailed => '登录失败，请检查账户信息。';

  @override
  String asfcLoginFailedWithReason(String reason) {
    return '登录失败：$reason';
  }

  @override
  String get asfcConnectionFailed => '无法连接，请检查网络后重试。';

  @override
  String get asfcCredentialsRequired => '请输入用户名和密码。';

  @override
  String get showPassword => '显示密码';

  @override
  String get hidePassword => '隐藏密码';

  @override
  String get theme => '主题';

  @override
  String get language => '语言';

  @override
  String get varioSoundSettings => '升降音设置';

  @override
  String get varioSoundSettingsSubtitle => '音效、音量、阈值、音高与波形';

  @override
  String get gridSize => '网格大小';

  @override
  String get bluetoothSensor => '传感器';

  @override
  String get bluetoothSensorSubtitle => '连接外部 BLE 传感器';

  @override
  String get trackRecording => '航迹记录';

  @override
  String trackRecordingSubtitle(String interval, String detail) {
    return '$interval · $detail';
  }

  @override
  String get recordingIntervalEvery1s => '每 1 秒';

  @override
  String get recordingIntervalSmart => '智能';

  @override
  String get recordingDetailFull => '完整数据';

  @override
  String get recordingDetailXcTrack => 'XCTrack 风格';

  @override
  String get debug => '调试';

  @override
  String get simulatedFlightData => '模拟飞行数据';

  @override
  String get simulatedFlightDataSubtitle => '当没有连接 BLE 设备时输入模拟传感器数值';

  @override
  String get simStartLocation => '起始位置';

  @override
  String get simStartLatitude => '纬度';

  @override
  String get simStartLongitude => '经度';

  @override
  String get simStartUseCurrentLocation => '使用当前位置';

  @override
  String get simStartPickOnMap => '地图选点';

  @override
  String get simStartGpsFailed => '无法获取当前位置';

  @override
  String get simFollowTaskRoute => '按竞赛航线模拟飞行';

  @override
  String get simFollowTaskRouteSubtitle => '沿当前竞赛航线模拟飞行（起飞点 → 航点 → 终点）';

  @override
  String get simFollowTaskRouteNoTask => '请先载入竞赛任务';

  @override
  String get trackRecordingSmart => '智能（默认）';

  @override
  String get trackRecordingSmartSubtitle =>
      '至少间隔 1 秒，且仅在移动 ≥ 3 米或高度变化 ≥ 1 米时记录';

  @override
  String get trackRecordingEverySecond => '每 1 秒';

  @override
  String get trackRecordingEverySecondSubtitle => '无论是否移动，每秒记录一个点';

  @override
  String get trackRecordingChooseHint => '选择飞行过程中记录航迹点的频率。';

  @override
  String get recordMoreInformation => '记录更多信息';

  @override
  String get recordMoreInformationFull =>
      '每个点的完整数据：升降速率、风、气压、温度、GPS 精度、卫星数、电量、心率';

  @override
  String get recordMoreInformationXcTrack =>
      'XCTrack 风格：仅位置、气压/GPS 高度、航向、速度与时间';

  @override
  String get autoDeleteShortFlights => '自动删除短时飞行记录';

  @override
  String get autoDeleteShortFlightsSubtitle => '删除飞行时长短于所选时间的已完成记录';

  @override
  String get lowBatteryProtection => '低电量飞行保护';

  @override
  String get lowBatteryProtectionSubtitle => '电量低于 15% 时提醒，低于 5% 时自动保存并停止记录';

  @override
  String get shortFlightThreshold => '保留记录的最短飞行时长';

  @override
  String get shortFlightThreshold30Seconds => '30 秒';

  @override
  String get shortFlightThreshold1Minute => '1 分钟';

  @override
  String get shortFlightThreshold2Minutes => '2 分钟';

  @override
  String get shortFlightThreshold5Minutes => '5 分钟';

  @override
  String get deleteExistingShortFlightsTitle => '删除短时飞行记录？';

  @override
  String deleteExistingShortFlightsMessage(int count, String duration) {
    return '现有 $count 条飞行记录的时长短于 $duration。是否立即删除？此操作无法撤销。';
  }

  @override
  String get keep => '保留';

  @override
  String get clearAllControlsTitle => '清除所有控件？';

  @override
  String get clearAllControlsMessage => '这将从仪表盘中移除所有控件，且无法撤销。';

  @override
  String get blankInterfacePrompt =>
      '仪表盘为空。是否加载全部三个预设页面：Default、Land 和 Competition spectator？';

  @override
  String get yes => '是';

  @override
  String get no => '否';

  @override
  String get defaultDashboardFlight => '飞行仪表';

  @override
  String get defaultDashboardNavigation => '导航与降落';

  @override
  String get defaultDashboardConditions => '风况与环境';

  @override
  String get dashboardTemplateFlightDescription => '升降音、航向、高度、速度和飞行时间';

  @override
  String get dashboardTemplateNavigationDescription => '地图、最近降落点和起飞点参考';

  @override
  String get dashboardTemplateConditionsDescription => '风向、气象读数和爬升曲线';

  @override
  String get dashboardTemplateLanding => '降落点选择';

  @override
  String get dashboardTemplateLandingDescription => '地图、最近降落点、已保存降落点和起飞点参考';

  @override
  String get dashboardTemplateInstrumentConsole => '仪表与传感器';

  @override
  String get dashboardTemplateInstrumentConsoleDescription =>
      '飞行控制、实时传感器监视和飞行员读数';

  @override
  String get dashboardTemplateTakeoffCheck => '起飞检查';

  @override
  String get dashboardTemplateTakeoffCheckDescription => '风况、起飞点参考、GPS 状态和地图';

  @override
  String get pageTemplate => '页面布局模板';

  @override
  String get pageTemplateSubtitle => '用现成布局替换当前页面';

  @override
  String get pageTemplateChoose => '选择模板';

  @override
  String get pageTemplateReplaceTitle => '替换当前页面布局？';

  @override
  String pageTemplateReplaceMessage(String template) {
    return '应用“$template”将替换当前页面上的所有控件。其他页面以及本页标题和图标不会更改。此操作无法撤销。';
  }

  @override
  String get pageTemplateReplace => '替换页面布局';

  @override
  String pageTemplateFromLayout(String name) {
    return '来自“$name”的页面';
  }

  @override
  String pageTemplateControlCount(int count) {
    return '$count 个控件';
  }

  @override
  String get editMode => '编辑模式';

  @override
  String get interfaceLock => '锁定界面';

  @override
  String get interfaceUnlockInstructions => '滑动解锁';

  @override
  String pageOfPages(int current, int total) {
    return '第 $current 页，共 $total 页';
  }

  @override
  String get addControl => '添加控件';

  @override
  String get addPage => '添加页面';

  @override
  String get deletePage => '删除页面';

  @override
  String get clearAllControls => '清除所有控件';

  @override
  String controlsPlaced(int count) {
    return '已放置 $count 个';
  }

  @override
  String get flights => '飞行记录';

  @override
  String get flightsSubtitle => '已记录的飞行';

  @override
  String get tools => '工具';

  @override
  String get weather => '天气';

  @override
  String get weatherSubtitle => '所在位置的天气预报';

  @override
  String get weatherRefresh => '刷新';

  @override
  String get weatherNow => '现在';

  @override
  String get weatherToday => '今天';

  @override
  String get weatherHourly => '未来 24 小时';

  @override
  String get weatherDaily => '5 日预报';

  @override
  String weatherFeelsLike(int temp) {
    return '体感 $temp°';
  }

  @override
  String get weatherWind => '风';

  @override
  String weatherSpeedKmh(int speed) {
    return '$speed 公里/小时';
  }

  @override
  String weatherGustsKmh(int speed) {
    return '阵风 $speed 公里/小时';
  }

  @override
  String weatherGustsShort(int speed) {
    return '阵 $speed';
  }

  @override
  String weatherPrecipProbability(int percent) {
    return '降水概率 $percent%';
  }

  @override
  String get weatherHumidity => '湿度';

  @override
  String get weatherCloudCover => '云量';

  @override
  String get weatherPrecipitation => '降水';

  @override
  String get weatherPressure => '气压';

  @override
  String get weatherNoGps => '尚未获得 GPS 定位。请开启定位服务后重试。';

  @override
  String get weatherLoadFailed => '天气预报加载失败。请检查网络连接后重试。';

  @override
  String get weatherRetry => '重试';

  @override
  String get weatherDataBy => '数据来源 Open-Meteo';

  @override
  String get weatherConditionClear => '晴';

  @override
  String get weatherConditionMainlyClear => '基本晴朗';

  @override
  String get weatherConditionPartlyCloudy => '多云';

  @override
  String get weatherConditionOvercast => '阴';

  @override
  String get weatherConditionFog => '雾';

  @override
  String get weatherConditionDrizzle => '毛毛雨';

  @override
  String get weatherConditionRain => '雨';

  @override
  String get weatherConditionFreezing => '冻雨';

  @override
  String get weatherConditionSnow => '雪';

  @override
  String get weatherConditionShowers => '阵雨';

  @override
  String get weatherConditionThunder => '雷暴';

  @override
  String get weatherConditionUnknown => '未知';

  @override
  String get weatherSearchHint => '搜索城市或地点…';

  @override
  String get weatherSearchFailed => '搜索失败，请检查网络连接。';

  @override
  String get weatherNoResults => '没有匹配的地点';

  @override
  String get weatherTabDaily => '每日';

  @override
  String get weatherRowHours => '时间';

  @override
  String get weatherRowTemperature => '温度';

  @override
  String get weatherRowRain => '雨量';

  @override
  String get weatherRowWind => '风速';

  @override
  String get weatherRowGusts => '阵风';

  @override
  String get weatherRowWindDir => '风向';

  @override
  String get weatherModel => '预报模式';

  @override
  String get weatherPastDays => '历史天数';

  @override
  String get weatherPastDaysOff => '关闭';

  @override
  String weatherPastDaysShort(int days) {
    return '$days 天';
  }

  @override
  String get weatherPickOnMap => '地图选点';

  @override
  String get weatherFavorites => '收藏地点';

  @override
  String get weatherFavoriteAdd => '收藏该位置';

  @override
  String get weatherFavoriteRemove => '取消收藏';

  @override
  String get weatherFavoriteRename => '重命名';

  @override
  String get weatherFavoriteName => '名称';

  @override
  String weatherFavoriteSaved(String name) {
    return '已收藏“$name”';
  }

  @override
  String get weatherFavoriteRemoved => '已从收藏中移除';

  @override
  String get weatherFavoritesEmpty => '还没有收藏的地点';

  @override
  String get weatherFavoritesManage => '管理收藏地点';

  @override
  String get mapPickerTitle => '选择位置';

  @override
  String get mapPickerHint => '拖动地图将十字准心对准目标位置，然后确认。';

  @override
  String get mapPickerConfirm => '使用该位置';

  @override
  String get mapPickerMyLocation => '我的位置';

  @override
  String get weatherUnits => '单位';

  @override
  String get weatherUnitTemperature => '温度';

  @override
  String get weatherUnitWindSpeed => '风速';

  @override
  String get weatherUnitPrecipitation => '降水量';

  @override
  String get weatherSunrise => '日出';

  @override
  String get weatherSunset => '日落';

  @override
  String get weatherVisibility => '能见度';

  @override
  String get weatherSoilTemp => '土壤温度';

  @override
  String get weatherSoilMoisture => '土壤湿度';

  @override
  String get weatherRadiation => '辐射';

  @override
  String get weatherEt0 => 'ET₀ 参考蒸散量';

  @override
  String get weatherCape => 'CAPE 对流能量';

  @override
  String get weatherSnowfall => '降雪';

  @override
  String get weatherRain => '降雨';

  @override
  String get weatherCloudLow => '低云';

  @override
  String get weatherCloudMid => '中云';

  @override
  String get weatherCloudHigh => '高云';

  @override
  String get weatherHourlyDetail => '逐小时详情';

  @override
  String get weatherForecastDaily => '每日预报';

  @override
  String weatherWindSpeedAt(String time) {
    return '风速 · $time';
  }

  @override
  String get weatherUpperWinds => '高空风';

  @override
  String get weatherWind80m => '80 米风';

  @override
  String get weatherWind120m => '120 米风';

  @override
  String weatherAltitudeMeters(int meters) {
    return '$meters 米';
  }

  @override
  String weatherSourceBy(String source) {
    return '数据来源：$source';
  }

  @override
  String weatherFallbackNotice(String source) {
    return '$source 不可用 — 已由备用数据源提供';
  }

  @override
  String get pageIcon => '页面图标';

  @override
  String gridSizePx(int value) {
    return '$value 像素';
  }

  @override
  String get languageSystemDefault => '跟随系统';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageChineseSimplified => '简体中文';

  @override
  String get languageSystemDescription => '跟随设备语言';

  @override
  String get languageEnglishDescription => '英语';

  @override
  String get languageChineseSimplifiedDescription => '简体中文';

  @override
  String get languageApplyNote => '更改立即生效，无需重启。你的选择已保存在本设备上。';

  @override
  String get themeDarkThemes => '深色主题';

  @override
  String get themeLightThemes => '浅色主题';

  @override
  String get themeHighContrast => '高对比度（WCAG AAA）';

  @override
  String get themeApplyNote =>
      '更改立即生效，无需重启。你的选择已保存在本设备上。\n高对比度主题：纯黑/白背景搭配高饱和度点缀色——适合强烈阳光、缓解眼疲劳以及年长用户。';

  @override
  String get themeDarkCyan => '深青色（默认）';

  @override
  String get themeDarkSlate => '深石板灰';

  @override
  String get themeDarkAmber => '深琥珀色（夜视）';

  @override
  String get themeDarkForest => '深森林绿';

  @override
  String get themeDarkOcean => '深海蓝';

  @override
  String get themeLightSky => '浅天空蓝';

  @override
  String get themeLightSand => '浅沙色';

  @override
  String get themeLightMint => '浅薄荷绿';

  @override
  String get themeLightPaper => '浅纸张色';

  @override
  String get themeLightLavender => '浅薰衣草紫';

  @override
  String get themeDarkContrast => '深色高对比度';

  @override
  String get themeLightContrast => '浅色高对比度';

  @override
  String get themeDarkCyanDesc => '深色底 + 青色点缀（经典默认）';

  @override
  String get themeDarkSlateDesc => '商务深灰 + 蓝紫色点缀';

  @override
  String get themeDarkAmberDesc => '驾驶舱琥珀色，长时间夜航更护眼';

  @override
  String get themeDarkForestDesc => '深森林绿 + 金色阳光';

  @override
  String get themeDarkOceanDesc => '深海蓝紫 + 青珊瑚色';

  @override
  String get themeLightSkyDesc => '阳光下高对比度，最适合白天飞行';

  @override
  String get themeLightSandDesc => '温暖沙色底，长时间使用舒适';

  @override
  String get themeLightMintDesc => '清新薄荷绿，护眼';

  @override
  String get themeLightPaperDesc => '航图纸张风格，怀旧目视飞行';

  @override
  String get themeLightLavenderDesc => '柔和薰衣草 + 深紫，温和护眼';

  @override
  String get themeDarkContrastDesc => '纯黑 + 高饱和黄（WCAG AAA）';

  @override
  String get themeLightContrastDesc => '纯白 + 黑 + 深蓝（WCAG AAA）';

  @override
  String get controlKindData => '数据控件';

  @override
  String get controlKindWidget => '组件控件';

  @override
  String get controlGroupAltitude => '高度';

  @override
  String get controlGroupSpeedAndClimb => '速度与升降';

  @override
  String get controlGroupNavigation => '导航';

  @override
  String get controlGroupWeather => '气象与环境';

  @override
  String get controlGroupTime => '时间与计时';

  @override
  String get controlGroupSensors => '传感器与设备';

  @override
  String get controlGroupInstruments => '仪表';

  @override
  String get controlGroupMap => '地图与航点';

  @override
  String get controlGroupTasks => '任务';

  @override
  String get controlGroupTools => '工具';

  @override
  String get controlClimbAverage => '平均爬升';

  @override
  String get controlTakeoffWaypoint => '起飞点导航';

  @override
  String get controlDefaultLandingWaypoint => '默认降落点';

  @override
  String get controlNearestLandingWaypoint => '最近降落点';

  @override
  String get takeoffPointLabel => '起飞点';

  @override
  String get takeoffDistanceLabel => '距离';

  @override
  String get takeoffAltitudeDifferenceLabel => '高度差';

  @override
  String get landingCurrentAltitudeLabel => '当前高度';

  @override
  String get landingPointAltitudeLabel => '降落点高度';

  @override
  String get landingAltitudeDifferenceLabel => '高度差';

  @override
  String get landingRelativeAhead => '前方';

  @override
  String get landingRelativeRightFront => '右前方';

  @override
  String get landingRelativeRight => '右侧';

  @override
  String get landingRelativeRightBack => '右后方';

  @override
  String get landingRelativeBehind => '后方';

  @override
  String get landingRelativeLeftBack => '左后方';

  @override
  String get landingRelativeLeft => '左侧';

  @override
  String get landingRelativeLeftFront => '左前方';

  @override
  String get waypointBearingLabel => '方位';

  @override
  String get waypointRequiredGlideRatioLabel => '所需滑翔比';

  @override
  String get waypointEtaLabel => '预计';

  @override
  String get climbAverageLabel => '平均爬升';

  @override
  String get peakLabel => '峰值';

  @override
  String get controlVerticalGraph => '垂直图表';

  @override
  String get controlAltitude => '海拔';

  @override
  String get controlGpsAltitude => 'GPS 高度';

  @override
  String get controlBaroAltitude => '气压高度';

  @override
  String get controlAltitudeAboveTakeoff => '相对起飞点高度';

  @override
  String get controlMaxAltitude => '最高海拔';

  @override
  String get controlThermalGain => '热气流爬升';

  @override
  String get controlLastThermalGain => '上次热气流爬升';

  @override
  String get controlVerticalSpeed => '升降速率';

  @override
  String get controlVarioArcGauge => '弧形平均升降表';

  @override
  String get controlVarioLinearGauge => '直线型气压升降指示表';

  @override
  String get controlGroundSpeed => '地速';

  @override
  String get controlGlide => '滑翔比';

  @override
  String get controlHeading => '航向';

  @override
  String get controlGpsAccuracy => 'GPS 精度';

  @override
  String get controlLocation => '位置';

  @override
  String get controlWindSpeed => '风速';

  @override
  String get controlWindDirection => '风向';

  @override
  String get controlPressure => '气压';

  @override
  String get controlTemperature => '温度';

  @override
  String get controlClock => '时钟';

  @override
  String get controlFlightTime => '飞行时间';

  @override
  String get controlAirTime => '空中时间';

  @override
  String get controlDistanceToTakeoff => '距起飞点距离';

  @override
  String get controlDistanceToNearestLanding => '距最近降落点距离';

  @override
  String get controlDistanceToDefaultLanding => '距默认降落点距离';

  @override
  String get controlBearingToNearestLanding => '至最近降落点方位';

  @override
  String get controlBearingToDefaultLanding => '至默认降落点方位';

  @override
  String get controlSunrise => '日出';

  @override
  String get controlSunset => '日落';

  @override
  String get controlStatusLine => '状态栏';

  @override
  String get controlCompassWind => '罗盘与风向';

  @override
  String get controlCompetitionTask => '竞赛航线';

  @override
  String get controlTaskOptimalNav => '竞赛最优航线';

  @override
  String get taskNextPointLabel => '下一点';

  @override
  String get competitionTaskTitle => '竞赛航线';

  @override
  String get competitionTaskSubtitle => '创建或导入绕点航线';

  @override
  String get competitionServerTasks => '服务器航线';

  @override
  String get competitionServerBrowse => '浏览服务器航线';

  @override
  String get competitionServerUpload => '上传/替换我的航线';

  @override
  String get competitionServerSignInRequired => '请先登录 ParaBeacon 账户再上传航线。';

  @override
  String get competitionServerUploading => '正在上传航线…';

  @override
  String get competitionServerUploadSuccess => '航线已上传，服务器中该账户的原有航线已替换。';

  @override
  String get competitionServerRequestFailed => '无法连接 ParaBeacon 服务器。';

  @override
  String get competitionServerEmpty => '服务器上还没有分享的航线。';

  @override
  String get competitionServerLoadFailed => '无法加载服务器航线。';

  @override
  String get competitionServerTaskLoaded => '已将服务器航线设为当前航线。';

  @override
  String get competitionServerTaskReadOnly => '此航线来自服务器，当前为只读。复制到本地后即可修改。';

  @override
  String get competitionCopyToLocalTask => '复制到当前本地航线';

  @override
  String get competitionTaskCopiedToLocal => '已复制到当前本地航线，现在可以编辑。';

  @override
  String get competitionServerTaskUnselected => '已取消当前航线。';

  @override
  String get competitionServerDeleteOwnTask => '删除我的服务器航线';

  @override
  String get competitionServerDeleteTaskConfirm =>
      '要从服务器删除你分享的航线吗？使用该航线的飞行员将不再匹配到此航线。';

  @override
  String get competitionServerTaskDeleted => '已删除服务器航线。';

  @override
  String get competitionServerUnselectCurrentTask => '取消当前航线';

  @override
  String get competitionServerCurrentTask => '当前航线';

  @override
  String get competitionMapTaskFilter => '按当前竞赛航线筛选飞行员';

  @override
  String get competitionMapLocalTask => '本地航线';

  @override
  String get competitionMapAllPilots => '所有飞行员';

  @override
  String get competitionMapSignInToLoad => '请登录后浏览服务器航线。';

  @override
  String get competitionMapTaskLoadFailed => '无法加载服务器航线。';

  @override
  String get competitionServerPreview => '预览航线';

  @override
  String get competitionServerUseTask => '使用此航线';

  @override
  String competitionTaskSummarySubtitle(int count) {
    return '$count 个绕点';
  }

  @override
  String competitionTurnpointShort(int number) {
    return '绕点 $number';
  }

  @override
  String get competitionNoTask => '尚无竞赛航线。请添加绕点或导入 .xctsk 文件。';

  @override
  String get competitionTaskComplete => '航线完成';

  @override
  String get competitionPrevTargetTooltip => '上一个目标';

  @override
  String get competitionNextTargetTooltip => '下一个目标';

  @override
  String get competitionNextTurnpointLabel => '下一绕点';

  @override
  String get competitionGoalDistanceLabel => '终点';

  @override
  String get competitionAddTurnpoint => '添加绕点';

  @override
  String get competitionUnnamedTask => '未命名航线';

  @override
  String get competitionRenameTask => '重命名航线';

  @override
  String get competitionTotalDistance => '总距离';

  @override
  String get competitionSpeedSection => '计时段';

  @override
  String get competitionTurnpointsCount => '绕点数';

  @override
  String get competitionTurnpoints => '绕点';

  @override
  String get competitionObjectiveHint => '点击绕点以选择下一个目标；高亮绕点即为当前目标。';

  @override
  String get competitionNextObjective => '下一个目标';

  @override
  String get competitionRunStarted => '竞赛计时中';

  @override
  String get competitionRunFinished => '竞赛已结束';

  @override
  String competitionStartedAt(String time) {
    return '开始：$time';
  }

  @override
  String competitionFinishedAt(String time) {
    return '结束：$time';
  }

  @override
  String competitionElapsed(String duration) {
    return '用时：$duration';
  }

  @override
  String get competitionElapsedUnavailable => '尚未经过 Start 目标，无法计算用时。';

  @override
  String get competitionSaveResult => '保存成绩';

  @override
  String get competitionSavedResults => '已保存成绩';

  @override
  String get competitionStartSection => '计时起点 (SSS)';

  @override
  String get competitionStartHint => '将某个绕点标记为起点 (SSS) 后可配置出发设置。';

  @override
  String get competitionStartType => '起飞类型';

  @override
  String get competitionStartTypeRace => '竞速到终点';

  @override
  String get competitionStartTypeElapsed => '计时赛';

  @override
  String get competitionStartDirection => '方向';

  @override
  String get competitionStartExit => '出圈';

  @override
  String get competitionStartEnter => '进圈';

  @override
  String get competitionTimeGates => '出发时间';

  @override
  String get competitionAddGate => '添加时间';

  @override
  String get competitionNoGates => '尚未设置出发时间。';

  @override
  String get competitionGoalSection => '终点';

  @override
  String get competitionGoalType => '终点类型';

  @override
  String get competitionGoalCylinder => '圆柱';

  @override
  String get competitionGoalLine => '终点线';

  @override
  String get competitionDeadline => '关门时间';

  @override
  String get competitionNoDeadline => '未设置';

  @override
  String get competitionEditLocation => '编辑位置';

  @override
  String get competitionEditRadius => '编辑半径';

  @override
  String get competitionEditName => '编辑名称';

  @override
  String get competitionPickOnMap => '在地图上选点';

  @override
  String get competitionPickLanding => '从降落点选择';

  @override
  String get competitionPickManual => '输入坐标';

  @override
  String get competitionWaypointName => '航点名称';

  @override
  String get competitionWaypointAltitude => '地面海拔';

  @override
  String get competitionNoLandingPoints => '没有已保存的降落点。';

  @override
  String get competitionInvalidCoordinates => '请输入有效的经纬度。';

  @override
  String get competitionRadius => '半径';

  @override
  String get competitionInvalidRadius => '请输入 1 到 200000 米之间的半径。';

  @override
  String get competitionSetRole => '设置角色';

  @override
  String get competitionRoleTakeoff => '起飞';

  @override
  String get competitionRoleSss => '起点';

  @override
  String get competitionRoleEss => '终计时';

  @override
  String get competitionRoleTurnpoint => '绕点';

  @override
  String get competitionImportFile => '导入 .xctsk 文件';

  @override
  String get competitionScanQr => '扫描二维码';

  @override
  String get competitionScanQrHint => '将摄像头对准 XCTrack 航线二维码。';

  @override
  String get competitionScanImage => '从图片扫描二维码';

  @override
  String get competitionScanFailed => '二维码扫描失败。';

  @override
  String get competitionNoQrFound => '该图片中未找到二维码。';

  @override
  String get competitionToggleTorch => '开关闪光灯';

  @override
  String get competitionSwitchCamera => '切换摄像头';

  @override
  String get competitionDownloadUrl => '从网址下载';

  @override
  String get competitionDownload => '下载';

  @override
  String get competitionDownloading => '正在下载航线…';

  @override
  String get competitionDownloadUrlHint => 'https://… 或航线代码';

  @override
  String get competitionDownloadUrlHelp =>
      '输入 .xctsk 文件链接、xctrack.org 规划链接或 XContest 航线代码。';

  @override
  String get competitionDownloadFailed => '下载失败。';

  @override
  String get competitionDownloadInvalidUrl => '链接无效。';

  @override
  String get competitionDownloadBlocked => '该地址不被允许。';

  @override
  String get competitionDownloadTooLarge => '该航线文件过大。';

  @override
  String get competitionShowQr => '显示二维码';

  @override
  String get competitionShowQrHint => '用 XCTrack 或其他 XCTSK 应用扫描即可加载该航线。';

  @override
  String get competitionQrTooBig => '航线过大，无法生成二维码，请改用文件分享。';

  @override
  String get competitionImportCode => '导入航线代码';

  @override
  String get competitionImportCodeHint => '粘贴 XCTSK: 航线代码或航线 JSON';

  @override
  String get competitionImport => '导入';

  @override
  String get competitionImportFailed => '无法读取该航线。';

  @override
  String get competitionImported => '航线已导入。';

  @override
  String get competitionExportFile => '导出 .xctsk 文件';

  @override
  String get competitionExportFailed => '导出失败。';

  @override
  String get competitionCopyCode => '复制航线代码';

  @override
  String get competitionCodeCopied => '航线代码已复制。';

  @override
  String get competitionClearTask => '清除航线';

  @override
  String get competitionClearConfirm => '是否移除当前竞赛航线？';

  @override
  String get controlSensorBattery => '传感器电量';

  @override
  String get controlPhoneBattery => '手机电量';

  @override
  String get controlHeartRate => '心率';

  @override
  String get controlVario => '升降率条';

  @override
  String get controlGroundSpeedGauge => '地速表';

  @override
  String get controlVerticalSpeedGauge => '升降速率表';

  @override
  String get controlAltitudeGauge => '高度表';

  @override
  String get controlDebugSensor => '调试传感器';

  @override
  String get controlDataMonitor => '数据监视器';

  @override
  String get controlMap => '地图';

  @override
  String get controlFlightButton => '飞行按钮';

  @override
  String get controlUnknown => '未知';

  @override
  String controlSettingsTitle(String control) {
    return '$control 设置';
  }

  @override
  String get searchControls => '搜索控件';

  @override
  String get noControlsAvailable => '暂无可用控件';

  @override
  String noControlsMatch(String query) {
    return '没有与“$query”匹配的控件';
  }

  @override
  String get noControlsInDirectory => '此目录中暂无控件';

  @override
  String get settings => '设置';

  @override
  String get duplicate => '复制';

  @override
  String get bringToFront => '移到顶层';

  @override
  String get sendToBack => '移到底层';

  @override
  String get controlNoSettings => '此控件没有可设置项。';

  @override
  String get controlSettingsTabAppearance => '外观';

  @override
  String get controlSettingsTabMap => '地图';

  @override
  String get controlSettingsTabLayers => '图层';

  @override
  String get controlSettingsTabPilots => '飞行员';

  @override
  String get controlSettingsTabMarkers => '标记';

  @override
  String get controlSettingsTabPrecision => '精度';

  @override
  String get controlSettingsTabThermal => '热气流助理';

  @override
  String get controlWindDir => '风向';

  @override
  String get locationNoFix => '无 GPS 定位';

  @override
  String get mapNoBasemap => '无底图';

  @override
  String mapOffline(String filename) {
    return '离线 · $filename';
  }

  @override
  String get mapOfflineNoFilename => '离线';

  @override
  String get mapRecenterTooltip => '重新居中';

  @override
  String get mapZoomInTooltip => '放大';

  @override
  String get mapZoomOutTooltip => '缩小';

  @override
  String get mapCacheTitle => '地图缓存数据';

  @override
  String get mapCacheSubtitle => '按地图源显示已缓存的数据块，并提供汇总。';

  @override
  String get mapCacheSummary => '总计';

  @override
  String get mapCacheLegacySource => '未分类的旧缓存';

  @override
  String get mapCacheClearTitle => '清除地图缓存？';

  @override
  String get mapCacheClearConfirmation => '将删除已下载的在线地图数据块，不会影响 .mbtiles 离线地图。';

  @override
  String get mapCacheCleared => '地图缓存已清除。';

  @override
  String get mapCacheClearFailed => '无法清除地图缓存。';

  @override
  String get mapCacheSizeLoading => '正在统计地图缓存数据…';

  @override
  String get mapCacheSizeUnavailable => '暂时无法读取地图缓存数据';

  @override
  String mapCacheSizeDetails(String size, int tiles) {
    return '$size · $tiles 个数据块';
  }

  @override
  String get mapHeading => '航向';

  @override
  String get mapAltitude => '高度';

  @override
  String get flightLibraryStorageTitle => '飞行库占用空间';

  @override
  String get flightLibraryStorageSubtitle => '已保存飞行记录所占用的存储空间。';

  @override
  String get flightLibraryStorageLoading => '正在统计飞行库大小…';

  @override
  String get flightLibraryStorageUnavailable => '暂时无法读取飞行库大小';

  @override
  String flightLibraryStorageDetails(String size, int flights) {
    return '$size · $flights 条飞行记录';
  }

  @override
  String get mapRequiredGlideRatio => '所需滑翔比';

  @override
  String get varioLegendSink => '下沉';

  @override
  String get varioLegendNeutral => '中性';

  @override
  String get varioLegendLift => '上升';

  @override
  String get gpsNotificationTitle => 'ParaBeacon — 正在记录飞行';

  @override
  String get gpsNotificationText => '屏幕关闭时仍在记录飞行轨迹。点按以返回。';

  @override
  String get gpsNotificationChannel => '飞行记录';

  @override
  String get debugSensorTitle => '传感器调试';

  @override
  String get debugSensorReset => '重置';

  @override
  String get debugSensorVerticalSpeed => '垂直速度';

  @override
  String get debugSensorAltitude => '高度';

  @override
  String get debugSensorGroundSpeed => '地速';

  @override
  String get debugSensorHeading => '航向';

  @override
  String get debugSensorWindSpeed => '风速';

  @override
  String get debugSensorWindDirection => '风向';

  @override
  String get androidFlightPermissionsTitle => '后台飞行记录权限';

  @override
  String get androidFlightPermissionsBatteryWarning =>
      '电池管理：如果电池使用受到限制，Android 可能会在 ParaBeacon 进入后台后停止应用运行，导致飞行记录中断。建议将电池使用方式设为“不受限制”以降低此风险。';

  @override
  String get androidFlightPermissionsLocationWarning =>
      '后台定位：如果未授予“始终允许”访问权限，Android 可能会在 ParaBeacon 进入后台或屏幕关闭时暂停或停止 GPS 更新，导致飞行数据无法连续记录。';

  @override
  String get androidFlightPermissionBatteryTitle => '电池使用方式';

  @override
  String get androidFlightPermissionBatteryUnrestricted => '不受限制';

  @override
  String get androidFlightPermissionBatteryNotUnrestricted => '未设为不受限制';

  @override
  String get androidFlightPermissionLocationTitle => '后台定位 · 始终允许';

  @override
  String get androidFlightPermissionGranted => '已允许';

  @override
  String get androidFlightPermissionMissing => '未允许';

  @override
  String get androidFlightPermissionOpenBattery => '电池设置';

  @override
  String get androidFlightPermissionOpenLocation => '定位设置';

  @override
  String get androidFlightPermissionsOemNote =>
      '通过 Android 电池优化豁免状态确认是否已设为“不受限制”。部分制造商还会在自有设置中施加额外的后台运行限制。';

  @override
  String get androidFlightPermissionsDisablePrompt => '停止检查并隐藏此提示';

  @override
  String get androidFlightPermissionRecheck => '重新检测';

  @override
  String get flightButtonStart => '开始';

  @override
  String get flightButtonStop => '停止';

  @override
  String get flightButtonAuto => '自动';

  @override
  String get flightButtonAutoTooltip => '点按切换自动检测；长按设置选项';

  @override
  String get flightAutoSettingsTitle => '自动起飞 / 着陆';

  @override
  String get flightAutoSettingsSubtitle => '调整全局自动起飞与着陆检测设置';

  @override
  String get resetToDefaults => '恢复默认';

  @override
  String get flightAutoTakeoffSpeed => '起飞速度阈值';

  @override
  String get flightAutoLandingMinimumFlight => '着陆检测前的最短飞行时间';

  @override
  String get flightAutoLandingSpeedSensitivity => '着陆速度阈值';

  @override
  String get flightLandingAutomatic => '自动着陆';

  @override
  String get flightLandingAutomaticDescription => '检测到着陆后自动结束飞行';

  @override
  String get flightLandingManual => '手动确认';

  @override
  String get flightLandingManualDescription => '检测到着陆后先询问，再结束飞行';

  @override
  String get flightLandingNoDetection => '不检测着陆';

  @override
  String get flightLandingNoDetectionDescription => '仍自动检测起飞；着陆时手动停止';

  @override
  String get flightLandingDetectedTitle => '检测到着陆';

  @override
  String get flightLandingDetectedBody => '确认着陆并结束本次飞行记录吗？';

  @override
  String get flightLandingConfirm => '刚刚着陆';

  @override
  String get flightLandingStillFlying => '仍在飞行';

  @override
  String flightRecordingReadout(int points, String km) {
    return '记录中 · $points 点 · $km km';
  }

  @override
  String get settingShowTitle => '显示标题';

  @override
  String get settingShowBorder => '显示边框';

  @override
  String get settingBorderColor => '边框颜色';

  @override
  String get settingBorderWidth => '边框宽度';

  @override
  String get settingCornerRadius => '圆角半径';

  @override
  String get settingControlOpacity => '控件不透明度';

  @override
  String get settingBackgroundColor => '背景颜色';

  @override
  String get settingBackgroundOpacity => '背景不透明度';

  @override
  String get settingShowVerticalAcceleration => '显示垂直加速度';

  @override
  String get settingVerticalAccelerationFillOpacity => '加速度填充不透明度';

  @override
  String get settingVerticalGraphInterval => '显示时间范围';

  @override
  String get settingVerticalGraphStep => '垂直刻度';

  @override
  String get settingVerticalGraphDotSize => '点大小';

  @override
  String get settingVarioShowReadout => '显示读数框';

  @override
  String get settingVarioShowScale => '显示刻度';

  @override
  String get settingTextColor => '文字颜色';

  @override
  String get settingTextOpacity => '文字不透明度';

  @override
  String get settingReceiveTouch => '接收触摸事件';

  @override
  String get settingScaleMax => '量程（最大值）';

  @override
  String get settingVarioColorMinus10 => '−10 m/s 颜色';

  @override
  String get settingVarioColorMinus7 => '−7 m/s 颜色';

  @override
  String get settingVarioColorMinus3 => '−3 m/s 颜色';

  @override
  String get settingVarioColorZero => '0 m/s 颜色';

  @override
  String get settingVarioColorPlus3 => '+3 m/s 颜色';

  @override
  String get settingVarioColorPlus7 => '+7 m/s 颜色';

  @override
  String get settingVarioColorPlus10 => '+10 m/s 颜色';

  @override
  String get settingVarioColorsGlobalNote => '这些颜色由所有 Vario bar 和地图飞行轨迹线共享。';

  @override
  String get settingAveragingInterval => '平均时长';

  @override
  String get settingCoordinateFormat => '坐标格式';

  @override
  String get settingCoordinateDecimal => '十进制度';

  @override
  String get settingCoordinateDms => '度 / 分 / 秒';

  @override
  String get settingDecimalPlaces => '小数位数';

  @override
  String get settingDecimalPlacesAuto => '自动';

  @override
  String get settingDecimalPlacesDefault => '默认';

  @override
  String get settingLatitudeDecimals => '纬度小数位数';

  @override
  String get settingLongitudeDecimals => '经度小数位数';

  @override
  String get settingDmsSecondsDecimals => '度分秒中的秒小数位数';

  @override
  String get settingAverageDecimals => '平均值小数位数';

  @override
  String get settingPeakDecimals => '峰值小数位数';

  @override
  String get settingRatioDecimals => '滑翔比小数位数';

  @override
  String get settingVarioDecimals => '升降率小数位数';

  @override
  String get settingHeadingDecimals => '航向小数位数';

  @override
  String get settingWindSpeedDecimals => '风速小数位数';

  @override
  String get settingGroundSpeedDecimals => '地速小数位数';

  @override
  String get settingWindDirectionDecimals => '风向小数位数';

  @override
  String get settingZoomLevelDecimals => '缩放级别小数位数';

  @override
  String get settingGridDistanceDecimals => '网格距离小数位数';

  @override
  String get settingMapScaleDistanceDecimals => '地图比例尺距离小数位数';

  @override
  String get settingVarioMinimumDecimals => '升降率量程下限小数位数';

  @override
  String get settingSinkThresholdDecimals => '下沉阈值小数位数';

  @override
  String get settingLiftThresholdDecimals => '爬升阈值小数位数';

  @override
  String get settingVarioMaximumDecimals => '升降率量程上限小数位数';

  @override
  String get settingAltitudeDecimals => '高度小数位数';

  @override
  String get settingAccelerationDecimals => '加速度小数位数';

  @override
  String get settingDistanceDecimals => '距离小数位数';

  @override
  String get settingAltitudeDifferenceDecimals => '高度差小数位数';

  @override
  String get settingBearingDecimals => '方位角小数位数';

  @override
  String get settingAccuracyDecimals => '精度小数位数';

  @override
  String get settingAltitudeSource => '高度来源';

  @override
  String get settingAltitudeSourceAuto => '自动（优先气压）';

  @override
  String get settingAltitudeSourceGps => 'GPS 高度';

  @override
  String get settingAltitudeSourceBaro => '气压高度';

  @override
  String get settingShowSourceIcon => '显示来源图标';

  @override
  String get settingFormat => '格式';

  @override
  String get settingFormatDegrees => '度数（0-360°）';

  @override
  String get settingFormatBearing => '方位角';

  @override
  String get settingFormatCardinal => '方位';

  @override
  String get settingFormatNone => '不显示';

  @override
  String get settingBearingReference => '方向基准';

  @override
  String get settingBearingAbsolute => '绝对方位（罗盘）';

  @override
  String get settingBearingRelative => '相对方位（相对航向）';

  @override
  String get settingShowSeconds => '显示秒';

  @override
  String get settingShowAutoDetect => '显示自动检测复选框';

  @override
  String get settingShowFlightTime => '显示飞行时间';

  @override
  String get settingShowRecordingStats => '显示记录点数和距离';

  @override
  String get settingShowDistance => '显示距离';

  @override
  String get settingShowBearingMetric => '显示方位';

  @override
  String get settingShowElevation => '显示高度差';

  @override
  String get settingShowGlide => '显示滑翔比';

  @override
  String get settingShowEta => '显示预计到达时间';

  @override
  String get settingShowGps => '显示 GPS 状态';

  @override
  String get settingGpsDetailed => '详细 GPS 状态';

  @override
  String get settingShowBluetooth => '显示蓝牙传感器';

  @override
  String get settingShowSensorBattery => '显示传感器电量';

  @override
  String get settingShowDeviceBattery => '显示设备电量';

  @override
  String get settingShowFlightTimer => '显示飞行计时';

  @override
  String get settingShowClock => '显示时钟';

  @override
  String get settingTimeFormat => '时间格式';

  @override
  String get settingTimeFormat24h => '24 小时制';

  @override
  String get settingTimeFormat12h => '12 小时制（上午/下午）';

  @override
  String get settingGlideAvg => '滑翔比平均';

  @override
  String get settingGlideAvgInstant => '瞬时';

  @override
  String settingGlideAvgSeconds(String seconds) {
    return '$seconds 秒';
  }

  @override
  String get settingGlideLeadingOne => '显示前缀“1:”';

  @override
  String get settingGlideShowVario => '上升时显示升降率';

  @override
  String get settingFollowPosition => '跟随位置';

  @override
  String get settingZoom => '缩放';

  @override
  String get settingMapSource => '地图源';

  @override
  String get settingMapSourceNone => '无（无底图）';

  @override
  String get settingMapSourceOsm => 'OpenStreetMap';

  @override
  String get settingMapSourceOsmFr => 'OSM 法国';

  @override
  String get settingMapSourceCartoDark => 'Carto 暗色';

  @override
  String get settingMapSourceCartoVoyager => 'Carto Voyager';

  @override
  String get settingMapSourceGoogle => '谷歌地图';

  @override
  String get settingMapSourceGoogleSat => '谷歌卫星';

  @override
  String get settingMapSourceAmap => '高德地图';

  @override
  String get settingMapSourceAmapSat => '高德卫星';

  @override
  String get settingMapSourceOpenTopoMap => 'OpenTopoMap 地形图';

  @override
  String get settingMapSourceEsriImagery => 'Esri 卫星影像';

  @override
  String get settingRotation => '旋转';

  @override
  String get settingRotationNorth => '上方为北';

  @override
  String get settingRotationTrack => '航向朝上';

  @override
  String get settingShowNorth => '显示北方向';

  @override
  String get settingShowPublicPilots => '显示公开飞行员实时位置';

  @override
  String get settingShowPublicPilotsSubtitle =>
      '显示 ParaBeacon 和 XContest LiveTrack 提供的可用公开飞行员位置。';

  @override
  String get settingShowOfflinePilots => '显示离线飞行员';

  @override
  String get settingShowPilotName => '显示飞行员姓名';

  @override
  String get settingShowPilotAltitude => '显示飞行员高度';

  @override
  String get settingShowPilotSpeed => '显示飞行员速度';

  @override
  String get settingPilotTrailOpacity => '飞行员航迹透明度';

  @override
  String get appUpdateAvailableTitle => '发现新版本';

  @override
  String appUpdateWifiRequired(String version) {
    return '发现版本 $version。请连接 Wi-Fi 后下载 APK。';
  }

  @override
  String appUpdateMobileDataPrompt(String version) {
    return '发现版本 $version。要现在使用移动数据下载吗？这可能会消耗你的移动数据流量。';
  }

  @override
  String appUpdateDownloadedBody(String version) {
    return '版本 $version 已下载。Android 将提示你确认安装。';
  }

  @override
  String get appUpdateInstallPermissionBody =>
      '请在 Android 设置中允许 ParaBeacon 安装 APK 更新，然后返回并点击“安装”。';

  @override
  String get appUpdateDownloadOverWifi => '通过 Wi-Fi 下载';

  @override
  String get appUpdateDownloadOverMobileData => '通过移动数据下载';

  @override
  String appUpdateDownloading(String version) {
    return '正在下载版本 $version';
  }

  @override
  String get appUpdateInstall => '安装';

  @override
  String get appUpdateLater => '稍后';

  @override
  String get settingPilotArrowSize => '飞行员箭头大小';

  @override
  String get settingLineThickness => '线条粗细';

  @override
  String get settingTracklogLength => '航迹长度（0 = 全部）';

  @override
  String get settingLatestThermals => '显示最近 N 个热气流';

  @override
  String get settingBubbleGrowDuration => '气泡生长时长（0 = 立即）';

  @override
  String get settingShowTrack => '显示飞行航迹';

  @override
  String get settingThermalZoom => '缩放';

  @override
  String get settingThermalBubbles => '气泡';

  @override
  String get settingThermalDetect => '热气流探测';

  @override
  String get settingThermalActionSound => '热气流动作声音';

  @override
  String get mapThermalStrongLift => '强上升气流';

  @override
  String get mapThermalTighten => '收紧转弯靠近核心';

  @override
  String get mapThermalFlatten => '压平曲线靠近核心';

  @override
  String mapThermalZoom(String zoom) {
    return '$zoom× · 热气流';
  }

  @override
  String get settingWindAlgorithm => '在计算中考虑风';

  @override
  String get settingWindAlgorithmNone => '无';

  @override
  String get settingWindAlgorithmClassic => '经典';

  @override
  String get settingWindAlgorithmParticle => '粒子漂移';

  @override
  String get settingShowWind => '显示风';

  @override
  String get settingShowSun => '显示太阳位置';

  @override
  String get settingShowBearing => '显示方位（航线）线';

  @override
  String get settingShowCompetitionTask => '显示竞赛航线';

  @override
  String get settingShowTakeoffLine => '显示到起飞点的连线';

  @override
  String get settingShowScale => '显示地图比例尺';

  @override
  String get settingShowAirspace => '显示空域';

  @override
  String get settingAirspaceCount => '绘制最近的空域数量';

  @override
  String get settingShowLegend => '显示升降音图例';

  @override
  String get settingShowZoomLevel => '显示缩放级别';

  @override
  String get settingShowAttribution => '显示地图来源标注';

  @override
  String get settingShowStatus => '显示航向/高度与 GPS 状态';

  @override
  String get settingShowTakeoffPoint => '显示起飞点';

  @override
  String get settingShowDefaultLandingPoint => '显示默认降落点';

  @override
  String get settingShowNearestLandingPoint => '显示距离最近的降落点';

  @override
  String get settingShowDefaultLandingLine => '显示到默认降落点的连线';

  @override
  String get settingShowNearestLandingLine => '显示到距离最近降落点的连线';

  @override
  String get settingTakeoffPointColor => '起飞点标记颜色';

  @override
  String get settingDefaultLandingPointColor => '默认降落点标记颜色';

  @override
  String get settingNearestLandingPointColor => '距离最近降落点标记颜色';

  @override
  String get settingTakeoffLineColor => '起飞点连线颜色';

  @override
  String get settingDefaultLandingLineColor => '默认降落点连线颜色';

  @override
  String get settingNearestLandingLineColor => '距离最近降落点连线颜色';

  @override
  String get settingLandingDirectionArrowColor => '降落点方向箭头颜色';

  @override
  String get colorPalettePreferencesTitle => '颜色选择器调色板';

  @override
  String colorPalettePreferencesSubtitle(int count) {
    return '所有选择器显示 $count 种预设颜色';
  }

  @override
  String get colorPaletteSettingsDescription =>
      '最多可选择 20 种预设颜色。高饱和度方案会加入深色和亮色高饱和度颜色；开启开关时，黑、白、灰会自动追加在末尾。';

  @override
  String get colorPaletteIncludeNeutralColors => '包含黑、白、灰';

  @override
  String get colorPaletteIncludeNeutralColorsDescription =>
      '将黑色、白色和灰色追加到每套配色的末尾。';

  @override
  String get colorPaletteSchemeLabel => '配色方案';

  @override
  String get colorPaletteSchemeHighSaturation => '高饱和度';

  @override
  String get colorPaletteSchemeMacaron => '马卡龙';

  @override
  String get colorPaletteSchemeMorandi => '莫兰迪';

  @override
  String get colorPaletteSchemeEarth => '大地';

  @override
  String get colorPaletteSchemeDarkTech => '暗黑科技';

  @override
  String get colorPaletteSchemeMaldivesOcean => '马尔代夫海洋';

  @override
  String get colorPaletteSchemeForest => '森林';

  @override
  String get colorPaletteSchemeSunset => '日落';

  @override
  String get colorPaletteSchemeLavender => '薰衣草';

  @override
  String get colorPaletteSchemeNordic => '北欧';

  @override
  String get colorPaletteSchemeDesert => '沙漠';

  @override
  String get colorPaletteSchemeSakura => '樱花';

  @override
  String get colorPaletteSchemeGlacier => '冰川';

  @override
  String get colorPaletteCountLabel => '预设颜色数量';

  @override
  String colorPaletteSettingsCount(int count) {
    return '$count 种颜色';
  }

  @override
  String get landingPointsTitle => '降落点';

  @override
  String get landingPointsSubtitle => '管理已保存的降落目的地和默认目标。';

  @override
  String get landingPointsEmpty => '尚未保存降落点。可以添加当前位置，或在地图上选择位置。';

  @override
  String get landingPointAddCurrent => '添加当前位置';

  @override
  String get landingPointNoGpsFix => '需要有效的 GPS 定位才能保存当前位置。';

  @override
  String get landingPointAddTitle => '添加降落点';

  @override
  String get landingPointEditTitle => '编辑降落点';

  @override
  String get landingPointName => '名称';

  @override
  String get landingPointCoordinates => 'GPS 坐标';

  @override
  String get landingPointChangeLocation => '在地图上更改位置';

  @override
  String get landingPointAltitude => '海拔';

  @override
  String get landingPointNameRequired => '请输入降落点名称。';

  @override
  String get landingPointAltitudeInvalid => '请输入 -12,000 至 100,000 米之间的有效海拔。';

  @override
  String get landingPointCapturedAt => '定位时间';

  @override
  String get landingPointNotes => '备注';

  @override
  String get landingPointSave => '保存降落点';

  @override
  String get landingPointDefault => '默认';

  @override
  String get landingPointLast => '距离最近';

  @override
  String get landingPointActions => '降落点操作';

  @override
  String get landingPointClearDefault => '清除默认降落点';

  @override
  String get landingPointSetDefault => '设为默认降落点';

  @override
  String get landingPointDelete => '删除降落点';

  @override
  String get landingPointPickMapTitle => '在地图上选择位置';

  @override
  String get landingPointPickPrompt => '点击地图放置标记，然后应用所选位置。';

  @override
  String get landingPointApply => '应用';

  @override
  String get landingPointSaved => '降落点已保存';

  @override
  String get landingPointUpdated => '降落点已更新';

  @override
  String get landingPointUpdateFailed => '无法更新此降落点。';

  @override
  String get landingPointImportFromFlight => '从飞行记录导入降落位置';

  @override
  String get landingPointSelectFlight => '选择飞行记录';

  @override
  String get landingPointFlightNoLocation => '此记录没有可用的降落位置';

  @override
  String get landingPointsImport => '导入';

  @override
  String get landingPointsExport => '导出';

  @override
  String get landingPointsImportFile => '从文件导入';

  @override
  String get landingPointsExportFile => '导出到文件';

  @override
  String get landingPointsImportServer => '从 ParaBeacon Server 导入';

  @override
  String get landingPointsExportServer => '导出到 ParaBeacon Server';

  @override
  String get landingPointsImportingServer => '正在从 ParaBeacon Server 导入降落点…';

  @override
  String get landingPointsExportingServer => '正在上传降落点到 ParaBeacon Server…';

  @override
  String landingPointsExportedServer(int count) {
    return '已向 ParaBeacon Server 上传 $count 个降落点。';
  }

  @override
  String get landingPointsServerNoPoints => 'ParaBeacon Server 上没有已保存的降落点。';

  @override
  String landingPointsServerTransferFailed(String error) {
    return 'ParaBeacon Server 传输失败：$error';
  }

  @override
  String get landingPointsImportTitle => '导入降落点？';

  @override
  String get landingPointsImportConfirmation =>
      '将添加新降落点并保留现有降落点。同名时，请选择要保留的降落点。';

  @override
  String get landingPointsImportConflictPrompt => '请为每个同名降落点选择一个要保留的项目：';

  @override
  String get landingPointsImportSaved => '已保存的降落点';

  @override
  String get landingPointsImportFromFile => '导入的降落点';

  @override
  String get landingPointsImportLimit => '导入后将超过 100 个降落点的上限。请先删除部分已保存的降落点。';

  @override
  String get landingPointsImported => '降落点已导入。';

  @override
  String get landingPointsImportFailed => '无法导入这些降落点，请检查文件是否有效且兼容。';

  @override
  String get landingPointsExported => '降落点文件已准备好分享。';

  @override
  String get landingPointsExportFailed => '无法导出降落点。';

  @override
  String get mapTakeoffLabel => '起飞点';

  @override
  String get dataMonitorTitle => '数据监视器';

  @override
  String get dataMonitorMinimize => '最小化数据监视器';

  @override
  String get dataMonitorRestore => '还原数据监视器';

  @override
  String get dataMonitorResize => '调整数据监视器大小';

  @override
  String get dataMonitorLive => '实时';

  @override
  String get dataMonitorFix => '定位';

  @override
  String get dataMonitorYes => '是';

  @override
  String get dataMonitorNo => '否';

  @override
  String get dataMonitorVerticalSpeed => '升降速率';

  @override
  String get dataMonitorGroundSpeed => '地速';

  @override
  String get dataMonitorAltitude => '海拔';

  @override
  String get dataMonitorBaroAltitude => '气压高度';

  @override
  String get dataMonitorGpsAltitude => 'GPS 高度';

  @override
  String get dataMonitorLatitude => '纬度';

  @override
  String get dataMonitorLongitude => '经度';

  @override
  String get dataMonitorHeading => '航向';

  @override
  String get dataMonitorGpsAccuracy => 'GPS 精度';

  @override
  String get dataMonitorSatellites => '卫星数';

  @override
  String get dataMonitorWindSpeed => '风速';

  @override
  String get dataMonitorWindDirection => '风向';

  @override
  String get dataMonitorPressure => '气压';

  @override
  String get dataMonitorTemperature => '温度';

  @override
  String get dataMonitorBattery => '电量';

  @override
  String get dataMonitorHeartRate => '心率';

  @override
  String get dataMonitorTimestamp => '时间戳';

  @override
  String get dataMonitorDerived => '衍生数据';

  @override
  String get dataMonitorGlideRatio => '滑翔比';

  @override
  String get dataMonitorWindDir => '风向';

  @override
  String get dataMonitorBaroGpsDelta => '气压−GPS Δ';

  @override
  String get dataMonitorTotalEnergy => '总能量';

  @override
  String get flightsAddRandomDebug => '添加随机飞行（调试）';

  @override
  String get flightsImport => '导入飞行';

  @override
  String get flightsImportLibrary => '导入库（.pbflights.zip）';

  @override
  String get flightRecoveryTitle => '发现中断的飞行记录';

  @override
  String get flightRecoveryBody => '记录未正常落地结束，这段飞行还没有进入飞行记录。要恢复吗？';

  @override
  String get flightRecoveryRestore => '恢复';

  @override
  String get flightRecoveryDiscard => '丢弃';

  @override
  String get flightRecoveryFromServer => '从服务器找回';

  @override
  String flightRecoveryRestored(int count) {
    return '已恢复 $count 段中断的飞行。';
  }

  @override
  String get flightRecoveryDiscarded => '已丢弃中断的飞行记录。';

  @override
  String flightRecoveryMulti(int count) {
    return '$count 段中断的飞行';
  }

  @override
  String flightBatteryWarning(int level) {
    return '设备电量仅剩 $level%，请接入充电宝以继续记录。';
  }

  @override
  String get flightBatteryCriticalTitle => '电量极低';

  @override
  String flightBatteryCriticalBody(int level) {
    return '设备电量仅剩 $level%，已停止记录并保存本次飞行。';
  }

  @override
  String flightBatteryCriticalBackup(String path) {
    return '已写入安全备份：\n$path';
  }

  @override
  String get flightsImportParaBeaconServer => '从 ParaBeacon Server 同步';

  @override
  String get flightsImportingParaBeaconServer => '正在从 ParaBeacon Server 导入飞行…';

  @override
  String flightsImportParaBeaconServerResult(
    int added,
    int skipped,
    int failed,
  ) {
    return '已导入 $added · 已跳过 $skipped · 失败 $failed';
  }

  @override
  String get flightsSyncParaBeaconServer => '同步到 ParaBeacon Server';

  @override
  String get flightsSyncingParaBeaconServer => '正在与 ParaBeacon Server 同步飞行记录…';

  @override
  String flightsSyncParaBeaconServerResult(
    int uploaded,
    int upToDate,
    int removed,
  ) {
    return '已上传 $uploaded 条新记录 · $upToDate 条已在服务器上 · 删除 $removed 条服务器多余记录。';
  }

  @override
  String get flightsSyncConfirmTitle => '同步飞行记录到 ParaBeacon Server？';

  @override
  String get flightsSyncConfirmMessage =>
      '只上传服务器上还没有的飞行记录，已同步的记录不会重复上传；此设备上已不存在的服务器记录会被删除。';

  @override
  String get flightsSyncConfirmAction => '立即同步';

  @override
  String get paraBeaconSyncStatusNotSynced => '未同步';

  @override
  String get paraBeaconSyncStatusUnknown => '未知';

  @override
  String get paraBeaconSyncStatusSyncing => '同步中';

  @override
  String get paraBeaconSyncStatusSynced => '已同步';

  @override
  String get paraBeaconSyncStatusFailed => '同步失败';

  @override
  String flightsParaBeaconServerFailed(String error) {
    return 'ParaBeacon Server 传输失败：$error';
  }

  @override
  String get flightsParaBeaconServerSignInRequired =>
      '登录 ParaBeacon 账户后才能同步飞行记录。';

  @override
  String get flightsImportXcTrack => '导入 XCTrack 飞行（.igc）';

  @override
  String get flightsImportFileUnreadable => '无法读取所选文件。';

  @override
  String get flightsExportDestinationTitle => '请选择导出方式';

  @override
  String get flightsExportDestinationDownloads => '保存到下载目录';

  @override
  String get flightsExportDestinationShare => '直接分享';

  @override
  String get flightsExportSavedToDownloads => '已保存到 Downloads/ParaBeacon。';

  @override
  String get flightsImportXcTrackPickMode => '你想如何选择航迹文件？';

  @override
  String get flightsImportModeFolder => '选择文件夹';

  @override
  String get flightsImportModeFolderNote => '导入文件夹内的所有 .igc——没有数量限制';

  @override
  String get flightsImportModeFiles => '选择文件';

  @override
  String get flightsImportModeFilesNote => '逐个选择 .igc 文件（最多 100 个）';

  @override
  String get flightsImportXcTrackNote =>
      'XCTrack 的航迹文件存放在：\n/storage/emulated/0/Android/data/org.xcontest.XCTrack/files/Tracklogs\n\n多数手机无法直接打开该目录。请先将其（或其中的 .igc 文件）复制到 Download 目录，再从那里导入。';

  @override
  String get flightsImportingXcTrack => '正在导入 XCTrack 飞行…';

  @override
  String get flightsImportNoIgc => '该文件夹中未找到 .igc 文件。';

  @override
  String get flightsExportLibrary => '导出飞行记录';

  @override
  String get flightsExportToFile => '导出为文件';

  @override
  String get flightsSelectRecords => '选择要导出的飞行';

  @override
  String get flightsExportSelected => '导出所选飞行记录';

  @override
  String get flightsClearAll => '全部清除';

  @override
  String get flightsPlaceNameSettings => '地名查询设置';

  @override
  String get flightsNoneRecorded => '尚无飞行记录';

  @override
  String get flightsStartToRecord => '开始一次飞行以记录航迹。';

  @override
  String get flightsLoading => '正在加载飞行记录…';

  @override
  String flightsListSubtitle(String duration, String km, int points) {
    return '$duration · $km km · $points 点';
  }

  @override
  String get flightsReplay => '回放';

  @override
  String get flightsNoPointsToReplay => '没有可回放的航迹点';

  @override
  String get flights3dReplay => '3D 回放';

  @override
  String get flightsShareCardSaved => '分享卡片已保存到相册';

  @override
  String get flightsShareCardSharedFile => '已保存为文件并打开分享面板';

  @override
  String flightsShareCardFailed(String error) {
    return '分享卡片失败：$error';
  }

  @override
  String get flightsSetAmapKeyFirst => '请先在地名设置中填入高德 Key。';

  @override
  String get flightsNoPointsToLocate => '此飞行没有可定位的航迹点。';

  @override
  String get flightsLookingUpSites => '正在查询地名……';

  @override
  String get flightsNoPlaceNames => '未找到这些坐标对应的地名。';

  @override
  String get flightsSiteNamesUpdated => '地名已更新。';

  @override
  String get flightsSiteNamesKept => '已保留现有地名。';

  @override
  String flightsLookupFailed(String error) {
    return '查询失败：$error';
  }

  @override
  String get placeNameLookup => '地名查询';

  @override
  String get placeNameLookupDescription =>
      '使用高德（AutoNavi）Web 服务将起飞/降落坐标反向地理编码为地名。请求仅发送到 restapi.amap.com。';

  @override
  String get placeNameAmapKeyLabel => '高德 Web 服务 Key';

  @override
  String get placeNameAutoLookup => '每次飞行后自动查询';

  @override
  String get placeNameSettingsSaved => '地名设置已保存。';

  @override
  String flightsExportFailed(String label, String error) {
    return '$label 导出失败：$error';
  }

  @override
  String flightsLibraryExportFailed(String error) {
    return '库导出失败：$error';
  }

  @override
  String get flightsLibraryExportSaved => '飞行数据包已保存到设备。';

  @override
  String get flightsExportDoneTitle => '导出完成';

  @override
  String get flightsExportDoneSaved => '飞行数据包已保存到设备。';

  @override
  String get flightsExportDoneShared => '飞行数据包已准备好分享。';

  @override
  String get flightsExportDetailFlights => '飞行数量';

  @override
  String get flightsExportDetailFileName => '文件';

  @override
  String get flightsExportDetailSize => '大小';

  @override
  String get flightsExportDetailLocation => '位置';

  @override
  String flightsImportResult(int added, int skipped) {
    return '已导入 $added · 跳过 $skipped';
  }

  @override
  String flightsImportResultFailed(int added, int skipped, int failed) {
    return '已导入 $added · 跳过 $skipped · 失败 $failed';
  }

  @override
  String flightsImportFailed(String error) {
    return '导入失败：$error';
  }

  @override
  String get flightDetailsTitle => '飞行详情';

  @override
  String get flightDetailDeleteSamples => '删除采样数据';

  @override
  String get flightDetailTrimLog => '裁剪航迹';

  @override
  String get flightDetailTrimDescription => '选择要保留的首尾采样点。至少保留两个点；移除的采样点无法恢复。';

  @override
  String flightDetailTrimFrom(String time) {
    return '保留起始时间：$time';
  }

  @override
  String flightDetailTrimThrough(String time) {
    return '保留结束时间：$time';
  }

  @override
  String flightDetailTrimCounts(int kept, int removed) {
    return '保留 $kept 个采样点 · 移除 $removed 个';
  }

  @override
  String get flightDetailTrimApply => '裁剪';

  @override
  String get flightDetailTrimApplied => '航迹已裁剪。';

  @override
  String get replayTrimUnavailable => '航迹已更改或不可用，请关闭并重新打开回放后再裁剪。';

  @override
  String get flightDetailFlight => '飞行概况';

  @override
  String get flightDetailRoute => '航线';

  @override
  String get flightDetailAltitude => '海拔';

  @override
  String get flightDetailRouteMetrics => '航线数据';

  @override
  String get flightDetailSpeedGlide => '速度与滑翔';

  @override
  String get flightDetailClimbAltitude => '爬升与海拔';

  @override
  String get flightDetailTimeBreakdown => '时间统计';

  @override
  String get flightDetailStart => '开始';

  @override
  String get flightDetailEnd => '结束';

  @override
  String get flightDetailDuration => '时长';

  @override
  String get flightDetailDistance => '距离';

  @override
  String get flightDetailMaxAltitude => '最高海拔';

  @override
  String get flightDetailMinAltitude => '最低海拔';

  @override
  String get flightDetailGpsAltitude => '使用 GPS 海拔';

  @override
  String get flightDetailGpsAltitudeHint => '用 GPS 定位海拔代替气压海拔显示本次飞行';

  @override
  String get flightDetailMaxClimb => '最大爬升';

  @override
  String get flightDetailMaxSink => '最大下沉';

  @override
  String get flightDetailSamples => '采样点';

  @override
  String get flightDetailTakeoff => '起飞';

  @override
  String get flightDetailTakeoffAltitude => '起飞海拔';

  @override
  String get flightDetailLanding => '降落';

  @override
  String get flightDetailLandingAltitude => '降落海拔';

  @override
  String get flightDetailPilot => '飞行员';

  @override
  String get flightDetailEditNames => '编辑名称';

  @override
  String get flightNamesDialogTitle => '编辑飞行名称';

  @override
  String get flightNamesFillFromSources => '从账户和降落点填充';

  @override
  String get flightNamesFillNothingFound => '没有找到此飞行的账户名称或附近的降落点。';

  @override
  String get flightDetailTakeoffSite => '起飞地点';

  @override
  String get flightDetailLandingSite => '降落地点';

  @override
  String get flightDetailShowOnMap => '在地图中显示';

  @override
  String get flightDetailPerformance => '性能';

  @override
  String get flightDetailStraightDistance => '直线距离';

  @override
  String get flightDetailXcDistance => '越野距离';

  @override
  String get flightDetailFaiTriangle => 'FAI 三角';

  @override
  String get flightDetailFaiClosed => '闭合';

  @override
  String get flightDetailFlatTriangle => '平面三角';

  @override
  String get flightDetailThreeTurnpoints => '3 转折点距离';

  @override
  String get flightDetailClosing => '闭合距离';

  @override
  String get flightDetailMaxAltGain => '最大爬升高度';

  @override
  String get flightDetailElevationDrop => '海拔落差';

  @override
  String get flightDetailMaxFromStart => '距起点最远';

  @override
  String get flightDetailAvgGroundSpeed => '平均地速';

  @override
  String get flightDetailAvgCruiseSpeed => '平均巡航速度';

  @override
  String get flightDetailMaxSpeed => '最大速度';

  @override
  String get flightDetailAvgClimb => '平均爬升';

  @override
  String get flightDetailAvgSink => '平均下沉';

  @override
  String get flightDetailAvgGlideRatio => '平均滑翔比';

  @override
  String get flightDetailTrackEfficiency => '航迹效率';

  @override
  String get flightDetailThermals => '热气流';

  @override
  String get flightDetailAltGained => '累计爬升';

  @override
  String get flightDetailAltLost => '累计下降';

  @override
  String get flightDetailClimbTime => '爬升时间';

  @override
  String get flightDetailGlideTime => '滑翔时间';

  @override
  String get flightDetailSinkTime => '下沉时间';

  @override
  String get flightDetailMovingTime => '移动时间';

  @override
  String get flightDetailExport => '导出';

  @override
  String get flightDetailSiteNames => '地名';

  @override
  String get flightDetailRouteXcScoring => '航线与 XC 算分';

  @override
  String get flightDetailXcScoreOptimal => 'XContest 得分（最优）';

  @override
  String flightDetailBestScore(String points) {
    return '最优：$points 分';
  }

  @override
  String flightDetailRouteValue(String route) {
    return '路线：$route';
  }

  @override
  String get flightDetailRouteThreeTurnpoint => '3 转折点自由航线';

  @override
  String get flightDetailRouteFlatTriangle => '扁平三角航线';

  @override
  String get flightDetailRouteFaiTriangle => 'FAI 三角航线';

  @override
  String flightDetailScoreEquation(String distance, String multiplier) {
    return '$distance km × $multiplier×';
  }

  @override
  String flightDetailTrackSubtitle(String distance) {
    return '（全段 $distance km）';
  }

  @override
  String get flightDetailLegsPrefix => '航段';

  @override
  String get flightDetailTriangleLegsPrefix => '三边';

  @override
  String flightDetailMinLegBelow(String ratio, String threshold) {
    return '最短边 $ratio% < $threshold%';
  }

  @override
  String flightDetailMinLegOk(String ratio, String threshold) {
    return '最短边 $ratio% ≥ $threshold%';
  }

  @override
  String flightDetailClosingGapOver(String ratio, String threshold) {
    return '缺口 $ratio% > $threshold%';
  }

  @override
  String flightDetailClosingGapOk(String ratio, String threshold) {
    return '缺口 $ratio% ≤ $threshold%';
  }

  @override
  String flightDetailClosingValue(String distance) {
    return '闭合缺口 $distance';
  }

  @override
  String flightDetailTrackEfficiencyValue(String percent, String exact) {
    return '$percent%（$exact%）';
  }

  @override
  String get flightDetailRouteMetricsUnavailable => '本次飞行暂无航线数据。';

  @override
  String get flightExportShareCard => '分享卡片';

  @override
  String get flightDetailServerUpload => '上传到 ParaBeacon Server';

  @override
  String get flightDetailServerUploading => '上传中…';

  @override
  String get flightDetailServerUploaded => '已在 ParaBeacon Server';

  @override
  String get flightDetailServerUploadDone => '已将该飞行记录上传到 ParaBeacon Server。';

  @override
  String get flightDetailServerUploadUnsupported =>
      '此 ParaBeacon Server 不支持单条飞行上传。';

  @override
  String get flightShareCardNoTrack => '无航迹';

  @override
  String get flightShareCardNoAltitude => '无海拔数据';

  @override
  String shareCardPilotLine(String details) {
    return '飞行员：$details';
  }

  @override
  String shareCardMaxMinAlt(String max, String min) {
    return '最高 $max · 最低 $min';
  }

  @override
  String get shareCardRouteClosing => '航线与闭合指标';

  @override
  String get shareCardThreeTurnpointLegs => '3 转折点航段';

  @override
  String shareCardSegments(int count) {
    return '$count 段';
  }

  @override
  String shareCardMaxFromStartEff(String distance, String percent) {
    return '离起点最远：$distance · 效率：$percent';
  }

  @override
  String get shareCardSpeedGlideClimb => '速度、滑翔与爬升';

  @override
  String get shareCardAvgGround => '平均地速';

  @override
  String get shareCardAvgCruise => '平均巡航';

  @override
  String get shareCardAvgGlide => '平均滑翔比';

  @override
  String get shareCardMaxClimbSink => '最大升降率';

  @override
  String get shareCardClimb => '爬升';

  @override
  String get shareCardGlide => '滑翔';

  @override
  String get shareCardSink => '下沉';

  @override
  String get shareCardFlightSummary => '飞行概要';

  @override
  String flightShareCardFooter(int points) {
    return '由 ParaBeacon 记录 · $points 个采样点';
  }

  @override
  String get flightReportTitle => 'ParaBeacon 飞行报告';

  @override
  String get flightReportDate => '日期';

  @override
  String get flightReportTrackMap => '航迹';

  @override
  String get flightReportAltitudeProfile => '海拔曲线';

  @override
  String get flightReportSummary => '摘要';

  @override
  String get flightReportDistanceAltitude => '距离与海拔';

  @override
  String get flightReportGeneratedBy => '由 ParaBeacon 生成';

  @override
  String flightReportPage(int current, int total) {
    return '第 $current / $total 页';
  }

  @override
  String get flightsStatistics => '统计';

  @override
  String get flightsStatisticsAll => '统计（全部飞行）';

  @override
  String get flightsStatisticsSelected => '统计（所选飞行）';

  @override
  String get statsTitle => '飞行统计';

  @override
  String statsScopeAll(int count) {
    return '全部飞行 · $count';
  }

  @override
  String statsScopeSelected(int count) {
    return '已选 · $count';
  }

  @override
  String get statsNoData => '没有可统计的飞行';

  @override
  String get statsNoDataHint => '记录或选择飞行后即可查看统计数据。';

  @override
  String get statsPrioritySummary => '优先显示摘要';

  @override
  String get statsPriorityDetailed => '详细统计';

  @override
  String statsComputingDetailed(int completed, int total) {
    return '正在计算详细统计 · $completed / $total 次飞行';
  }

  @override
  String get statsNoDetailedTracks => '没有可用的已记录航迹详情。';

  @override
  String get statsCalculationFailed => '无法计算详细统计，摘要数据仍可查看。';

  @override
  String get statsNotEnoughData => '数据不足';

  @override
  String statsRecordOn(String date) {
    return '于 $date';
  }

  @override
  String statsFlightsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 次飞行',
      zero: '无飞行',
    );
    return '$_temp0';
  }

  @override
  String get statsSectionOverview => '概览';

  @override
  String get statsSectionRecords => '个人纪录';

  @override
  String get statsSectionAverages => '平均值';

  @override
  String get statsSectionTotals => '累计';

  @override
  String get statsSectionByYear => '按年份统计';

  @override
  String get statsSectionByMonth => '季节分布（按月）';

  @override
  String get statsSectionByAircraft => '按翼伞 / 飞行器';

  @override
  String get statsUnknownType => '未知类型';

  @override
  String get statsSectionBySite => '按起飞地点';

  @override
  String get statsFlights => '飞行次数';

  @override
  String get statsTotalAirtime => '总飞行时间';

  @override
  String get statsTotalDistance => '总距离';

  @override
  String get statsTotalXcDistance => '总越野距离';

  @override
  String get statsDateRange => '日期范围';

  @override
  String get statsActiveDays => '飞行天数';

  @override
  String get statsFlightsPerDay => '每飞行日次数';

  @override
  String get statsFirstFlight => '首次飞行';

  @override
  String get statsLastFlight => '最近飞行';

  @override
  String get statsSampledFlights => '含航迹数据的飞行';

  @override
  String get statsLongestFlight => '最长飞行时间';

  @override
  String get statsLongestDistance => '最长航迹距离';

  @override
  String get statsLongestXc => '最长直线距离';

  @override
  String get statsMaxDistanceFromStart => '距起点最远';

  @override
  String get statsHighestAltitude => '最高海拔';

  @override
  String get statsLowestAltitude => '最低海拔';

  @override
  String get statsMaxClimb => '最强爬升';

  @override
  String get statsMaxSink => '最强下沉';

  @override
  String get statsMaxSpeed => '最高速度';

  @override
  String get statsBestGlide => '最佳滑翔比';

  @override
  String get statsBestFaiTriangle => '最佳 FAI 三角';

  @override
  String get statsAvgDuration => '平均飞行时间';

  @override
  String get statsAvgDistance => '平均航迹距离';

  @override
  String get statsAvgXcDistance => '平均直线距离';

  @override
  String get statsAvgMaxAltitude => '平均最高海拔';

  @override
  String get statsAvgSpeed => '平均地速';

  @override
  String get statsAvgGlide => '平均滑翔比';

  @override
  String get statsTotalAltGained => '累计爬升高度';

  @override
  String get statsTotalAltLost => '累计下降高度';

  @override
  String get statsTotalThermals => '热气流爬升次数';

  @override
  String get statsTotalMovingTime => '总移动时间';

  @override
  String get statsTotalSamples => '航迹点数';

  @override
  String get flightsDeleteSamplesTitle => '删除采样数据？';

  @override
  String get flightsDeleteSamplesMessage =>
      '这将删除此飞行的逐点航迹数据（位置/海拔/升降）。飞行及其摘要仍保留在记录中，但将无法再回放。此操作无法撤销。';

  @override
  String get flightsClearAllTitle => '清除所有飞行？';

  @override
  String get flightsClearAllMessage => '这将移除所有已记录的飞行。';

  @override
  String get flightsDeleteTitle => '删除飞行记录？';

  @override
  String get flightsDeleteMessage => '此飞行记录将被永久删除，此操作无法撤销。';

  @override
  String flightsDeleteSelectedTitle(int count) {
    return '删除选中的 $count 条飞行记录？';
  }

  @override
  String get flightsDeleteSelectedMessage => '选中的飞行记录将被永久删除，此操作无法撤销。';

  @override
  String get flightsMerge => '合并飞行记录';

  @override
  String flightsMergeTitle(int count) {
    return '合并 $count 条飞行记录？';
  }

  @override
  String flightsMergeMessage(String start, String end) {
    return '选中的飞行记录将合并为一条飞行记录（$start 至 $end）。飞行记录之间的时间将保留为数据缺失时段，并在回放和 3D 回放中标出。原飞行记录将被替换，此操作无法撤销。';
  }

  @override
  String get flightsMergeConfirm => '合并';

  @override
  String get flightsMergeDone => '已合并为一条飞行记录。';

  @override
  String get flightsMergeNotPossibleTitle => '无法合并这些飞行记录';

  @override
  String flightsMergeConditions(int minutes, String km) {
    return '合并条件：飞行记录需前后相连，从降落到下一次起飞不超过 $minutes 分钟、距离不超过 $km 公里，且使用同一翼型、同一飞行员。';
  }

  @override
  String get flightsMergeIssueTooFew => '请至少选择 2 条飞行记录进行合并。';

  @override
  String flightsMergeIssueRecording(String flight) {
    return '飞行记录 $flight 仍在记录中。';
  }

  @override
  String flightsMergeIssueNotInLog(String flight) {
    return '飞行记录 $flight 已被删除。';
  }

  @override
  String flightsMergeIssueNoSamples(String flight) {
    return '飞行记录 $flight 没有 GPS 轨迹数据。';
  }

  @override
  String flightsMergeIssueNoFix(String flight) {
    return '飞行记录 $flight 没有有效的 GPS 定位。';
  }

  @override
  String flightsMergeIssueOverlap(
    String first,
    String second,
    String duration,
  ) {
    return '$first → $second：两条飞行记录时间重叠 $duration。';
  }

  @override
  String flightsMergeIssueGap(
    String first,
    String second,
    String duration,
    String max,
  ) {
    return '$first → $second：降落到下一次起飞间隔 $duration（上限 $max）。';
  }

  @override
  String flightsMergeIssueDistance(
    String first,
    String second,
    String distance,
    String max,
  ) {
    return '$first → $second：降落点距离下一次起飞点 $distance 公里（上限 $max 公里）。';
  }

  @override
  String flightsMergeIssueAircraft(
    String first,
    String second,
    String previous,
    String next,
  ) {
    return '$first → $second：翼型不同（$previous / $next）。';
  }

  @override
  String flightsMergeIssuePilot(
    String first,
    String second,
    String previous,
    String next,
  ) {
    return '$first → $second：飞行员不同（$previous / $next）。';
  }

  @override
  String replayDataGapBanner(String start, String end, String duration) {
    return '无数据 $start – $end（$duration）';
  }

  @override
  String replayDataGapSummary(int count, String total) {
    return '$count 段数据缺失 · $total';
  }

  @override
  String get replayDataGapNoData => '无数据';

  @override
  String get replayTitle => '回放';

  @override
  String get replayDualView => '双视图（3D + 2D）';

  @override
  String get replayBasicData => '基本飞行数据';

  @override
  String get replayColorBy => '着色依据';

  @override
  String get replayColorVario => '着色：升降';

  @override
  String get replayColorSpeed => '着色：速度';

  @override
  String get replayColorAltitude => '着色：海拔';

  @override
  String get replayNoPointsMessage => '此飞行没有可回放的航迹点。';

  @override
  String get replayRestart => '重新开始';

  @override
  String get replayPause => '暂停';

  @override
  String get replayPlay => '播放';

  @override
  String get replayVarioSoundOn => '升降音开';

  @override
  String get replayVarioSoundOff => '升降音关';

  @override
  String replayReadout(String heading, String altitude, String vario) {
    return '航向 $heading°  ·  海拔 ${altitude}m  ·  $vario m/s';
  }

  @override
  String get replay3dTitle => '3D 回放';

  @override
  String get replay3dMapSource => '3D 回放地图源';

  @override
  String get replay3dResetView => '重置视角';

  @override
  String get replay3dFollowCursor => '保持当前位置居中';

  @override
  String get replay3dStatAlt => '海拔';

  @override
  String get replay3dStatSpd => '速度';

  @override
  String get replay3dStatVario => '升降';

  @override
  String get altimeterQnhSettings => '高度计/QNH 设置';

  @override
  String altimeterQnhSettingsSubtitle(Object qnh) {
    return 'QNH $qnh hPa';
  }

  @override
  String get altimeterQnhCurrent => '当前读数';

  @override
  String get altimeterQnhCalibration => 'QNH 校准';

  @override
  String get altimeterQnhManual => '手动设置 QNH';

  @override
  String get altimeterQnhManualDescription => '直接设置海平面基准气压';

  @override
  String get altimeterQnhManualTitle => '手动调整 QNH';

  @override
  String get altimeterQnhManualLabel => 'QNH 气压';

  @override
  String get altimeterQnhManualInvalid => '请输入 870 至 1085 hPa 之间的 QNH';

  @override
  String get altimeterQnhRange => '手动设置范围：870–1085 hPa';

  @override
  String get altimeterQnhReset => '重置为标准 QNH';

  @override
  String get altimeterQnhSensorUnavailable => '未检测到气压计';

  @override
  String get altimeterQnhSensorDisabled => '设备气压计已关闭';

  @override
  String get altimeterQnhNoReading => '暂无读数';

  @override
  String get altimeterQnhSourceLabel => '气压来源';

  @override
  String get altimeterQnhSourceInternal => '设备气压计';

  @override
  String get altimeterQnhSourceBluetooth => '蓝牙传感器';

  @override
  String get altimeterQnhSourceLive => '正在读取实时气压';

  @override
  String get altimeterQnhSourceBluetoothLive => '正在从蓝牙传感器读取气压';

  @override
  String get altimeterQnhSourceWaiting => '正在等待传感器气压数据…';

  @override
  String get altimeterQnhUseDeviceBarometer => '使用设备气压计';

  @override
  String get altimeterQnhUseDeviceBarometerDescription => '关闭后，气压数据来自已连接的蓝牙传感器';

  @override
  String get altimeterQnhFetchOnline => '获取在线 QNH';

  @override
  String get altimeterQnhFetching => '正在获取 QNH…';

  @override
  String get altimeterQnhAutoCalibrate => '自动校准';

  @override
  String get altimeterQnhAutoCalibrateDescription =>
      '自动使用最近气象站的 QNH（每小时刷新，离线时每 2 分钟重试）';

  @override
  String get altimeterQnhNeverSynced => '尚未同步';

  @override
  String altimeterQnhLastSync(Object time) {
    return '上次同步 $time';
  }

  @override
  String get altimeterQnhFetchFailedNetwork => 'QNH 获取失败——请检查网络连接';

  @override
  String get altimeterQnhFetchFailedNoFix => '无 GPS 定位——无法查找最近气象站';

  @override
  String get altimeterQnhFetchFailedBadResponse => 'QNH 服务返回了不可用的数值';

  @override
  String get altimeterQnhFetchFailedNoStation => '该位置附近没有可用的 QNH 气象站';

  @override
  String get altimeterQnhFetchedHint => '已获取——点击“应用”后生效';

  @override
  String altimeterQnhPendingInFlight(Object qnh) {
    return '已获取 $qnh hPa——飞行中变化过大，暂未应用';
  }

  @override
  String altimeterQnhApplied(Object qnh, Object station) {
    return '已应用 $station 的 $qnh hPa';
  }

  @override
  String get altimeterQnhApply => '应用';

  @override
  String get sensorTitle => '传感器';

  @override
  String get sensorOptions => '选项';

  @override
  String get sensorEnableBluetooth => '启用蓝牙传感器';

  @override
  String get sensorEnableBluetoothSubtitle => '扫描并连接外部传感器';

  @override
  String get sensorPreferInternal => '优先使用内置传感器';

  @override
  String get sensorPreferInternalSubtitle =>
      '启用后可使用本设备的内置气压计。iOS 可能请求运动权限；不会读取健康数据。';

  @override
  String get sensorNoInternalBarometer => '本设备未检测到内置气压计';

  @override
  String get sensorInternalSection => '内置传感器';

  @override
  String get sensorStatus => '状态';

  @override
  String get sensorBarometerNotDetected => '未检测到气压计';

  @override
  String get sensorBarometerConnected => '气压计已连接';

  @override
  String get sensorBarometerNotPreferred => '已检测到气压计（未优先使用）';

  @override
  String get sensorConnection => '连接';

  @override
  String sensorBluetoothState(String state) {
    return '蓝牙：$state';
  }

  @override
  String get sensorLiveDataFields => '实时数据字段';

  @override
  String get sensorNearbyDevices => '附近设备';

  @override
  String get sensorFieldAltitude => '海拔';

  @override
  String get sensorFieldVerticalSpeed => '升降速度';

  @override
  String get sensorFieldPressure => '气压';

  @override
  String get sensorFieldTemperature => '温度';

  @override
  String get sensorFieldHeartRate => '心率';

  @override
  String get sensorFieldBattery => '电量';

  @override
  String get sensorFieldQnh => 'QNH（基准气压）';

  @override
  String get sensorCalibrate => '校准';

  @override
  String get sensorCalibrationReset => '重置';

  @override
  String get sensorCalibrationStandard => '标准基准（1013.25 hPa）';

  @override
  String get sensorCalibrationCalibrated => '已按已知海拔校准';

  @override
  String get sensorCalibrateTitle => '校准海拔';

  @override
  String get sensorCalibrateDescription => '输入海平面气压（QNH）或当前海拔，另一项会根据当前气压实时换算。';

  @override
  String sensorCalibrateLivePressure(String pressure) {
    return '当前气压 $pressure hPa';
  }

  @override
  String get sensorCalibrateAltitudeLabel => '当前海拔';

  @override
  String get sensorCalibrateInvalid => '请输入有效的海拔';

  @override
  String get sensorCalibrateFailed => '校准失败——没有气压读数或数值超出范围';

  @override
  String get sensorExtCalibrationSection => '外接传感器海拔';

  @override
  String get sensorExtCalibrationCurrent => '校准后海拔';

  @override
  String get sensorFieldAltitudeOffset => '海拔偏移';

  @override
  String get sensorExtCalibrationNone => '未应用偏移（传感器原始海拔）';

  @override
  String get sensorExtCalibrationApplied => '已按已知海拔校准';

  @override
  String get sensorNoDeviceSelected => '未选择设备';

  @override
  String get sensorDevice => '设备';

  @override
  String get sensorConnected => '已连接';

  @override
  String get sensorConnecting => '连接中…';

  @override
  String get sensorDisconnected => '已断开';

  @override
  String get sensorConnect => '连接';

  @override
  String get sensorDisconnect => '断开连接';

  @override
  String get sensorForget => '忘记设备';

  @override
  String get sensorScan => '扫描';

  @override
  String get sensorStop => '停止';

  @override
  String get sensorDevices => '设备';

  @override
  String get sensorTapScan => '点击扫描';

  @override
  String get sensorEnableFirst => '请先启用';

  @override
  String get sensorUnknownDevice => '（未知）';

  @override
  String sensorRssiDbm(int rssi) {
    return '$rssi dBm';
  }

  @override
  String get sensorUnsupported => '蓝牙传感器仅在 iOS 和 Android 上可用。';

  @override
  String get altitudeAnnouncementTitle => '语音播报';

  @override
  String get altitudeAnnouncementSubtitle => '安全状态、导航航线、定时提醒与消息播报';

  @override
  String get altitudeAnnouncementDescription => '选择需要语音播报的飞行事件，每条播报内容均可自定义并预览。';

  @override
  String get altitudeAnnouncementVoiceEnabled => '语音播报';

  @override
  String get altitudeAnnouncementVoiceEnabledDescription => '开启或关闭所有自动语音播报。';

  @override
  String get bleSensorAnnouncementEnabled => '蓝牙传感器连接播报';

  @override
  String get bleSensorAnnouncementEnabledDescription => '蓝牙传感器连接或断开时进行语音播报。';

  @override
  String get bleSensorAnnouncementTextDescription => '自定义当前所选语言的播报内容。';

  @override
  String get altitudeAnnouncementSectionVoice => '语音';

  @override
  String get altitudeAnnouncementSectionEvent => '事件';

  @override
  String get altitudeAnnouncementSectionGlide => '滑翔死区';

  @override
  String get altitudeAnnouncementSectionRecord => '最高高度';

  @override
  String get altitudeAnnouncementSectionCustomRules => '数据条件播报';

  @override
  String get altitudeAnnouncementCustomRulesDescription =>
      '飞行期间，当实时数据超过阈值或进入设定范围时播报自定义内容。每条规则都可单独设置重复间隔。';

  @override
  String get altitudeAnnouncementCustomRuleAdd => '添加条件';

  @override
  String get altitudeAnnouncementCustomRuleLimit => '最多可设置 20 条条件。';

  @override
  String get altitudeAnnouncementCustomRuleEmpty => '尚未添加自定义条件。';

  @override
  String get altitudeAnnouncementCustomRuleTitle => '播报条件';

  @override
  String get altitudeAnnouncementCustomMetric => '数据值';

  @override
  String get altitudeAnnouncementCustomCondition => '判断方式';

  @override
  String get altitudeAnnouncementConditionGreater => '大于 (>)';

  @override
  String get altitudeAnnouncementConditionLess => '小于 (<)';

  @override
  String get altitudeAnnouncementConditionRange => '处于范围内';

  @override
  String get altitudeAnnouncementCustomThreshold => '阈值';

  @override
  String get altitudeAnnouncementCustomLower => '最小值';

  @override
  String get altitudeAnnouncementCustomUpper => '最大值';

  @override
  String get altitudeAnnouncementCustomRepeat => '条件持续满足时重复播报';

  @override
  String altitudeAnnouncementCustomRepeatInterval(String seconds) {
    return '每 $seconds 秒重复播报';
  }

  @override
  String get altitudeAnnouncementCustomContent => '播报内容模板';

  @override
  String get altitudeAnnouncementCustomContentRequired => '请输入要播报的文字。';

  @override
  String get altitudeAnnouncementCustomTemplateDescription =>
      '编写播报内容并点击下方占位符插入实时飞行数据。预览使用示例数值。';

  @override
  String get altitudeAnnouncementCustomDelete => '删除条件';

  @override
  String get altitudeAnnouncementMetricAltitude => '海拔';

  @override
  String get altitudeAnnouncementMetricVerticalSpeed => '升降速度';

  @override
  String get altitudeAnnouncementMetricGroundSpeed => '地速';

  @override
  String get altitudeAnnouncementMetricWindSpeed => '风速';

  @override
  String get altitudeAnnouncementMetricTemperature => '温度';

  @override
  String get altitudeAnnouncementMetricPressure => '气压';

  @override
  String get altitudeAnnouncementMetricBattery => '传感器电量';

  @override
  String get altitudeAnnouncementMetricHeartRate => '心率';

  @override
  String get altitudeAnnouncementMetricHeading => '航向';

  @override
  String get altitudeAnnouncementTakeoffLandingEnabled => '起飞/降落播报';

  @override
  String get altitudeAnnouncementTakeoffLandingDescription =>
      '先播放一声“叮”提示音，再在飞行开始或结束时播报。开启自动起降检测后，如果再次起飞合并了上一条飞行记录，则改为播报“继续飞行”。';

  @override
  String get altitudeAnnouncementAutoDetectOff => '自动起降检测已关闭，不会播报“继续飞行”。';

  @override
  String get altitudeAnnouncementEventTakeoff => '起飞';

  @override
  String get altitudeAnnouncementEventContinueFlight => '继续飞行';

  @override
  String get altitudeAnnouncementEventLanding => '降落';

  @override
  String get altitudeAnnouncementEventGlide => '死区';

  @override
  String get altitudeAnnouncementEventAltitudeRecord => '新的最高高度';

  @override
  String get altitudeAnnouncementGlideEnabled => '死区播报';

  @override
  String get altitudeAnnouncementGlideDescription =>
      '垂直速度处于死区时升降音保持静音。飞行中垂直速度在死区内停留设定的延时后播报，之后只要仍在死区内，最多按设定的间隔播报一次，反复进出死区也不会额外播报。';

  @override
  String altitudeAnnouncementGlideRange(String minimum, String maximum) {
    return '死区范围：$minimum 至 $maximum m/s';
  }

  @override
  String get altitudeAnnouncementGlideUseVarioThresholds => '使用升降音阈值';

  @override
  String altitudeAnnouncementGlideVarioThresholds(String sink, String lift) {
    return '升降音静音区间：下降 $sink 至上升 $lift m/s';
  }

  @override
  String altitudeAnnouncementGlideDelay(String seconds) {
    return '进入死区 $seconds 秒后播报';
  }

  @override
  String altitudeAnnouncementGlideRepeat(String seconds) {
    return '最多每 $seconds 秒播报一次';
  }

  @override
  String get altitudeAnnouncementRecordEnabled => '新的最高高度播报';

  @override
  String get altitudeAnnouncementRecordDescription =>
      '飞行中高度超过此前记录的最高高度时立即播报。连续刷新最高高度时，两次播报之间至少间隔下方设定的时间。';

  @override
  String altitudeAnnouncementRecordInterval(String seconds) {
    return '两次播报最小间隔：$seconds 秒';
  }

  @override
  String get altitudeAnnouncementRecordScopeFlight => '本次飞行';

  @override
  String get altitudeAnnouncementRecordScopeAll => '全部飞行记录';

  @override
  String get altitudeAnnouncementCustomize => '自定义内容';

  @override
  String get altitudeAnnouncementPlaceholderAgl => '离地高度';

  @override
  String get altitudeAnnouncementPlaceholderTakeoffHeight => '相对起飞点高度';

  @override
  String get altitudeAnnouncementPlaceholderMaxAltitude => '最高高度';

  @override
  String get altitudeAnnouncementPlaceholderGlideRatio => '滑翔比';

  @override
  String get altitudeAnnouncementPlaceholderWindSpeed => '风速';

  @override
  String get altitudeAnnouncementPlaceholderFlightTime => '飞行时间';

  @override
  String get altitudeAnnouncementPlaceholderDistance => '飞行距离';

  @override
  String get altitudeAnnouncementPlaceholderDistanceUnit => '距离单位';

  @override
  String get altitudeAnnouncementPlaceholderTime => '当前时间';

  @override
  String get altitudeAnnouncementTest => '试听播报';

  @override
  String get altitudeAnnouncementTestSuccess => '语音播报工作正常。';

  @override
  String get altitudeAnnouncementUnavailable =>
      '没有可用的语音合成（TTS）声音。请在系统设置中安装或启用带中文或英文语音的语音引擎，并检查媒体音量，然后重新试听。';

  @override
  String get altitudeAnnouncementTemplate => '播报内容';

  @override
  String get altitudeAnnouncementTemplateDescription =>
      '填写要播报的文字，点击下方数值即可插入。包含中文的内容使用中文语音播报，否则使用英文语音。留空则使用默认内容。';

  @override
  String get altitudeAnnouncementTemplateReset => '恢复默认';

  @override
  String altitudeAnnouncementTemplatePreview(String text) {
    return '预览：$text';
  }

  @override
  String get altitudeAnnouncementPlaceholderAltitude => '高度';

  @override
  String get altitudeAnnouncementPlaceholderAltitudeUnit => '高度单位';

  @override
  String get altitudeAnnouncementPlaceholderClimb => '爬升速度';

  @override
  String get altitudeAnnouncementPlaceholderClimbUnit => '爬升速度单位';

  @override
  String get altitudeAnnouncementPlaceholderGroundSpeed => '地速';

  @override
  String get altitudeAnnouncementPlaceholderSpeedUnit => '速度单位';

  @override
  String get altitudeAnnouncementDuckVario => '播报时降低升降音';

  @override
  String altitudeAnnouncementSpeechRate(String rate) {
    return '播报语速：$rate×';
  }

  @override
  String get altitudeAnnouncementSpeechRateNormal => '正常';

  @override
  String altitudeAnnouncementVolume(String percent) {
    return '播报音量：$percent%';
  }

  @override
  String get altitudeAnnouncementDuckVarioDescription =>
      '语音播报期间调低升降音音量，避免升降音过响时听不清播报。';

  @override
  String altitudeAnnouncementDuckLevel(String percent) {
    return '播报时升降音音量：$percent%';
  }

  @override
  String get altitudeAnnouncementSectionSafety => '安全与状态';

  @override
  String get altitudeAnnouncementSectionNavigation => '导航与航线';

  @override
  String get altitudeAnnouncementSectionTimed => '定时与提醒';

  @override
  String get altitudeAnnouncementSectionChatThermal => '消息与热气流';

  @override
  String get altitudeAnnouncementPhoneBatteryEnabled => '设备电量播报';

  @override
  String get altitudeAnnouncementPhoneBatteryEnabledDescription =>
      '手机电量低或严重不足时播报。';

  @override
  String get altitudeAnnouncementSensorBatteryEnabled => '传感器电量低播报';

  @override
  String get altitudeAnnouncementSensorBatteryEnabledDescription =>
      '蓝牙传感器电量低于阈值时播报。';

  @override
  String altitudeAnnouncementSensorBatteryThreshold(String percent) {
    return '传感器电量阈值：$percent%';
  }

  @override
  String get altitudeAnnouncementGpsEnabled => 'GPS 状态播报';

  @override
  String get altitudeAnnouncementGpsEnabledDescription => '飞行中 GPS 信号丢失或恢复时播报。';

  @override
  String get altitudeAnnouncementLowAglEnabled => '低高度警告';

  @override
  String get altitudeAnnouncementLowAglEnabledDescription => '飞行中离地高度低于阈值时播报。';

  @override
  String altitudeAnnouncementLowAglThreshold(String altitude) {
    return '低高度阈值：$altitude m';
  }

  @override
  String get altitudeAnnouncementStrongSinkEnabled => '强下沉警告';

  @override
  String get altitudeAnnouncementStrongSinkEnabledDescription => '下降速度超过阈值时播报。';

  @override
  String altitudeAnnouncementStrongSinkThreshold(String threshold) {
    return '强下沉阈值：$threshold m/s';
  }

  @override
  String get altitudeAnnouncementLandingPointEnabled => '降落点播报';

  @override
  String get altitudeAnnouncementLandingPointEnabledDescription =>
      '接近或到达默认或最近降落点时播报。';

  @override
  String altitudeAnnouncementLandingPointDistance(String distance) {
    return '接近距离：$distance m';
  }

  @override
  String get altitudeAnnouncementTaskEnabled => '航线转弯点播报';

  @override
  String get altitudeAnnouncementTaskEnabledDescription =>
      '播报下一转弯点、到达转弯点及航线完成。';

  @override
  String get altitudeAnnouncementTakeoffDistanceEnabled => '远离起飞点提醒';

  @override
  String get altitudeAnnouncementTakeoffDistanceEnabledDescription =>
      '飞行中距离起飞点超过阈值时播报。';

  @override
  String altitudeAnnouncementTakeoffDistanceThreshold(String distance) {
    return '距起飞点阈值：$distance m';
  }

  @override
  String get altitudeAnnouncementPeriodicSummaryEnabled => '定时摘要播报';

  @override
  String get altitudeAnnouncementPeriodicSummaryEnabledDescription =>
      '飞行中按固定间隔播报时间、高度、离地高度和速度。';

  @override
  String altitudeAnnouncementPeriodicSummaryInterval(String minutes) {
    return '摘要间隔：$minutes 分钟';
  }

  @override
  String get altitudeAnnouncementMilestoneEnabled => '里程碑播报';

  @override
  String get altitudeAnnouncementMilestoneEnabledDescription =>
      '每飞行 30 分钟或 10 公里播报一次。';

  @override
  String get altitudeAnnouncementSunsetReminderEnabled => '日落时间提醒';

  @override
  String get altitudeAnnouncementSunsetReminderEnabledDescription =>
      '距离日落 30 分钟和 15 分钟时提醒。';

  @override
  String get altitudeAnnouncementChatEnabled => '聊天消息播报';

  @override
  String get altitudeAnnouncementChatEnabledDescription => '收到新的聊天消息时播报发送者和内容。';

  @override
  String get altitudeAnnouncementChatDirectOnly => '仅播报私聊';

  @override
  String get altitudeAnnouncementChatDirectOnlyDescription =>
      '关闭时也会播报公共频道和频道消息。';

  @override
  String get altitudeAnnouncementThermalEnabled => '热气流播报';

  @override
  String get altitudeAnnouncementThermalEnabledDescription =>
      '检测到热气流时播报平均上升速度。';

  @override
  String get altitudeAnnouncementEventPhoneBatteryLow => '设备电量低';

  @override
  String get altitudeAnnouncementEventPhoneBatteryCritical => '设备电量严重不足';

  @override
  String get altitudeAnnouncementEventSensorBatteryLow => '传感器电量低';

  @override
  String get altitudeAnnouncementEventGpsLost => 'GPS 信号丢失';

  @override
  String get altitudeAnnouncementEventGpsRestored => 'GPS 信号恢复';

  @override
  String get altitudeAnnouncementEventLowAgl => '低高度';

  @override
  String get altitudeAnnouncementEventStrongSink => '强下沉';

  @override
  String get altitudeAnnouncementEventLandingPointApproach => '接近降落点';

  @override
  String get altitudeAnnouncementEventLandingPointReached => '到达降落点';

  @override
  String get altitudeAnnouncementEventTaskNextTurnpoint => '下一转弯点';

  @override
  String get altitudeAnnouncementEventTaskTurnpointReached => '到达转弯点';

  @override
  String get altitudeAnnouncementEventTaskFinished => '航线完成';

  @override
  String get altitudeAnnouncementEventTakeoffPointFar => '远离起飞点';

  @override
  String get altitudeAnnouncementEventPeriodicSummary => '定时飞行摘要';

  @override
  String get altitudeAnnouncementEventFlightTimeMilestone => '飞行时间里程碑';

  @override
  String get altitudeAnnouncementEventDistanceMilestone => '飞行距离里程碑';

  @override
  String get altitudeAnnouncementEventSunsetReminder => '日落提醒';

  @override
  String get altitudeAnnouncementEventChatMessage => '聊天消息';

  @override
  String get altitudeAnnouncementEventThermalDetected => '检测到热气流';

  @override
  String get altitudeAnnouncementPlaceholderBattery => '电量';

  @override
  String get altitudeAnnouncementPlaceholderSatellites => '卫星数';

  @override
  String get altitudeAnnouncementPlaceholderGpsAccuracy => 'GPS 精度';

  @override
  String get altitudeAnnouncementPlaceholderHeading => '航向';

  @override
  String get altitudeAnnouncementPlaceholderWindDirection => '风向';

  @override
  String get altitudeAnnouncementPlaceholderTakeoffDistance => '距起飞点距离';

  @override
  String get altitudeAnnouncementPlaceholderLandingName => '降落点名称';

  @override
  String get altitudeAnnouncementPlaceholderLandingDistance => '距降落点距离';

  @override
  String get altitudeAnnouncementPlaceholderArrivalHeight => '相对降落点高度';

  @override
  String get altitudeAnnouncementPlaceholderRequiredGlideRatio => '所需滑翔比';

  @override
  String get altitudeAnnouncementPlaceholderLandingEta => '到达降落点预计时间';

  @override
  String get altitudeAnnouncementPlaceholderTurnpointName => '转弯点名称';

  @override
  String get altitudeAnnouncementPlaceholderNextTurnpointName => '下一转弯点名称';

  @override
  String get altitudeAnnouncementPlaceholderNextTurnpointDistance => '距下一转弯点距离';

  @override
  String get altitudeAnnouncementPlaceholderTaskRemaining => '剩余航线距离';

  @override
  String get altitudeAnnouncementPlaceholderTaskEta => '航线预计完成时间';

  @override
  String get altitudeAnnouncementPlaceholderSunsetMinutes => '距日落分钟数';

  @override
  String get altitudeAnnouncementPlaceholderSender => '发送者';

  @override
  String get altitudeAnnouncementPlaceholderMessage => '消息内容';

  @override
  String get altitudeAnnouncementMetricHeightAboveGround => '离地高度';

  @override
  String get altitudeAnnouncementMetricHeightAboveTakeoff => '相对起飞点高度';

  @override
  String get altitudeAnnouncementMetricFlightTime => '飞行时间';

  @override
  String get altitudeAnnouncementMetricFlightDistance => '飞行距离';

  @override
  String get altitudeAnnouncementMetricDistanceFromTakeoff => '距起飞点距离';

  @override
  String get altitudeAnnouncementMetricDistanceToNextTurnpoint => '距下一转弯点距离';

  @override
  String get altitudeAnnouncementMetricDistanceToLandingPoint => '距降落点距离';

  @override
  String get altitudeAnnouncementMetricMinutesToSunset => '距日落时间';

  @override
  String get altitudeAnnouncementMetricSatellites => '卫星数';

  @override
  String get altitudeAnnouncementMetricGpsAccuracy => 'GPS 精度';

  @override
  String get altitudeAnnouncementMetricPhoneBattery => '设备电量';

  @override
  String get altitudeAnnouncementMetricWindDirection => '风向';

  @override
  String get varioSoundTitle => '升降音设置';

  @override
  String get varioSoundResetTooltip => '恢复默认';

  @override
  String get varioSoundSectionProfile => '升降音配置';

  @override
  String get varioSoundProfileTitle => '升降音配置';

  @override
  String get varioSoundProfileXcTrack => 'XC Track';

  @override
  String get varioSoundProfileCustom => '自定义';

  @override
  String get varioSoundProfileXcTrackDescription => '原版 XCTrack 声音，自定义设置已禁用。';

  @override
  String get varioSoundProfileCustomDescription => '自行调节阈值、音高、波形和关键点。';

  @override
  String get varioSoundPreview => '试听声音';

  @override
  String get varioSoundPreviewLive => '实时';

  @override
  String get varioSoundPreviewMuted => '已静音';

  @override
  String get varioSoundVerticalSpeed => '升降速度';

  @override
  String get varioSoundKeypointsTitle => '升降速度关键点';

  @override
  String get varioSoundKeypointsDescription =>
      '为某个升降速度固定自定义的音高、蜂鸣节奏、音长和波形。关键点之间会线性插值，超出范围时使用默认声音。';

  @override
  String varioSoundKeypointAddAt(String speed) {
    return '在 $speed 添加';
  }

  @override
  String get varioSoundKeypointClearAll => '全部清除';

  @override
  String get varioSoundKeypointsEmpty => '暂无关键点。拖动上方的升降速度滑块并添加一个。';

  @override
  String get varioSoundKeypointsNeedTwo => '至少添加两个关键点才能塑形声音。';

  @override
  String get varioSoundKeypointAudition => '试听';

  @override
  String get varioSoundKeypointDelete => '删除关键点';

  @override
  String get varioSoundKeypointPitch => '音高';

  @override
  String get varioSoundKeypointCycle => '蜂鸣周期';

  @override
  String get varioSoundKeypointDuty => '音长占比';

  @override
  String get varioSoundKeypointContinuous => '连续音';

  @override
  String get varioSoundKeypointWaveform => '波形';

  @override
  String get varioSoundSectionThresholds => '阈值';

  @override
  String get varioSoundLiftThreshold => '上升阈值';

  @override
  String get varioSoundSinkThreshold => '下降阈值';

  @override
  String get varioSoundSectionPitch => '音高';

  @override
  String get varioSoundLiftBasePitch => '上升基准音高';

  @override
  String get varioSoundLiftPitchRange => '上升音高范围';

  @override
  String get varioSoundSinkBasePitch => '下降基准音高';

  @override
  String get varioSoundSectionWaveform => '波形';

  @override
  String get varioSoundLiftWaveform => '上升波形';

  @override
  String get varioSoundSinkWaveform => '下降波形';

  @override
  String get varioSoundSectionOutput => '输出';

  @override
  String get varioSoundVarioSound => '升降音';

  @override
  String get varioSoundVarioSoundDescription => '升降音的总开关。';

  @override
  String get varioSoundVolume => '升降音音量';

  @override
  String get varioSoundMasterGain => '主增益';

  @override
  String get varioSoundSectionBehavior => '行为';

  @override
  String get varioSoundOnlyWhenFlying => '仅在飞行时发声';

  @override
  String get varioSoundOnlyWhenFlyingDescription => '开始飞行前保持静音，之后正常发声。';

  @override
  String get varioSoundOnlyWhenSensorConnected => '仅在传感器连接时发声';

  @override
  String get varioSoundOnlyWhenSensorConnectedDescription => '未连接蓝牙传感器时保持静音。';

  @override
  String get varioSoundSinkZoneCue => '下沉提示区';

  @override
  String varioSoundSinkZoneCueDescription(String sink) {
    return '在下沉阈值（$sink m/s）到 0.0 m/s 之间播放静区提示音，而不是保持静音。';
  }

  @override
  String get varioWaveformTick => '滴答';

  @override
  String get varioWaveformTack => '嗒嗒';

  @override
  String get varioWaveformSquare => '方波';

  @override
  String get varioWaveformLong => '长音';

  @override
  String get dashboardLayoutManagerTitle => '仪表盘布局';

  @override
  String get dashboardLayoutCurrent => '当前仪表盘';

  @override
  String get dashboardLayoutLocalSection => '本机已保存';

  @override
  String get dashboardLayoutRemoteSection => 'ParaBeacon 服务器';

  @override
  String get dashboardLayoutLocalEmpty => '还没有保存的布局。';

  @override
  String get dashboardLayoutRemoteEmpty => '服务器上还没有布局。';

  @override
  String get dashboardLayoutSaveCurrent => '保存当前布局';

  @override
  String get dashboardLayoutSaveSnapshot => '用当前仪表盘更新';

  @override
  String get dashboardLayoutSaveTitle => '保存仪表盘布局';

  @override
  String get dashboardLayoutRenameTitle => '重命名布局';

  @override
  String get dashboardLayoutNameLabel => '布局名称';

  @override
  String get dashboardLayoutInvalidName => '请输入 1–60 个字符的名称。';

  @override
  String get dashboardLayoutUploadTitle => '上传到 ParaBeacon 服务器';

  @override
  String dashboardLayoutUploadConfirm(String name) {
    return '将“$name”上传到 ParaBeacon 服务器？';
  }

  @override
  String dashboardLayoutDeleteRemoteConfirm(String name) {
    return '从 ParaBeacon 服务器删除“$name”？此操作无法撤销。';
  }

  @override
  String dashboardLayoutDeleteLocalConfirm(String name) {
    return '从本机删除“$name”？';
  }

  @override
  String dashboardLayoutSnapshotConfirm(String name) {
    return '用当前仪表盘更新“$name”？';
  }

  @override
  String get dashboardLayoutApply => '应用到仪表盘';

  @override
  String get dashboardLayoutRename => '重命名';

  @override
  String get dashboardLayoutUpload => '上传';

  @override
  String get dashboardLayoutDelete => '删除';

  @override
  String dashboardLayoutPageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 页',
      one: '1 页',
    );
    return '$_temp0';
  }

  @override
  String dashboardLayoutUntitledPage(int number) {
    return '第 $number 页';
  }

  @override
  String dashboardLayoutUpdatedAt(String date) {
    return '更新于 $date';
  }

  @override
  String get dashboardLayoutSaved => '布局已保存。';

  @override
  String get dashboardLayoutSaveFailed => '无法保存布局。';

  @override
  String get dashboardLayoutRenamed => '布局已重命名。';

  @override
  String get dashboardLayoutRenameFailed => '无法重命名布局。';

  @override
  String get dashboardLayoutDeleted => '布局已删除。';

  @override
  String get dashboardLayoutDeleteFailed => '无法删除布局。';

  @override
  String get dashboardLayoutUploaded => '布局已上传到 ParaBeacon 服务器。';

  @override
  String get dashboardLayoutUploadFailed => '无法上传布局。';

  @override
  String get dashboardLayoutDownloadFailed => '无法下载布局。';

  @override
  String get dashboardLayoutApplied => '布局已应用。';

  @override
  String get dashboardLayoutSignInRequired => '请先登录 ParaBeacon 账号以管理服务器上的布局。';

  @override
  String get dashboardLayoutLimitReached => '已达到布局数量上限。';

  @override
  String get dashboardLayoutTooLarge => '该布局过大，无法上传。';

  @override
  String get dashboardLayoutRefresh => '刷新';

  @override
  String get dashboardLayoutLoadFailed => '无法加载服务器布局。';

  @override
  String get dashboardLayoutRenamePage => '重命名页面';

  @override
  String get dashboardLayoutPageNameLabel => '页面名称';

  @override
  String get dashboardLayoutPageNameHint => '留空表示无标题页面。';

  @override
  String get dashboardLayoutPageRenamed => '页面已重命名。';

  @override
  String get dashboardLayoutPageRenameFailed => '无法重命名页面。';

  @override
  String get dashboardLayoutSelectPages => '要上传的页面';

  @override
  String get dashboardLayoutSelectAllPages => '全选';

  @override
  String get dashboardLayoutSelectPagesRequired => '请至少选择一页。';

  @override
  String dashboardLayoutRemotePageConfirm(String name) {
    return '重命名页面会同时更新 ParaBeacon 服务器上的“$name”。';
  }

  @override
  String get dashboardLayoutApplyTitle => '应用布局';

  @override
  String get dashboardLayoutApplyEntire => '整个仪表盘';

  @override
  String get dashboardLayoutApplyEntireSubtitle => '替换仪表盘的所有页面。';

  @override
  String get dashboardLayoutApplyPage => '仅当前页';

  @override
  String get dashboardLayoutApplyPageSubtitle => '只替换当前显示的页面。';

  @override
  String get dashboardLayoutApplyChoosePage => '要应用的页面';

  @override
  String get dashboardLayoutSearchHint => '搜索布局、页面或飞行员';

  @override
  String get dashboardLayoutYou => '我';

  @override
  String get dashboardLayoutNoMatches => '没有匹配的布局。';

  @override
  String get dashboardLayoutLike => '点赞';

  @override
  String get dashboardLayoutUnlike => '取消点赞';

  @override
  String get dashboardLayoutLikeFailed => '无法更新点赞。';

  @override
  String get dashboardLayoutUseAsTemplate => '用作页面模板';

  @override
  String get dashboardLayoutUsingAsTemplate => '已用作页面模板';

  @override
  String get airspaceEditor => '空域编辑';

  @override
  String get airspaceEditorSubtitle => '绘制、编辑、导入与导出空域';

  @override
  String airspaceEditorSummary(int total, int active) {
    return '共 $total 个 · 启用 $active 个';
  }

  @override
  String get airspaceEditorEmptySummary => '暂无空域';

  @override
  String get airspaceTabMap => '地图';

  @override
  String get airspaceTabLibrary => '空域库';

  @override
  String get airspaceTabIo => '导入/导出';

  @override
  String get airspaceMapTitle => '空域标绘与编辑图';

  @override
  String airspaceMapActiveStats(int active, int total) {
    return '启用 $active / $total 区';
  }

  @override
  String airspaceMapScale(String value) {
    return '比例尺 $value km';
  }

  @override
  String get airspaceDrawPolygonTitle => '多边形空域绘制中';

  @override
  String airspaceDrawPolygonMeta(int count, String area) {
    return '已落点 $count 个 · 面积 $area km²';
  }

  @override
  String get airspaceDrawCircleTitle => '圆形空域创建模式';

  @override
  String get airspaceDrawCircleMeta => '点击地图任意位置作为圆心生成圆形空域';

  @override
  String get airspaceUndo => '撤销';

  @override
  String get airspaceFinishDrawing => '完成绘制';

  @override
  String get airspaceGeometryEdit => '几何编辑';

  @override
  String get airspacePropertiesAndVertices => '属性/顶点表';

  @override
  String airspacePolygonMetrics(String area, String perimeter) {
    return '$area km² · 周长 $perimeter km';
  }

  @override
  String get airspaceNudgeNorth => '北移（纬度 +0.0005°）';

  @override
  String get airspaceNudgeSouth => '南移（纬度 −0.0005°）';

  @override
  String get airspaceNudgeWest => '西移（经度 −0.0005°）';

  @override
  String get airspaceNudgeEast => '东移（经度 +0.0005°）';

  @override
  String get airspaceDeleteVertex => '删点';

  @override
  String get airspaceToolSelect => '点选/编辑';

  @override
  String get airspaceToolPolygon => '画多边形';

  @override
  String get airspaceToolCircle => '画圆形区';

  @override
  String get airspaceZoomIn => '放大';

  @override
  String get airspaceZoomOut => '缩小';

  @override
  String get airspaceZoomReset => '重置视图';

  @override
  String get airspaceDrawerTitle => '空域属性与顶点坐标编辑';

  @override
  String get airspaceDuplicate => '复制';

  @override
  String get airspacePropertiesTab => '属性';

  @override
  String airspaceVerticesTab(int count) {
    return '顶点（$count）';
  }

  @override
  String get airspaceNameLabel => '空域名称 (AN)';

  @override
  String get airspaceEnabled => '启用';

  @override
  String get airspaceClassLabel => '空域类型 / 等级 (AC)';

  @override
  String get airspaceClassCtr => 'CTR 管制';

  @override
  String get airspaceClassTma => 'TMA 终端';

  @override
  String get airspaceClassRestricted => 'R 限制区';

  @override
  String get airspaceClassProhibited => 'P 禁飞区';

  @override
  String get airspaceClassDanger => 'D 危险区';

  @override
  String get airspaceClassGunnery => 'Q 炮射区';

  @override
  String get airspaceClassGliding => 'G 滑翔区';

  @override
  String get airspaceAltitudeBand => '高度上下限 (AL / AH)';

  @override
  String get airspaceMeters => '米 (m)';

  @override
  String get airspaceFeet => '英尺 (ft)';

  @override
  String get airspaceLowerLimit => '下限 (AL)';

  @override
  String get airspaceUpperLimit => '上限 (AH)';

  @override
  String get airspaceCircleRadiusLabel => '圆形空域半径 (DC)';

  @override
  String get airspaceFrequency => '频率 (MHz)';

  @override
  String get airspaceNote => '空域备注';

  @override
  String get airspaceVertexSequence => 'WGS84 顶点序列（纬度 / 经度）';

  @override
  String get airspaceInsertVertex => '+ 插入顶点';

  @override
  String get airspaceSaveChanges => '保存更改';

  @override
  String get airspaceLibraryTitle => '空域库管理';

  @override
  String get airspaceLibrarySubtitle => '检索、筛选、复制与批量启用/停用空域';

  @override
  String get airspaceBatchOperations => '批量操作';

  @override
  String get airspaceExitBatch => '退出批量';

  @override
  String get airspaceNew => '+ 新建';

  @override
  String airspaceSelectedCount(int count) {
    return '已选 $count 项';
  }

  @override
  String get airspaceBatchEnable => '批量启用';

  @override
  String get airspaceBatchDisable => '批量停用';

  @override
  String get airspaceExportSelected => '导出选中';

  @override
  String get airspaceBatchSelectAll => '全选';

  @override
  String get airspaceBatchSelectNone => '取消全选';

  @override
  String get airspaceBatchDelete => '删除所选';

  @override
  String get airspaceBatchDeleteTitle => '删除空域';

  @override
  String airspaceBatchDeleteMessage(int count) {
    return '将从本机删除选中的 $count 个空域，此操作不可撤销。';
  }

  @override
  String airspaceBatchDeleted(int count) {
    return '已删除 $count 个空域';
  }

  @override
  String get airspaceSearchHint => '搜索空域名称、等级或频率…';

  @override
  String get airspaceFilterAll => '全部';

  @override
  String get airspaceFilterCtrTma => 'CTR / TMA';

  @override
  String get airspaceFilterRpd => 'R / P / D';

  @override
  String get airspaceFilterGq => 'G / Q';

  @override
  String get airspaceEmptyLibrary => '还没有空域。点击「新建」在地图上绘制第一个空域。';

  @override
  String get airspaceNoMatches => '未找到匹配的空域';

  @override
  String get airspaceLocateVertices => '定位顶点';

  @override
  String get airspaceIoTitle => 'OpenAir / GeoJSON';

  @override
  String get airspaceIoSubtitle => '实时生成标准空域文本，或将 OpenAir 片段解析导入编辑器';

  @override
  String get airspaceCopyCode => '复制代码';

  @override
  String get airspaceImportTitle => 'OpenAir 文本解析导入';

  @override
  String get airspaceFillSample => '填充示例文本';

  @override
  String get airspaceParseImport => '解析并添加到地图';

  @override
  String get airspaceImportHint => '粘贴标准 OpenAir 代码 (AC / AN / AL / AH / DP)…';

  @override
  String get airspaceSampleOpenAir =>
      '* 仅为示例数据，请替换为你自己的空域\nAC D\nAN 示例危险区\nAL SFC\nAH 1200m AMSL\nDP 46.5200 N 6.6300 E\nDP 46.5200 N 6.6500 E\nDP 46.5100 N 6.6500 E\nDP 46.5100 N 6.6300 E';

  @override
  String airspaceSaved(String name) {
    return '已保存「$name」';
  }

  @override
  String airspaceCreated(String name) {
    return '已创建「$name」';
  }

  @override
  String airspaceDeleted(String name) {
    return '已删除「$name」';
  }

  @override
  String airspaceDuplicated(String name) {
    return '已复制「$name」';
  }

  @override
  String airspaceCopiedCode(String format) {
    return '已复制 $format 代码';
  }

  @override
  String airspaceImported(int count) {
    return '已导入 $count 个空域';
  }

  @override
  String get airspaceImportNone => '未解析到可用空域，请检查 OpenAir 文本';

  @override
  String airspaceImportSkipped(int count) {
    return '已跳过 $count 条无效记录';
  }

  @override
  String get airspaceServerTitle => 'ParaBeacon 服务器';

  @override
  String get airspaceServerSubtitle => '下载 ParaBeacon 服务器当前发布的空域文件并加入本机空域库';

  @override
  String get airspaceServerApply => '从服务器应用';

  @override
  String get airspaceServerApplying => '正在从 ParaBeacon 服务器下载空域文件…';

  @override
  String airspaceServerApplied(int count) {
    return '已从 ParaBeacon 服务器应用 $count 个空域';
  }

  @override
  String get airspaceServerEmpty => '服务器上的空域文件没有可用空域';

  @override
  String get airspaceServerNothingNew => '本地空域库已包含服务器文件中的全部空域';

  @override
  String get airspaceServerNoFile => 'ParaBeacon 服务器尚未发布空域文件';

  @override
  String airspaceServerFailed(String error) {
    return 'ParaBeacon 服务器请求失败：$error';
  }

  @override
  String get airspaceMinimumVertices => '多边形至少需要 3 个顶点';

  @override
  String airspaceVertexInserted(int index) {
    return '已插入顶点 V$index';
  }

  @override
  String get airspaceVertexDeleted => '已删除选中顶点';

  @override
  String get airspaceCircleCreated => '已创建圆形空域，可拖动边缘手柄调整半径';

  @override
  String get airspaceGeometryDone => '已完成几何编辑';

  @override
  String get airspaceMapReset => '已重置地图视野';

  @override
  String get airspaceNameRequired => '请输入空域名称';

  @override
  String airspaceDefaultPolygonName(int index) {
    return '新建多边形空域 #$index';
  }

  @override
  String airspaceDefaultCircleName(int index) {
    return '新建圆形空域 #$index';
  }

  @override
  String get airspaceCircleCenter => '圆心坐标 (WGS84)';

  @override
  String get airspaceLatitude => '纬度';

  @override
  String get airspaceLongitude => '经度';

  @override
  String get airspaceMapSource => '地图源';

  @override
  String get airspaceMapSourceGrid => '战术网格（无底图）';

  @override
  String get airspaceAlertApproaching => '附近有空域';

  @override
  String get airspaceAlertImminent => '即将进入空域';

  @override
  String get airspaceAlertInside => '已进入空域';

  @override
  String airspaceAlertDistanceToBoundary(String distance) {
    return '距边界 $distance';
  }

  @override
  String airspaceAlertAboveCeiling(String distance) {
    return '高于上限 $distance';
  }

  @override
  String airspaceAlertBelowFloor(String distance) {
    return '低于下限 $distance';
  }

  @override
  String get airspaceAlertWithinBand => '在高度范围内';

  @override
  String airspaceAlertEntryIn(String seconds) {
    return '$seconds 后进入';
  }

  @override
  String get airspaceAlertNoEntryProjected => '未预测到进入';

  @override
  String get airspaceAlertSnooze => '暂停提醒';

  @override
  String airspaceAlertSnoozeFor(String duration) {
    return '暂停 $duration';
  }

  @override
  String get airspaceAlertDismissToday => '今日不再提醒';

  @override
  String get airspaceAlertRestore => '恢复';

  @override
  String get airspaceAlertRestoreAll => '全部恢复';

  @override
  String get airspaceAlertDetailsTitle => '空域告警';

  @override
  String get airspaceAlertSectionAirspace => '空域';

  @override
  String get airspaceAlertSectionPosition => '相对位置';

  @override
  String get airspaceAlertHorizontalDistance => '水平距离';

  @override
  String get airspaceAlertVerticalClearance => '垂直间隔';

  @override
  String get airspaceAlertEntryTime => '预测进入';

  @override
  String get airspaceAlertStatusClear => '当前无空域告警';

  @override
  String airspaceAlertClassCode(String code) {
    return '等级 $code';
  }

  @override
  String get airspaceAlertBand => '高度范围';

  @override
  String airspaceAlertBandValue(String floor, String ceiling) {
    return '$floor – $ceiling';
  }

  @override
  String get airspaceAlertActiveHours => '生效时段';

  @override
  String get airspaceAlertFrequencyLabel => '频率';

  @override
  String get airspaceAlertNoteLabel => '备注';

  @override
  String get airspaceAlertAltitudeReference => '高度基准';

  @override
  String get airspaceAlertRefAutomatic => '自动';

  @override
  String get airspaceAlertRefBarometric => '气压高度 (MSL)';

  @override
  String get airspaceAlertRefGps => 'GPS 高度 (MSL)';

  @override
  String get airspaceAlertRefMsl => '有效 MSL 高度';

  @override
  String get airspaceAlertMuted => '告警已静音';

  @override
  String airspaceAlertSilencedHint(int count) {
    return '已静默 $count 个';
  }

  @override
  String get airspaceAlertManageSilenced => '管理已静默的空域';

  @override
  String get airspaceAlertSilencedTitle => '已静默的空域';

  @override
  String get airspaceAlertSilencedEmpty => '当前没有已静默的空域告警。';

  @override
  String airspaceAlertSilencedSnoozed(String time) {
    return '暂停至 $time';
  }

  @override
  String get airspaceAlertSilencedDismissed => '今日不再提醒（至零点）';

  @override
  String get airspaceAlertSettingsTitle => '空域告警';

  @override
  String get airspaceAlertSettingsEnabled => '空域接近与入侵告警';

  @override
  String get airspaceAlertSettingsEnabledSubtitle => '在进入空域前以及进入后发出提醒。';

  @override
  String get airspaceAlertSettingsProximity => '远距离接近阈值';

  @override
  String get airspaceAlertSettingsProximitySubtitle => '边界距离小于该值时显示提示横幅。';

  @override
  String get airspaceAlertSettingsVertical => '高度接近范围';

  @override
  String get airspaceAlertSettingsVerticalSubtitle => '仍视为接近空域高度范围的垂直间隔。';

  @override
  String get airspaceAlertSettingsImminent => '紧急提醒';

  @override
  String get airspaceAlertSettingsImminentSubtitle => '预测进入时间小于该值时升级为声音告警。';

  @override
  String get airspaceAlertSettingsSnooze => '暂停时长';

  @override
  String get airspaceAlertSettingsRepeat => '入侵告警重复间隔';

  @override
  String get airspaceAlertSettingsMute => '告警静音';

  @override
  String get airspaceAlertSettingsMuteSubtitle => '保留横幅但关闭声音。';

  @override
  String get airspaceAlertSettingsRespectVarioMute => '跟随气压计静音';

  @override
  String get airspaceAlertSettingsRespectVarioMuteSubtitle =>
      '气压计静音时同时静默空域告警声音。';

  @override
  String get airspaceAlertSettingsDuck => '告警时降低气压计音量';

  @override
  String get airspaceAlertSettingsDuckSubtitle => '降低爬升音，使入侵告警更清晰。';

  @override
  String get airspaceAlertSettingsVoice => '语音播报（离线）';

  @override
  String get airspaceAlertSettingsVoiceSubtitle => '使用设备语音播报接近与入侵告警，无需低头看屏幕。';

  @override
  String get airspaceAlertSettingsVoiceApproaching => '播报接近空域';

  @override
  String get airspaceAlertSettingsVoiceApproachingSubtitle =>
      '边界进入远距离接近范围时播报一次。';

  @override
  String get airspaceAlertSettingsVoiceExited => '播报离开空域';

  @override
  String get airspaceAlertSettingsVoiceExitedSubtitle => '离开已进入的空域时播报一次。';

  @override
  String get airspaceAlertSettingsVoiceRepeat => '入侵提醒间隔';

  @override
  String get airspaceAlertSettingsVoiceRepeatSubtitle => '已进入空域警告的重复间隔。';

  @override
  String get airspaceAlertVoicePhrases => '语音文案';

  @override
  String airspaceAlertVoicePhrasesSubtitle(String language) {
    return '按当前应用语言（$language）播报，各语言分别保存文案。';
  }

  @override
  String get airspaceAlertVoicePhraseApproaching => '接近空域';

  @override
  String get airspaceAlertVoicePhraseImminent => '即将进入';

  @override
  String get airspaceAlertVoicePhraseInside => '已进入空域';

  @override
  String get airspaceAlertVoicePhraseExited => '离开空域';

  @override
  String airspaceAlertVoicePreview(String text) {
    return '预览：$text';
  }

  @override
  String get airspaceAlertVoiceEdit => '编辑文案';

  @override
  String get airspaceAlertVoiceReset => '恢复默认';

  @override
  String airspaceAlertVoicePlaceholders(String tokens) {
    return '占位符：$tokens';
  }

  @override
  String get airspaceAlertSettingsAltitude => '高度基准';

  @override
  String get airspaceAlertSettingsAltitudeSubtitle => '与空域下限/上限比较所用的高度（MSL 米）。';

  @override
  String get airspaceAlertSettingsHideAbove => '忽略高于此高度的空域';

  @override
  String get airspaceAlertSettingsHideAboveSubtitle => '下限高于该高度的空域不参与评估。';

  @override
  String get airspaceAlertOff => '关闭';

  @override
  String get airspaceAlertStatusNoFix => '告警已暂停 — 无 GPS 定位';

  @override
  String get airspaceAlertStatusPoorAccuracy => '告警已暂停 — GPS 精度不足';

  @override
  String get airspaceAlertDisclaimer =>
      '空域告警仅用于态势感知与辅助导航。其准确性取决于空域数据的时效性、所选高度基准以及 GPS/传感器精度。它不能替代飞行员的目视避让与法定空域合规责任。';

  @override
  String get airspaceAlertSurfaceFloor => 'SFC';

  @override
  String get airspaceAlertUnlimitedCeiling => 'UNL';

  @override
  String airspaceAlertSecondsShort(int count) {
    return '$count 秒';
  }

  @override
  String airspaceAlertMinutesShort(int count) {
    return '$count 分钟';
  }
}
