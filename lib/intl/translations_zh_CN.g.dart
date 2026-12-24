///
/// Generated file. Do not edit.
///
// coverage:ignore-file
// ignore_for_file: type=lint, unused_import

import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:slang/generated.dart';

import 'translations.g.dart';

// Path: <root>
class TranslationsZhCn extends Translations
    with BaseTranslations<AppLocale, Translations> {
  /// You can call this constructor and build your own translation instance of this locale.
  /// Constructing via the enum [AppLocale.build] is preferred.
  TranslationsZhCn({
    Map<String, Node>? overrides,
    PluralResolver? cardinalResolver,
    PluralResolver? ordinalResolver,
    TranslationMetadata<AppLocale, Translations>? meta,
  }) : assert(
         overrides == null,
         'Set "translation_overrides: true" in order to enable this feature.',
       ),
       _meta =
           meta ??
           TranslationMetadata(
             locale: AppLocale.zhCn,
             overrides: overrides ?? {},
             cardinalResolver: cardinalResolver,
             ordinalResolver: ordinalResolver,
           ),
       super(
         cardinalResolver: cardinalResolver,
         ordinalResolver: ordinalResolver,
       ) {
    _meta.setFlatMapFunction(_flatMapFunction);
  }

  /// Metadata for the translations of <zh-CN>.
  final TranslationMetadata<AppLocale, Translations> _meta;
  @override
  TranslationMetadata<AppLocale, Translations> get $meta => _meta;

  /// Access flat map
  @override
  dynamic operator [](String key) => _meta.getTranslation(key) ?? super[key];

  late final TranslationsZhCn _root = this; // ignore: unused_field

  @override
  TranslationsZhCn $copyWith({
    TranslationMetadata<AppLocale, Translations>? meta,
  }) => TranslationsZhCn(meta: meta ?? this.$meta);

  // Translations
  @override
  late final _Translations$common$zh_CN common = _Translations$common$zh_CN._(
    _root,
  );
  @override
  late final _Translations$frost$zh_CN frost = _Translations$frost$zh_CN._(
    _root,
  );
  @override
  late final _Translations$app$zh_CN app = _Translations$app$zh_CN._(_root);
  @override
  late final _Translations$logs$zh_CN logs = _Translations$logs$zh_CN._(_root);
  @override
  late final _Translations$synthesis$zh_CN synthesis =
      _Translations$synthesis$zh_CN._(_root);
  @override
  late final _Translations$params$zh_CN params = _Translations$params$zh_CN._(
    _root,
  );
  @override
  late final _Translations$engines$zh_CN engines =
      _Translations$engines$zh_CN._(_root);
  @override
  late final _Translations$library$zh_CN library =
      _Translations$library$zh_CN._(_root);
  @override
  late final _Translations$models$zh_CN models = _Translations$models$zh_CN._(
    _root,
  );
  @override
  late final _Translations$problem$zh_CN problem =
      _Translations$problem$zh_CN._(_root);
  @override
  late final _Translations$training$zh_CN training =
      _Translations$training$zh_CN._(_root);
  @override
  late final _Translations$guide$zh_CN guide = _Translations$guide$zh_CN._(
    _root,
  );
  @override
  late final _Translations$history$zh_CN history =
      _Translations$history$zh_CN._(_root);
  @override
  late final _Translations$jianying$zh_CN jianying =
      _Translations$jianying$zh_CN._(_root);
  @override
  late final _Translations$settings$zh_CN settings =
      _Translations$settings$zh_CN._(_root);
  @override
  late final _Translations$production$zh_CN production =
      _Translations$production$zh_CN._(_root);
}

// Path: common
class _Translations$common$zh_CN extends Translations$common$en {
  _Translations$common$zh_CN._(TranslationsZhCn root)
    : this._root = root,
      super.internal(root);

  final TranslationsZhCn _root; // ignore: unused_field

  // Translations
  @override
  String get cancel => '取消';
  @override
  String get delete => '删除';
  @override
  String get apply => '应用';
  @override
  String get save => '保存';
  @override
  String get undo => '撤销';
  @override
  String get off => '关闭';
  @override
  String get play => '播放';
  @override
  String get pause => '暂停';
  @override
  String get refresh => '刷新';
  @override
  String get copyAll => '复制全部';
  @override
  String get restoreDefault => '恢复默认';
  @override
  String get rescan => '重新扫描';
  @override
  String get startEngine => '启动引擎';
  @override
  String get engine => '引擎';
  @override
  String get address => '地址';
  @override
  String get running => '运行中';
  @override
  String get failed => '失败';
  @override
  String get stopped => '已停止';
  @override
  String get shared => '通用';
  @override
  String get noLogs => '暂无日志';
  @override
  String refreshFailed({required Object error}) => '刷新失败：${error}';
  @override
  String get listSeparator => '、';
  @override
  String get advanced => '高级';
  @override
  String get stop => '停止';
  @override
  String get more => '更多';
}

// Path: frost
class _Translations$frost$zh_CN extends Translations$frost$en {
  _Translations$frost$zh_CN._(TranslationsZhCn root)
    : this._root = root,
      super.internal(root);

  final TranslationsZhCn _root; // ignore: unused_field

  // Translations
  @override
  String get retry => '重试';
  @override
  String retryAfter({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '${n} 秒后重试',
      );
  @override
  String get error => '发生错误';
  @override
  String get errorDetails => '错误详情';
  @override
  String get copyDetails => '复制详情';
  @override
  String get copied => '已复制';
  @override
  String get loading => '正在加载';
  @override
  String get actionSucceeded => '操作成功';
  @override
  String get actionFailed => '操作失败';
  @override
  String get loadFailed => '加载失败';
  @override
  String get noMoreItems => '没有更多内容';
  @override
  String get noItems => '暂无内容';
  @override
  String get pullToRefresh => '下拉刷新';
  @override
  String get releaseToRefresh => '释放刷新';
  @override
  String get refreshing => '正在刷新';
  @override
  String get refreshComplete => '刷新完成';
  @override
  String get refreshFailed => '刷新失败';
  @override
  String get previous => '上一项';
  @override
  String get next => '下一项';
  @override
  String get back => '返回';
  @override
  String get more => '更多';
  @override
  String get expandNavigation => '展开导航';
  @override
  String get collapseNavigation => '收起导航';
  @override
  String navigationItems({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '${n} 项',
      );
  @override
  String get navigationSeparator => '，';
  @override
  String get clearText => '清除文字';
  @override
  String get search => '搜索';
  @override
  String noResults({required Object query}) => '没有“${query}”的搜索结果';
  @override
  String get clearSearch => '清除搜索';
  @override
  String get dismiss => '关闭';
  @override
  String get expandText => '展开';
  @override
  String get collapseText => '收起';
  @override
  String get showAll => '全部';
  @override
  String get copy => '复制';
  @override
  String get clearAll => '重置';
  @override
  String get showPassword => '显示密码';
  @override
  String get hidePassword => '隐藏密码';
  @override
  String get chooseDate => '选择日期';
  @override
  String get chooseTime => '选择时间';
  @override
  String get increment => '增加';
  @override
  String get decrement => '减少';
  @override
  String get reorderHandle => '拖动排序';
  @override
  String get sortAscending => '升序';
  @override
  String get sortDescending => '降序';
  @override
  String get loop => '循环';
  @override
  String get mute => '静音';
  @override
  String get unmute => '取消静音';
  @override
  String get fullscreen => '全屏';
  @override
  String get exitFullscreen => '退出全屏';
  @override
  String get minimize => '最小化';
  @override
  String get maximize => '最大化';
  @override
  String get restore => '还原';
  @override
  String get close => '关闭';
  @override
  String get clear => '清除';
  @override
  String get choose => '选择';
  @override
  String get showInFolder => '在文件夹中显示';
  @override
  String selectedCount({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '已选 ${n} 项',
      );
  @override
  String pageOf({required Object page, required Object total}) =>
      '第 ${page} 页，共 ${total} 页';
  @override
  String get selectAll => '全选';
  @override
  String get done => '完成';
  @override
  String get taskQueued => '排队中';
  @override
  String get taskRunning => '进行中';
  @override
  String get taskPaused => '已暂停';
  @override
  String get taskCompleted => '已完成';
  @override
  String get taskCancelled => '已取消';
  @override
  String get remove => '移除';
  @override
  String get seek => '播放位置';
  @override
  String get live => '直播';
  @override
  String showReplies({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '显示 ${n} 条回复',
      );
}

// Path: app
class _Translations$app$zh_CN extends Translations$app$en {
  _Translations$app$zh_CN._(TranslationsZhCn root)
    : this._root = root,
      super.internal(root);

  final TranslationsZhCn _root; // ignore: unused_field

  // Translations
  @override
  String get synthesis => '合成';
  @override
  String get engines => '引擎';
  @override
  String get library => '声音库';
  @override
  String get jianying => '剪映';
  @override
  String get history => '历史';
  @override
  String get settings => '设置';
  @override
  String get logs => '日志';
  @override
  String get starting => '正在启动';
  @override
  String startupFailed({required Object error}) => '启动失败：${error}';
  @override
  String get gateway => '供其他软件调用的服务';
  @override
  String engineFailed({required Object name}) => '「${name}」没有启动成功';
  @override
  String engineLoading({required Object name}) => '正在加载「${name}」';
  @override
  String get gatewayFailed => '供其他软件调用的服务没有启动';
}

// Path: logs
class _Translations$logs$zh_CN extends Translations$logs$en {
  _Translations$logs$zh_CN._(TranslationsZhCn root)
    : this._root = root,
      super.internal(root);

  final TranslationsZhCn _root; // ignore: unused_field

  // Translations
  @override
  String get source => '日志来源';
  @override
  String get all => '全部';
  @override
  String get engines => '引擎';
  @override
  String get copied => '已复制日志';
}

// Path: synthesis
class _Translations$synthesis$zh_CN extends Translations$synthesis$en {
  _Translations$synthesis$zh_CN._(TranslationsZhCn root)
    : this._root = root,
      super.internal(root);

  final TranslationsZhCn _root; // ignore: unused_field

  // Translations
  @override
  String get noEngines => '还没有可用的引擎';
  @override
  String get noEnginesHint => '软件文件可能不完整。请重新解压完整的安装包，再打开 TTS Studio。';
  @override
  String get goToEngines => '前往引擎';
  @override
  String queued({required Object count}) => '排队 ${count}';
  @override
  String get engineSettings => '引擎设置';
  @override
  String get recent => '最近生成';
  @override
  String get recentEmpty => '生成的音频会出现在这里';
  @override
  String get engineNotReady => '引擎还没有启动';
  @override
  String get enterText => '先输入要说的话';
  @override
  String overLimit({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '最多 ${n} 字，请删减或分几次生成',
      );
  @override
  String completeParams({required Object names}) => '还有必填的参数：${names}';
  @override
  String get generationFailed => '生成失败';
  @override
  String get textPlaceholder => '输入要说的话';
  @override
  String characters({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '${n} 字',
      );
  @override
  String get clearText => '清空';
  @override
  String get cancelling => '正在取消';
  @override
  String get generate => '生成';
  @override
  String elapsed({required Object seconds}) => '正在生成，已用 ${seconds} 秒';
  @override
  String loadingModel({required Object seconds}) =>
      '正在加载模型，已用 ${seconds} 秒。第一次可能要几分钟。';
  @override
  String get allResults => '查看全部';
}

// Path: params
class _Translations$params$zh_CN extends Translations$params$en {
  _Translations$params$zh_CN._(TranslationsZhCn root)
    : this._root = root,
      super.internal(root);

  final TranslationsZhCn _root; // ignore: unused_field

  // Translations
  @override
  String get unsupportedReference => '当前引擎版本不支持让训练出的声音参考录音的语气';
  @override
  String incompatible({required Object fields}) => '这些设置已失效，请重新选择：${fields}';
  @override
  String get title => '参数';
  @override
  String get refresh => '刷新参数和声音库';
  @override
  String get refreshed => '参数列表已刷新';
  @override
  String get resetAll => '恢复默认';
  @override
  String get allReset => '已全部恢复默认';
  @override
  String get waiting => '这个引擎的参数要在它启动后才能看到';
  @override
  String get waitingHint => '点「生成」会自动启动它。';
  @override
  String get none => '该引擎没有可调参数';
  @override
  String get presets => '预设';
  @override
  String get applyPreset => '应用预设';
  @override
  String presetApplied({required Object name}) => '已应用预设「${name}」';
  @override
  String get deletePreset => '删除预设';
  @override
  String presetDeleted({required Object name}) => '已删除预设「${name}」';
  @override
  String get saveAsPreset => '保存当前参数为预设';
  @override
  String get savePreset => '保存预设';
  @override
  String get presetName => '预设名称';
  @override
  String presetUpdated({required Object name}) => '已更新预设「${name}」';
  @override
  String presetSaved({required Object name}) => '已保存预设「${name}」';
  @override
  String advanced({required Object count}) => '高级参数 · ${count}';
  @override
  String get resetOne => '恢复默认';
  @override
  String get autoOn => '当前由引擎决定，点击改为手动';
  @override
  String get autoOff => '交给引擎决定';
  @override
  String get auto => '自动';
  @override
  String get preview => '试听';
  @override
  String get chooseFolder => '选择文件夹';
  @override
  String get chooseFile => '选择文件';
  @override
  String get noAsset => '不使用';
  @override
  String get notInLibrary => '不在声音库中';
  @override
  String get noReferences => '还没有录音。点旁边的麦克风按钮选一段。';
  @override
  String get noAssets => '声音库里还没有这类声音。';
  @override
  String get required => '必填';
  @override
  String tooSmall({required Object min}) => '不能小于 ${min}';
  @override
  String tooLarge({required Object max}) => '不能大于 ${max}';
  @override
  String get notNumber => '需要数字';
  @override
  String get chooseAgain => '请重新选择';
  @override
  String get chooseRecording => '选择录音…';
}

// Path: engines
class _Translations$engines$zh_CN extends Translations$engines$en {
  _Translations$engines$zh_CN._(TranslationsZhCn root)
    : this._root = root,
      super.internal(root);

  final TranslationsZhCn _root; // ignore: unused_field

  // Translations
  @override
  String get notStarted => '未启动';
  @override
  String get starting => '启动中';
  @override
  String get generating => '生成中';
  @override
  String get ready => '就绪';
  @override
  String get stopping => '停止中';
  @override
  String get stopBusyTitle => '停止正在使用的引擎？';
  @override
  String stopBusyMessage({required Object names}) =>
      '${names} 正在生成或有排队的请求。已达到同时运行的引擎上限，启动此引擎会停止它，并取消这些请求。';
  @override
  String get stopAndStart => '停止并启动';
  @override
  String get rescanned => '已重新扫描引擎目录';
  @override
  String scanProblems({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '有 ${n} 个引擎文件夹无法读取',
      );
  @override
  String title({required Object count}) => '引擎 · ${count}';
  @override
  String listFailed({required Object error}) => '读取引擎列表失败：${error}';
  @override
  String get reading => '正在读取引擎';
  @override
  String get noneFound => '没有找到引擎';
  @override
  String get noneFoundHint =>
      '软件文件可能不完整。请重新解压完整的安装包；自己添加的引擎要放进引擎文件夹，每个引擎一个子文件夹。';
  @override
  String get select => '选择一个引擎';
  @override
  String get launchSettings => '启动设置';
  @override
  String get restartToApply => '改动在重启引擎后生效';
  @override
  String get process => '进程';
  @override
  String get weightPrecision => '权重精度';
  @override
  String get pluginFolder => '引擎文件夹';
  @override
  String get homepage => '主页';
  @override
  String get restart => '重启';
  @override
  String get stop => '停止';
  @override
  String get start => '启动引擎';
  @override
  String get runMode => '运行方式';
  @override
  String get mode => '模式';
  @override
  String get managed => '由 TTS Studio 运行';
  @override
  String get external => '连接别处的服务';
  @override
  String get managedHint => '由 TTS Studio 启动和停止，退出软件时一并结束。';
  @override
  String get externalHint => '连接一个已经在运行、使用相同接口的服务。';
  @override
  String get serviceUrl => '服务地址';
  @override
  String get autoStart => '随 TTS Studio 启动';
  @override
  String get autoStartHint => '打开软件时自动启动这个引擎。';
  @override
  String get onDemand => '收到请求时启动';
  @override
  String get onDemandHint => '其他软件需要配音而引擎没有运行时，自动启动它。已达到同时运行上限时请求失败，不会停止其他引擎。';
  @override
  String get log => '引擎日志';
  @override
  late final _Translations$engines$problem$zh_CN problem =
      _Translations$engines$problem$zh_CN._(_root);
  @override
  String get scanProblemsHint => '它们缺少文件或内容有误，已跳过。详细原因在「日志」里。';
  @override
  String get runtimeInfo => '运行信息';
}

// Path: library
class _Translations$library$zh_CN extends Translations$library$en {
  _Translations$library$zh_CN._(TranslationsZhCn root)
    : this._root = root,
      super.internal(root);

  final TranslationsZhCn _root; // ignore: unused_field

  // Translations
  @override
  String get kindReference => '录音';
  @override
  String get kindQwen3Voice => 'Qwen3 声音';
  @override
  String get kindIrodoriLora => 'Irodori 声音';
  @override
  String get kindSpeakerEmbedding => '说话人特征';
  @override
  String get kindGptCondition => 'IndexTTS 声音（条件向量）';
  @override
  String get kindS2melLora => 'IndexTTS 声音（LoRA）';
  @override
  String get unspecified => '自动';
  @override
  String get chinese => '中文';
  @override
  String get japanese => '日语';
  @override
  String get english => '英语';
  @override
  String get korean => '韩语';
  @override
  String get german => '德语';
  @override
  String get french => '法语';
  @override
  String get russian => '俄语';
  @override
  String get portuguese => '葡萄牙语';
  @override
  String get spanish => '西班牙语';
  @override
  String get italian => '意大利语';
  @override
  String get importReference => '录音（手机录音、MP3、WAV 等）…';
  @override
  String get importTitle => '导入录音';
  @override
  String get type => '类型';
  @override
  String get allTypes => '全部类型';
  @override
  String get allEngines => '全部引擎';
  @override
  String get openFolder => '打开声音库文件夹';
  @override
  String get import => '导入';
  @override
  String readFailed({required Object error}) => '无法读取声音库。${error}';
  @override
  String get reading => '正在读取声音库';
  @override
  String get empty => '声音库还是空的';
  @override
  String get emptyHint => '从训练项目导入声音，或加入一段录音。也可以把录音拖到这里。';
  @override
  String unreadable({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '有 ${n} 个文件夹无法读取',
      );
  @override
  String get noMatches => '没有符合筛选条件的声音或录音';
  @override
  String deleted({required Object name}) => '已删除「${name}」';
  @override
  String get openInExplorer => '在资源管理器中打开';
  @override
  String imported({required Object name}) => '已导入「${name}」';
  @override
  String get name => '名称';
  @override
  String get referenceText => '录音里说的话';
  @override
  String get referenceTextHelp => '照录音逐字填写，声音会更像。不填也能用；要让它说另一种语言时，建议不填。';
  @override
  String get language => '语言';
  @override
  String get unreadableHint => '文件夹里的内容不完整，已跳过。详细原因在「日志」里。';
  @override
  String get deleteVoice => '删除声音';
  @override
  String get deleteRecording => '删除录音';
  @override
  String deleteVoiceMessage({required Object name}) =>
      '从 TTS Studio 中删除「${name}」？只删除软件里的副本，训练文件夹里的原文件不受影响。';
  @override
  String deleteRecordingMessage({required Object name}) =>
      '从 TTS Studio 中删除「${name}」？只删除软件里的副本，你选择的原文件不受影响。';
  @override
  String get nameRequired => '请填写名称';
  @override
  String recordingLength({required Object seconds}) => '时长 ${seconds} 秒';
  @override
  String recordingLong({required Object seconds, required Object kept}) =>
      '这段录音 ${seconds} 秒，建议 3 到 15 秒。已先选取前 ${kept} 秒，可以改成别的一段再试听。';
  @override
  String recordingShort({required Object seconds}) =>
      '这段录音只有 ${seconds} 秒，建议 3 到 15 秒，太短会不够像。';
  @override
  String get readingRecording => '正在读取录音';
  @override
  String selectedLength({required Object seconds}) => '已选 ${seconds} 秒';
  @override
  String get dropRecording => '松开鼠标，导入这段录音';
  @override
  String dropUnsupported({required Object formats}) =>
      '不能用这个文件。请拖入一段录音，支持 ${formats}。';
  @override
  String get chooseAnother => '换一段录音…';
}

// Path: models
class _Translations$models$zh_CN extends Translations$models$en {
  _Translations$models$zh_CN._(TranslationsZhCn root)
    : this._root = root,
      super.internal(root);

  final TranslationsZhCn _root; // ignore: unused_field

  // Translations
  @override
  String get title => '模型';
  @override
  String get subtitle => '语音底模，下载后就能合成';
  @override
  String get reading => '正在检查模型';
  @override
  String readFailed({required Object error}) => '检查模型失败：${error}';
  @override
  String get source => '下载源';
  @override
  String get sourceAuto => '自动';
  @override
  String get sourceAutoHint => '优先用魔搭，连不上时自动换另一个';
  @override
  String size({required Object download, required Object disk}) =>
      '下载 ${download} · 安装需要 ${disk} 可用空间';
  @override
  String installedSize({required Object size}) => '占用 ${size}';
  @override
  String get install => '下载并安装';
  @override
  String get resume => '继续';
  @override
  String get pause => '暂停';
  @override
  String get cancel => '取消安装';
  @override
  String get keepInstalling => '继续安装';
  @override
  String get cancelTitle => '取消安装？';
  @override
  String cancelMessage({required Object size}) =>
      '已下载的 ${size} 会被删除。想以后接着下载，请选「暂停」。';
  @override
  String get retry => '重试';
  @override
  String get use => '使用';
  @override
  String get inUse => '正在使用';
  @override
  String get ready => '已安装';
  @override
  String usedRestart({required Object name}) => '已改用 ${name}，重新启动引擎后生效';
  @override
  String installed({required Object name}) => '${name} 已安装';
  @override
  String get queued => '排队中，等前一个模型装好';
  @override
  String downloading({
    required Object done,
    required Object total,
    required Object source,
  }) => '正在下载 ${done} / ${total}（${source}）';
  @override
  String get connecting => '正在连接下载源';
  @override
  String speed({required Object speed}) => '${speed}/s';
  @override
  String minutesLeft({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '约 ${n} 分钟',
      );
  @override
  String get underMinute => '不到 1 分钟';
  @override
  String get verifying => '正在校验下载的文件';
  @override
  String get converting => '正在转换成可用的模型';
  @override
  String get checking => '正在检查成品';
  @override
  String paused({required Object done, required Object total}) =>
      '已暂停，已下载 ${done} / ${total}';
  @override
  String get damaged => '文件不完整或已损坏';
  @override
  String get damagedHint => '请在文件夹中删除或移走它，再重新安装。';
  @override
  String get showFile => '打开所在文件夹';
  @override
  String get existing => '使用已有的模型文件';
  @override
  String get existingHint => '自己下载或从别处复制来的 GGUF 文件也能用。';
  @override
  String get chooseFile => '选择文件…';
  @override
  String current({required Object name}) => '正在使用：${name}';
  @override
  String get yourFile => '正在使用你选择的文件';
  @override
  String get useDownloaded => '改用下载版';
  @override
  String get chooseExisting => '选择已有的模型文件…';
  @override
  String userFile({required Object name}) => '${name}（你选择的文件）';
}

// Path: problem
class _Translations$problem$zh_CN extends Translations$problem$en {
  _Translations$problem$zh_CN._(TranslationsZhCn root)
    : this._root = root,
      super.internal(root);

  final TranslationsZhCn _root; // ignore: unused_field

  // Translations
  @override
  String get cancelled => '已取消。';
  @override
  String notFound({required Object detail}) =>
      '找不到文件或文件夹：${detail}。它可能已被移动或删除，请重新选择。';
  @override
  String permissionDenied({required Object detail}) =>
      'Windows 不允许访问：${detail}。请换一个位置，或检查文件夹权限。';
  @override
  String diskFull({required Object needed, required Object available}) =>
      '磁盘空间不足：需要 ${needed}，只剩 ${available}。请清理磁盘后点「继续」。';
  @override
  String get diskFullPlain => '磁盘空间不足。请清理磁盘后重试。';
  @override
  String get network => '连不上下载源。请检查网络后点「继续」，已下载的部分会保留；也可以在「模型」页换一个下载源。';
  @override
  String sourceChanged({required Object detail}) =>
      '下载源上的 ${detail} 已被改动或移除。请换一个下载源，或更新 TTS Studio。';
  @override
  String hashMismatch({required Object detail}) =>
      '${detail} 下载后校验不一致，已丢弃。请重试；仍然失败时换一个下载源。';
  @override
  String modelFileExists({required Object detail}) =>
      '已经有同名文件：${detail}。为了不覆盖它，请先移走或改名。';
  @override
  String converterMissing({required Object detail}) =>
      '软件缺少转换程序：${detail}。请重新解压完整的安装包。';
  @override
  String conversionFailed({required Object detail}) =>
      '模型转换失败：${detail}。请重试；仍然失败时取消安装后重新下载。';
  @override
  String notAModel({required Object detail}) =>
      '${detail} 不是 GGUF 模型文件。请选择扩展名为 .gguf 的模型，或在「模型」页下载。';
  @override
  String foreignModel({required Object detail}) =>
      '${detail} 是为别的程序制作的模型，这里用不了。请选择本软件下载的模型。';
  @override
  String incompleteModel({required Object detail}) =>
      '${detail} 不完整，可能没有下载完。请重新下载。';
  @override
  String wrongEngine({required Object detail}) =>
      '这个模型属于另一个引擎：${detail}。请到对应的引擎下选择。';
  @override
  String unusableVariant({required Object detail}) =>
      '不支持这个版本的模型：${detail}。请在「模型」页安装列出的版本。';
  @override
  String missingFile({required Object detail}) =>
      '缺少文件 ${detail}。请选择训练软件保存的完整文件夹。';
  @override
  String missingSpeakerEmbedding({required Object detail}) =>
      '缺少 ${detail}。这个文件记录了说话人的声音，少了它无法还原。可以用训练项目的环境重新提取。';
  @override
  String damagedFile({required Object detail}) =>
      '${detail} 已损坏或不完整。请换一个检查点，或重新复制。';
  @override
  String incompleteCheckpoint({required Object detail}) =>
      '这个检查点没有保存完整（${detail}），可能是训练中途断了。请选另一个。';
  @override
  String get fullModel => '这是完整微调的模型，目前不支持。请用 LoRA 方式训练后再导入。';
  @override
  String get baseModelFolder => '这是原版底模，不是训练结果。请选择保存训练结果的文件夹。';
  @override
  String unsupportedVersion({required Object detail}) =>
      '它是用 ${detail} 训练的，本软件不支持这个版本。请在支持的模型上重新训练。';
  @override
  String unknownLora({required Object detail}) =>
      '${detail} 不是本软件支持的声音。请确认选的是 Qwen3-TTS、IndexTTS 或 Irodori-TTS 的训练结果（LoRA）。';
  @override
  String notTrainingResult({required Object detail}) =>
      '这里没有能识别的训练结果：${detail}。请选择训练软件保存结果的文件夹，或它的上级文件夹。';
  @override
  String baseMismatch({required Object detail}) =>
      '底模对不上：从文件看，它属于 ${detail}。请改选这个模型。';
  @override
  String structureMismatch({required Object detail}) =>
      '文件结构与 ${detail} 不符，请选择训练时实际使用的模型。';
  @override
  String invalidConfig({required Object detail}) =>
      '配置内容有问题：${detail}。请换一个检查点，或重新复制整个文件夹。';
  @override
  String invalidScale({required Object detail}) => '声音强度要在 0 到 ${detail} 之间。';
  @override
  String pytorchFormat({required Object detail}) =>
      '${detail} 是 PyTorch 格式，需要先用训练项目的环境导出。';
  @override
  String pythonUnusable({required Object detail}) =>
      '这个 Python 无法运行：${detail}。它可能已被移动或删除，请另选一个。';
  @override
  String pythonTooOld({required Object detail}) =>
      '版本太旧：${detail}。需要 Python 3.8 和 PyTorch 1.13 以上，请另选一个环境。';
  @override
  String modulesMissing({required Object detail}) =>
      '这个环境缺少 ${detail}。请选择训练时使用的环境；本软件不会往里面安装任何东西。';
  @override
  String unsafePytorchFile({required Object detail}) =>
      '${detail} 里除了权重还有别的内容，为安全起见没有打开。请在训练软件里改存为 safetensors 格式，或换一个检查点。';
  @override
  String baseFolderUnusable({required Object detail}) =>
      '这个文件夹不是 Qwen3-TTS 的原版 Base 模型：${detail}。请选择训练时用的 Base 模型文件夹。';
  @override
  String audioUnusable({required Object detail}) =>
      '这段音频无法使用：${detail}。请选择训练时用的 WAV 录音。';
  @override
  String exportFailed({required Object detail}) =>
      '导出失败：${detail}。请换一个 Python 环境重试；完整信息在 user/logs 文件夹中。';
  @override
  String modelNotInstalled({required Object detail}) =>
      '还没有安装这个模型，找不到文件：${detail}。请下载它，或选择电脑里已有的模型文件。';
  @override
  String get outOfMemory => '显存不足。请关闭正在使用显卡的其他程序后重试，或改用更省显存的设置。';
  @override
  String get driverOutdated =>
      '显卡驱动版本太旧，引擎用不了显卡，只能用 CPU 或无法启动。请更新 NVIDIA 驱动，然后重新启动引擎。';
  @override
  String get gpuUnavailable =>
      '引擎用不了设置里选择的显卡。请把设备改为「自动」；没有可用的 NVIDIA 显卡时会用 CPU，速度较慢。';
  @override
  String get precisionUnsupported =>
      '这张显卡不支持所选的精度（BF16 和 TF32 需要 RTX 30 系及以后的显卡）。可以恢复默认精度后再启动。';
  @override
  String voiceMismatch({required Object detail}) =>
      '声音和底模不匹配：这个声音是用 ${detail} 训练的。请在「模型」页把引擎换成这个底模，或改选别的声音。';
  @override
  String get voiceMismatchPlain =>
      '声音和底模不匹配：这个声音是用另一种底模训练的。请在「模型」页换成对应的底模，或改选别的声音。';
  @override
  String portInUse({required Object detail}) =>
      '端口被占用：${detail} 正被其他程序使用，或被 Windows 保留。请换一个端口，或关闭那个程序后重试。';
  @override
  String get other => '没有成功。请重试；如果还是这样，点左下角的「日志」查看详细信息。';
  @override
  String get engineMissing =>
      '软件文件不完整，缺少语音引擎。可能被杀毒软件删除了。请重新解压安装包；如果还是这样，把软件文件夹加入杀毒软件的信任列表。';
  @override
  String get engineExited => '语音引擎意外退出了。请重试；如果还是这样，先关闭其他占用显卡或内存的程序。详细信息在「日志」里。';
  @override
  String get engineTimeout => '语音引擎一直没有准备好。请重试；如果还是这样，先关闭其他占用显卡或内存的程序。';
  @override
  String get engineUnreachable => '连不上你填写的语音服务。请确认那个服务正在运行，再检查「引擎」页的服务地址。';
  @override
  String get audioUnsupported => '打不开这种录音格式。请在录音软件里另存为 MP3、M4A 或 WAV，再选择一次。';
  @override
  String get audioUnreadable => '这个文件无法读取，可能已损坏。请换一段录音。';
}

// Path: training
class _Translations$training$zh_CN extends Translations$training$en {
  _Translations$training$zh_CN._(TranslationsZhCn root)
    : this._root = root,
      super.internal(root);

  final TranslationsZhCn _root; // ignore: unused_field

  // Translations
  @override
  String get fromProject => '从训练项目导入…';
  @override
  String get fromFile => '从文件导入（.zip、.safetensors）…';
  @override
  String get chooseProject => '选择训练项目或输出文件夹';
  @override
  String get chooseFile => '选择声音文件';
  @override
  String get title => '导入训练好的声音';
  @override
  String get scanning => '正在查找训练结果';
  @override
  String get scanningHint => '只读取文件，不会改动原项目。';
  @override
  String get empty => '没有找到训练结果';
  @override
  String get emptyHint =>
      '支持 Irodori-TTS、Qwen3-TTS 的 LoRA，以及 IndexTTS 的 LoRA 和条件向量。请确认选的是训练输出所在的文件夹；完整微调的模型不支持。';
  @override
  String get chooseAgain => '换一个文件夹';
  @override
  String unreadable({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '有 ${n} 个文件夹没有读取权限，已跳过',
      );
  @override
  String get hint => '勾选要导入的声音。同一次训练可以多选几个，导入后试听比较。';
  @override
  String importSelected({required Object n}) => '导入 ${n} 个';
  @override
  String get finalStage => '最终版';
  @override
  String get saved => '已保存的声音';
  @override
  String get best => '最佳';
  @override
  String bestStep({required Object n}) => '最佳（第 ${n} 步）';
  @override
  String step({required Object n}) => '第 ${n} 步';
  @override
  String epoch({required Object n}) => '第 ${n} 轮';
  @override
  String get kindVoice => '声音（LoRA）';
  @override
  String get kindSpeaker => '说话人特征';
  @override
  String get kindCondition => '声音（条件向量）';
  @override
  String get base => '底模';
  @override
  String get baseQuestion => '训练时用的是哪个模型？';
  @override
  String get baseUnknown => '文件里没有写明训练时用的模型，需要你来选择';
  @override
  String get chooseBase => '选择底模';
  @override
  String get evidenceConfig => '来自训练配置';
  @override
  String get evidenceRecord => '来自声音的记录';
  @override
  String get evidenceTensors => '根据模型结构判断';
  @override
  String get evidenceUser => '由你选择';
  @override
  String get stateImported => '已在声音库中';
  @override
  String get adjust => '调整';
  @override
  String adjustTitle({required Object name}) => '调整「${name}」';
  @override
  String get name => '名称';
  @override
  String get strength => '声音强度';
  @override
  String get strengthHelp => '声音不像时调高，发音不清或失真时调低。以后也能在合成页调整。';
  @override
  String get done => '完成';
  @override
  String get export => '使用该项目的环境导出';
  @override
  String exportTitle({required Object name}) => '导出「${name}」';
  @override
  String get exportAdapter => '它的权重是 PyTorch 格式，需要借用训练时的 Python 环境转换一次。';
  @override
  String get exportSpeaker => '它缺少说话人的声音特征，需要用训练时的录音重新提取。';
  @override
  String get exportPromise => '运行的是 TTS Studio 自带的脚本，不会安装任何东西，也不会改动训练项目。';
  @override
  String get python => 'Python 环境';
  @override
  String get pythonNone => '没有在文件夹里找到，请选择 python.exe';
  @override
  String get choosePython => '选择 python.exe…';
  @override
  String get pythonChecking => '正在检查这个环境';
  @override
  String get baseFolder => 'Qwen3-TTS 原版 Base 模型文件夹';
  @override
  String get baseFolderHelp => '训练时用的那个，里面有 config.json 和 model.safetensors。';
  @override
  String get audio => '训练时用的录音';
  @override
  String get audioHelp => '换成别的录音，声音会变。';
  @override
  String get notChosen => '未选择';
  @override
  String get startExport => '开始导出';
  @override
  String get exporting => '正在导出，可能需要一两分钟';
  @override
  String get exported => '导出完成，可以导入了';
  @override
  String get hintSingle => '已选好最终版，直接导入即可；也可以多选几个，导入后试听比较。';
  @override
  String get selectAll => '全选';
  @override
  String get selectNone => '全不选';
}

// Path: guide
class _Translations$guide$zh_CN extends Translations$guide$en {
  _Translations$guide$zh_CN._(TranslationsZhCn root)
    : this._root = root,
      super.internal(root);

  final TranslationsZhCn _root; // ignore: unused_field

  // Translations
  @override
  String get title => '第一次出声';
  @override
  String get skip => '跳过引导';
  @override
  String get tutorial => '使用教程';
  @override
  String get tutorialChinese => '使用教程';
  @override
  String get tutorialHint => '在浏览器中打开';
  @override
  String get reopen => '首次使用引导';
  @override
  String get reopenHint => '重新打开准备模型、添加声音和试听的三步引导';
  @override
  String get open => '打开';
  @override
  String get stepModel => '准备模型';
  @override
  String get stepVoice => '添加声音';
  @override
  String get stepListen => '试听';
  @override
  String get purpose => '你手上有什么？';
  @override
  String get trained => '我有训练好的声音';
  @override
  String get trainedHint => '用别的软件训练出来的声音（LoRA）';
  @override
  String get recording => '我只有一段录音';
  @override
  String get recordingHint => '模仿录音里的声音，不用训练。手机录音就可以';
  @override
  String get nothing =>
      '还没有录音，也没有训练好的声音？用手机录一段 3 到 15 秒、只有一个人说话的清晰录音，传到电脑上再回来继续。';
  @override
  String get modelTrained => '训练时用的是哪个模型？';
  @override
  String get modelRecording => '选择一个模型';
  @override
  String get modelUnknown => '不确定？先选择训练文件夹，软件会尽量从文件里读出来。';
  @override
  String get identify => '从训练文件夹识别';
  @override
  String get recommended => '推荐';
  @override
  String get emotion => '可以单独控制情感';
  @override
  String noDownload({required Object name}) =>
      '软件内暂时不能下载 ${name}，请选择你已有的 GGUF 文件。';
  @override
  String get voiceTrained => '选择训练项目的文件夹，勾选要用的声音。';
  @override
  String get voiceChosen => '使用的声音';
  @override
  String get importVoice => '从训练项目导入…';
  @override
  String get importFile => '从文件导入…';
  @override
  String get choose => '请选择';
  @override
  String get noneYet => '还没有添加';
  @override
  String get reference => '录音';
  @override
  String get referenceHint =>
      '选一段 3 到 15 秒、只有一个人说话的清晰录音。手机录音、MP3、WAV 都可以，也可以直接拖进窗口。';
  @override
  String get indexReference => 'IndexTTS 即使用了训练好的声音，也需要一段录音。';
  @override
  String get addReference => '选择录音…';
  @override
  String get text => '要说的话';
  @override
  String get listen => '生成并试听';
  @override
  String get listenHint => '第一次要加载模型，可能要几分钟。';
  @override
  String get generating => '正在生成';
  @override
  String get success => '成功了！以后在「合成」页输入文字就能生成。';
  @override
  String get finish => '开始使用';
  @override
  String get needModel => '先完成第 1 步';
  @override
  String get needVoice => '先完成第 2 步';
  @override
  String get engineMissing => '软件文件不完整，缺少对应的语音引擎。请重新解压安装包。';
  @override
  String get sampleZh => '你好，很高兴认识你。今天天气不错，我们一起出去走走吧。';
  @override
  String get sampleJa => 'こんにちは。今日はとてもいい天気ですね。一緒に散歩に行きましょう。';
  @override
  String get sampleEn =>
      'Hello, nice to meet you. The weather is lovely today, so let\'s go for a walk.';
  @override
  String get change => '更改';
  @override
  String get next => '下一步';
  @override
  String usingVoice({required Object name}) => '正在使用「${name}」，可在上方更换。';
  @override
  String get regenerate => '再生成一次';
  @override
  String get lighter => '占用更少显存，电脑配置一般时选它';
  @override
  String stepDone({required Object step, required Object value}) =>
      '${step}：${value}';
  @override
  String voiceAndRecording({
    required Object voice,
    required Object recording,
  }) => '${voice}，录音「${recording}」';
}

// Path: history
class _Translations$history$zh_CN extends Translations$history$en {
  _Translations$history$zh_CN._(TranslationsZhCn root)
    : this._root = root,
      super.internal(root);

  final TranslationsZhCn _root; // ignore: unused_field

  // Translations
  @override
  String get searchPlaceholder => '搜索文本或引擎';
  @override
  String get source => '来源';
  @override
  String get all => '全部';
  @override
  String get manual => '手动';
  @override
  String readFailed({required Object error}) => '读取生成记录失败：${error}';
  @override
  String get reading => '正在读取生成记录';
  @override
  String get empty => '还没有生成记录';
  @override
  String get emptyHint => '手动合成、剪映配音和 API 生成的音频都会保存在这里。';
  @override
  String summary({required num n, required Object duration}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '${n} 条 · 共 ${duration}',
      );
  @override
  String date({
    required Object month,
    required Object day,
    required Object time,
  }) => '${month}月${day}日 ${time}';
  @override
  String get deleteTitle => '删除这条记录？';
  @override
  String get deleteMessage => '记录和它的音频文件会被永久删除，无法撤销。';
  @override
  String get deleted => '已删除记录';
  @override
  String deleteFailed({required Object error}) => '删除失败：${error}';
  @override
  String elapsed({required Object seconds}) => '用时 ${seconds}s';
  @override
  String seed({required Object seed}) => '种子 ${seed}';
  @override
  String get reuse => '再次编辑';
  @override
  String get waveform => '波形';
  @override
  String get hideDetails => '收起详情';
  @override
  String get details => '详情';
  @override
  String get saveRecording => '存为录音';
  @override
  String get openFolder => '打开文件夹';
  @override
  String get copyJson => '复制 JSON';
  @override
  String get jsonCopied => '已复制 JSON';
  @override
  String get warning => '引擎提示这段声音可能不完整或不符合设置，请听一遍确认。原文在「详情」里。';
  @override
  String get yes => '是';
  @override
  String get no => '否';
  @override
  String get auto => '自动';
  @override
  late final _Translations$history$fields$zh_CN fields =
      _Translations$history$fields$zh_CN._(_root);
}

// Path: jianying
class _Translations$jianying$zh_CN extends Translations$jianying$en {
  _Translations$jianying$zh_CN._(TranslationsZhCn root)
    : this._root = root,
      super.internal(root);

  final TranslationsZhCn _root; // ignore: unused_field

  // Translations
  @override
  String get title => '剪映配音';
  @override
  String get intro => '剪映「文本朗读」生成时改用本地引擎：任选一个朗读音色，实际的声音与参数由下方设置决定。';
  @override
  String get stepGateway => '服务运行中';
  @override
  String get stepEngine => '配音引擎就绪';
  @override
  String get stepInjected => '剪映已注入';
  @override
  String get interface => '接口';
  @override
  String get stopGateway => '停止服务';
  @override
  String get startGateway => '启动服务';
  @override
  String get injected => '已注入';
  @override
  String get injecting => '注入中';
  @override
  String get unresponsive => '无响应';
  @override
  String get offline => '未连接';
  @override
  String get injection => '剪映注入';
  @override
  String get process => '剪映进程';
  @override
  String get port => '网关端口';
  @override
  String get reinject => '重新注入';
  @override
  String get inject => '注入剪映';
  @override
  String get voiceEngine => '配音引擎';
  @override
  String get saveHistory => '保存到历史';
  @override
  String get saveHistoryHint => '剪映生成的音频也记录到历史页，便于回听和复用。';
  @override
  String get chooseEngine => '先选择一个引擎。';
  @override
  String get engineRequired => '引擎就绪后才能编辑参数。引擎未运行时，剪映任务会失败，除非在引擎页打开了「收到请求时启动」。';
  @override
  String get voiceSettings => '配音设置';
  @override
  String get useDraft => '使用合成页参数';
  @override
  String get draftMismatch => '合成页选的不是这个引擎，先在合成页切换到它';
  @override
  String get draftApplied => '已使用合成页参数';
  @override
  String get defaultsApplied => '已恢复默认参数';
  @override
  String get failed => '没有连上剪映。请关闭剪映后重新打开，再点「注入剪映」。';
}

// Path: settings
class _Translations$settings$zh_CN extends Translations$settings$en {
  _Translations$settings$zh_CN._(TranslationsZhCn root)
    : this._root = root,
      super.internal(root);

  final TranslationsZhCn _root; // ignore: unused_field

  // Translations
  @override
  String get appearance => '外观';
  @override
  String get gateway => '供其他软件调用';
  @override
  String get engines => '引擎';
  @override
  String get directories => '目录';
  @override
  String get title => '设置';
  @override
  String get unreadableTitle => '设置文件无法读取';
  @override
  String get unreadableMessage =>
      '当前使用默认值；下次修改设置时会覆盖它。需要保留旧内容，请先把它复制出来。详细原因在「日志」里。';
  @override
  String get language => '语言';
  @override
  String get languageSystem => '跟随系统';
  @override
  String get displayMode => '显示模式';
  @override
  String get followSystem => '跟随系统';
  @override
  String get light => '浅色';
  @override
  String get dark => '深色';
  @override
  String get tone => '色调';
  @override
  String get neutral => '中性';
  @override
  String get cool => '冷色';
  @override
  String get warm => '暖色';
  @override
  String get followSystemLight => '跟随系统时使用中性色调；正在编辑浅色模式的强调色。';
  @override
  String get followSystemDark => '跟随系统时使用中性色调；正在编辑深色模式的强调色。';
  @override
  String get lightAccent => '浅色强调色';
  @override
  String get darkAccent => '深色强调色';
  @override
  String get accentPink => '粉色';
  @override
  String get accentBlue => '蓝色';
  @override
  String get accentTeal => '青色';
  @override
  String get accentPurple => '紫色';
  @override
  String get accentAmber => '琥珀';
  @override
  String get accentOrange => '橙色';
  @override
  String get custom => '自定义';
  @override
  String get currentColor => '当前颜色';
  @override
  String defaultColor({required Object hex}) => '#${hex} · 默认';
  @override
  String get micaBlocked => '系统已关闭透明效果，窗口暂不显示 Mica。';
  @override
  String get windowBackground => '窗口背景';
  @override
  String get invalidHex => '请输入 6 位十六进制颜色，例如 #FF5C9A';
  @override
  String get weakContrast => '这个颜色的对比度偏低，文字可能不够清晰';
  @override
  String get tooLight => '这个颜色在浅色模式下太浅，无法使用';
  @override
  String get tooDark => '这个颜色在深色模式下太深，无法使用';
  @override
  String get customLight => '自定义浅色强调色';
  @override
  String get customDark => '自定义深色强调色';
  @override
  String get useDefault => '使用默认';
  @override
  String get applyAnyway => '仍然应用';
  @override
  String get preview => '预览';
  @override
  String get buttonPreview => '按钮预览';
  @override
  String get hue => '色相';
  @override
  String get saturation => '饱和度';
  @override
  String get brightness => '亮度';
  @override
  String get restartToApply => '已保存，重启服务后生效';
  @override
  String get restartNow => '立即重启';
  @override
  String get gatewayFooter => '修改后要重启这项服务才生效。选「局域网」后，同一网络里的其他设备也能使用。';
  @override
  String get listenAddress => '监听地址';
  @override
  String get localOnly => '仅本机 (127.0.0.1)';
  @override
  String get lan => '局域网 (0.0.0.0)';
  @override
  String get port => '端口';
  @override
  String get gatewayAutoStart => '随 TTS Studio 启动';
  @override
  String get gatewayHint =>
      '其他软件可以通过这个地址用 TTS Studio 生成语音（HTTP 接口 POST /tts），剪映也从这里走。不需要时可以不管它。';
  @override
  String get status => '当前状态';
  @override
  String get copyAddress => '复制地址';
  @override
  String get addressCopied => '已复制地址';
  @override
  String get limitFooter => '0 表示不限制。达到上限时，手动启动会停止其他引擎（正在使用时先确认）；由请求触发的启动则失败。';
  @override
  String get runningLimit => '同时运行的引擎上限';
  @override
  String get trimFooter =>
      '对合成页、网关和剪映的所有结果生效：去掉开头和结尾低于峰值 1%（约 −40 dB）的静音，两端各保留 0.1 秒。历史和剪映里保存的都是裁剪后的音频。';
  @override
  String get trimSilence => '裁剪首尾静音';
  @override
  String relativePaths({required Object dir}) => '相对路径以软件文件夹为准：${dir}';
  @override
  String get outputDir => '音频输出目录';
  @override
  String get outputDirHelp => '每条生成结果保存为 WAV 和同名 JSON 记录。';
  @override
  String get assetDir => '声音库文件夹';
  @override
  String get assetDirHelp => '声音和录音都保存在这里，每个一个子文件夹。';
  @override
  String get engineDirs => '引擎目录';
  @override
  String get engineDirsHelp => '扫描这些目录下含 engine.json 的子文件夹，多个目录用分号分隔。';
  @override
  String get settingsFile => '设置文件';
  @override
  String get showSettingsFile => '打开设置文件位置';
  @override
  String get otherPort => '换一个端口';
  @override
  String portChanged({required Object port}) =>
      '已改用端口 ${port}。填过旧地址的软件需要改成新地址。';
  @override
  String get general => '常规';
}

// Path: production
class _Translations$production$zh_CN extends Translations$production$en {
  _Translations$production$zh_CN._(TranslationsZhCn root)
    : this._root = root,
      super.internal(root);

  final TranslationsZhCn _root; // ignore: unused_field

  // Translations
  @override
  String get alignHint =>
      '指定 Whisper 后，检查项目录音会为未锁定且没有手动切点的多句段落建议字幕分界。点击秒数试听；仅主动采用后才改变导出。';
  @override
  String get readyCuts => '可采用的字幕对齐建议';
  @override
  String get verifyCuts => '低置信度，请试听并手动设置分界';
  @override
  String get activeCuts => '字幕分界：';
  @override
  String get cutHints => '建议分界：';
  @override
  String get acceptCuts => '采用字幕分界';
  @override
  String get acceptBatch => '采用全部高置信度分界';
  @override
  String get selectReview => '选中待复核段落';
  @override
  String get preview => '预览分段';
  @override
  String get continuity => '跨段续写（Qwen 实验）';
  @override
  String get codesMode => '复用编码';
  @override
  String get audioMode => '重编码录音';
  @override
  String get continuityHint =>
      '按脚本顺序生成，保留固定参考，只借同角色上一段（单块、最多 8 秒）。旧录音、异常段、空行或场景起点不继承；后文仅供连听。';
  @override
  String get sceneStart => '从这里重置前文';
  @override
  String get independentOnce => '本次不用前文';
  @override
  String get codesUsed => '已复用前段编码';
  @override
  String get audioUsed => '已重编码前段录音';
  @override
  String get noPrior => '未使用前文';
  @override
  String get scopeReset => '声音、语言或录音已变，已重置前文';
  @override
  String get noCarry => '此版本不向下传递';
  @override
  String get changedPrior => '原前文已变，录音未改';
  @override
  String get checkSeam => '请连听';
  @override
  String get accelerating => '连续两段语速加快，暂停传递前文，请复听。';
  @override
  String get overLimit => '本段超过引擎分段上限，请重新分段';
  @override
  String get contextFull => '参考和输出超出模型容量，请缩短参考或调低每段字数后重新分段';
  @override
  String get importText => '导入 TXT';
  @override
  String get roleLabels => '识别「角色：台词」';
  @override
  String get selectRole => '按角色选择';
  @override
  String get keepBoundary => '锁定段尾';
  @override
  String get splitAfter => '拆分于句后';
  @override
  String get reflow => '按字数重分本段';
  @override
  String get inQueue => '等待生成';
  @override
  String get pauseAfter => '本段完成后暂停';
  @override
  String get pausing => '正在完成本段';
  @override
  String get resumeQueue => '继续队列';
  @override
  String get clearQueue => '清空待生成队列';
  @override
  String get batchVoices => '按声音排队（独立段落）';
  @override
  String get original => '未裁剪原音';
  @override
  String get title => '配音项目';
  @override
  String get script => '脚本与分段';
  @override
  String get placeholder => '粘贴脚本，留空使用合成页台词和参数';
  @override
  String get actor => '角色 / 风格（可选）';
  @override
  String get group => '连续组段';
  @override
  String get independent => '独立生成';
  @override
  String get lines => '保留换行';
  @override
  String get limit => '每段字数';
  @override
  String get newProject => '新建项目并分段';
  @override
  String get append => '追加台词';
  @override
  String get open => '打开项目';
  @override
  String get recent => '恢复上次项目';
  @override
  String get all => '全选 / 取消';
  @override
  String get assign => '分配当前合成参数';
  @override
  String get review => '待复核';
  @override
  String get queue => '生成未完成段落';
  @override
  String get batch => '重做所选';
  @override
  String get export => '导出 WAV 与 SRT';
  @override
  String get selected => '已选';
  @override
  String get select => '选择';
  @override
  String get lock => '锁定';
  @override
  String get locked => '已锁定';
  @override
  String get listen => '处理后试听';
  @override
  String get context => '连同前后段试听';
  @override
  String get edit => '编辑台词与时长';
  @override
  String get assisted => '借上一段语气生成一次（实验）';
  @override
  String get redo => '重做';
  @override
  String get merge => '向下合并';
  @override
  String get split => '拆出首句';
  @override
  String get ignore => '忽略提示';
  @override
  String get versions => '版本试听与选用';
  @override
  String get badRange => '时间范围无效，请检查起止位置和字幕边界';
  @override
  String get reference => '存为录音';
  @override
  String get start => '起点（秒）';
  @override
  String get end => '终点（秒）';
  @override
  String get relink => '编辑与重新关联';
  @override
  String get missingStyle => '请检查失效或不兼容的设置';
  @override
  String get randomSeed => '每次随机种子';
  @override
  String get literal => '参考须填写录音的实际原话，不是待合成的台词。';
  @override
  String get audition => '选择试听片段';
  @override
  String get saveStyle => '同时保存为风格预设';
  @override
  String get duplicate => '名称已存在，请换一个名称';
  @override
  String get captions => '每行一条字幕';
  @override
  String get neighbors => '修改台词后需要重做本段。相邻段音频不变，请复听衔接。';
  @override
  String get cuts => '字幕分界（原音频秒数，逗号分隔）';
  @override
  String get estimated => '自动对齐为估计值，请复核字幕切点';
  @override
  String get nativeTiming => '合成参数（在合成页调整）';
  @override
  String get lockGaps => '固定停顿';
  @override
  String get totalTime => '预计时长';
  @override
  String get sourceTime => '原录音';
  @override
  String get effectiveTempo => '实际倍率';
  @override
  String get post => '音频后处理（不改变模型语气）';
  @override
  String get speed => '保音高变速';
  @override
  String get pitch => '音高（半音）';
  @override
  String get sentence => '句间附加停顿（秒）';
  @override
  String get pause => '段间停顿（秒）';
  @override
  String get target => '目标秒数（0 关闭）';
  @override
  String get normalize => '统一响度与限峰';
  @override
  String get tooFar => '超出轻微变速范围，请改词或重做';
  @override
  String get stale => '台词已更改，请重新生成或回退';
  @override
  String get similarity => '声音相似度';
  @override
  String get changedTakes => '录音版本已更换，请重新检查。';
  @override
  String get playBatch => '连听当前列表';
  @override
  String get stopBatch => '停止连听';
  @override
  String get redoFlags => '仅选中未锁定的疑点段';
  @override
  String get redoOne => '选中重做';
  @override
  String get report => '查看项目报告';
  @override
  String get reviewHint => '局部疑点可按秒数复听，其余点击整段。数值为本段 / 同组中位数。音高提示不计入疑点。';
  @override
  String get errors => '误报 / 漏报';
  @override
  String get whole => '整段';
  @override
  String get silence => '长静音';
  @override
  String get clip => '疑似削波';
  @override
  String get tail => '结尾可能截断';
  @override
  String get noise => '疑似底噪';
  @override
  String get breath => '疑似气声';
  @override
  String get music => '疑似背景音乐';
  @override
  String get short => '过短或无声';
  @override
  String get reverb => '疑似混响';
  @override
  String get same => '录音重复';
  @override
  String get omission => '疑似漏读';
  @override
  String get repeat => '疑似重复';
  @override
  String get extra => '疑似多读';
  @override
  String get substitution => '疑似错读';
  @override
  String get asrRun => '连续识别偏差';
  @override
  String get faster => '持续加速';
  @override
  String get drift => '连续声音偏移';
  @override
  String get different => '与同组声音差异较大';
  @override
  String get level => '响度偏差';
  @override
  String get tempo => '语速偏差';
  @override
  String get register => '提示：音高差异';
  @override
  String get loud => '高音且响度偏高';
  @override
  String get narrow => '提示：音域较窄';
  @override
  String get laboratory => '配音质检';
  @override
  String get python => 'Python 环境中的 python.exe';
  @override
  String get root => '本地 Qwen3-TTS 源码与模型目录';
  @override
  String get whisper => 'Whisper 模型目录（选填，留空不转写）';
  @override
  String get speaker => '检查声音漂移';
  @override
  String get aliases => '读法映射（JSON，可选）';
  @override
  String get analyze => '检查项目录音';
  @override
  String get scan => '分析 WAV 文件夹';
  @override
  String get libraryHint => '检查项目录音或本地 WAV 文件夹，同名 TXT 作为原文。可定位试听、标注疑点，不会修改原音频。';
  @override
  String get workerFailed => '请指定可用的本地 Python 解释器';
  @override
  String get reviewText => '原文';
  @override
  String get annotation => '人工标注';
  @override
  String get ok => '正常';
  @override
  String get bad => '异常';
  @override
  String get previous => '上一页';
  @override
  String get next => '下一页';
  @override
  String get noFfmpeg => '这项功能需要 FFmpeg。请安装它并加入 PATH，然后重新打开 TTS Studio。';
  @override
  String missingTake({required Object n}) => '第 ${n} 段还没有录音，或台词改过没有重做';
  @override
  String badTiming({required Object n}) => '第 ${n} 段的时长或变速设置无法实现，请调整';
  @override
  String get uncertainSplit => '字幕分界还不确定，请先在「编辑台词与时长」里设置分界再拆分';
}

// Path: engines.problem
class _Translations$engines$problem$zh_CN
    extends Translations$engines$problem$en {
  _Translations$engines$problem$zh_CN._(TranslationsZhCn root)
    : this._root = root,
      super.internal(root);

  final TranslationsZhCn _root; // ignore: unused_field

  // Translations
  @override
  String get title => '引擎没有启动成功';
  @override
  String get download => '下载';
  @override
  String get chooseFile => '选择已有文件';
  @override
  String get modelReady => '模型已经装好，可以启动引擎了。';
  @override
  String get openModels => '打开「模型」页';
  @override
  String get smallerPrecision => '改用省显存的 Q8_0 精度';
  @override
  String get useCpu => '改用 CPU';
  @override
  String get openDrivers => '打开驱动下载页';
  @override
  String get autoDevice => '设备改为「自动」';
  @override
  String get defaultPrecision => '恢复默认精度并启动';
  @override
  String get startAgain => '重新启动引擎';
  @override
  String get openFolder => '打开软件文件夹';
}

// Path: history.fields
class _Translations$history$fields$zh_CN
    extends Translations$history$fields$en {
  _Translations$history$fields$zh_CN._(TranslationsZhCn root)
    : this._root = root,
      super.internal(root);

  final TranslationsZhCn _root; // ignore: unused_field

  // Translations
  @override
  String get seed => '随机种子';
  @override
  String get language => '语言';
  @override
  String get warning => '引擎提示';
  @override
  String get chunks => '分段数';
}

/// The flat map containing all translations for locale <zh-CN>.
/// Only for edge cases! For simple maps, use the map function of this library.
///
/// The Dart AOT compiler has issues with very large switch statements,
/// so the map is split into smaller functions (512 entries each).
extension on TranslationsZhCn {
  dynamic _flatMapFunction(String path) {
    return switch (path) {
          'common.cancel' => '取消',
          'common.delete' => '删除',
          'common.apply' => '应用',
          'common.save' => '保存',
          'common.undo' => '撤销',
          'common.off' => '关闭',
          'common.play' => '播放',
          'common.pause' => '暂停',
          'common.refresh' => '刷新',
          'common.copyAll' => '复制全部',
          'common.restoreDefault' => '恢复默认',
          'common.rescan' => '重新扫描',
          'common.startEngine' => '启动引擎',
          'common.engine' => '引擎',
          'common.address' => '地址',
          'common.running' => '运行中',
          'common.failed' => '失败',
          'common.stopped' => '已停止',
          'common.shared' => '通用',
          'common.noLogs' => '暂无日志',
          'common.refreshFailed' => ({
            required Object error,
          }) => '刷新失败：${error}',
          'common.listSeparator' => '、',
          'common.advanced' => '高级',
          'common.stop' => '停止',
          'common.more' => '更多',
          'frost.retry' => '重试',
          'frost.retryAfter' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(n, other: '${n} 秒后重试'),
          'frost.error' => '发生错误',
          'frost.errorDetails' => '错误详情',
          'frost.copyDetails' => '复制详情',
          'frost.copied' => '已复制',
          'frost.loading' => '正在加载',
          'frost.actionSucceeded' => '操作成功',
          'frost.actionFailed' => '操作失败',
          'frost.loadFailed' => '加载失败',
          'frost.noMoreItems' => '没有更多内容',
          'frost.noItems' => '暂无内容',
          'frost.pullToRefresh' => '下拉刷新',
          'frost.releaseToRefresh' => '释放刷新',
          'frost.refreshing' => '正在刷新',
          'frost.refreshComplete' => '刷新完成',
          'frost.refreshFailed' => '刷新失败',
          'frost.previous' => '上一项',
          'frost.next' => '下一项',
          'frost.back' => '返回',
          'frost.more' => '更多',
          'frost.expandNavigation' => '展开导航',
          'frost.collapseNavigation' => '收起导航',
          'frost.navigationItems' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(n, other: '${n} 项'),
          'frost.navigationSeparator' => '，',
          'frost.clearText' => '清除文字',
          'frost.search' => '搜索',
          'frost.noResults' => ({required Object query}) => '没有“${query}”的搜索结果',
          'frost.clearSearch' => '清除搜索',
          'frost.dismiss' => '关闭',
          'frost.expandText' => '展开',
          'frost.collapseText' => '收起',
          'frost.showAll' => '全部',
          'frost.copy' => '复制',
          'frost.clearAll' => '重置',
          'frost.showPassword' => '显示密码',
          'frost.hidePassword' => '隐藏密码',
          'frost.chooseDate' => '选择日期',
          'frost.chooseTime' => '选择时间',
          'frost.increment' => '增加',
          'frost.decrement' => '减少',
          'frost.reorderHandle' => '拖动排序',
          'frost.sortAscending' => '升序',
          'frost.sortDescending' => '降序',
          'frost.loop' => '循环',
          'frost.mute' => '静音',
          'frost.unmute' => '取消静音',
          'frost.fullscreen' => '全屏',
          'frost.exitFullscreen' => '退出全屏',
          'frost.minimize' => '最小化',
          'frost.maximize' => '最大化',
          'frost.restore' => '还原',
          'frost.close' => '关闭',
          'frost.clear' => '清除',
          'frost.choose' => '选择',
          'frost.showInFolder' => '在文件夹中显示',
          'frost.selectedCount' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(n, other: '已选 ${n} 项'),
          'frost.pageOf' => ({
            required Object page,
            required Object total,
          }) => '第 ${page} 页，共 ${total} 页',
          'frost.selectAll' => '全选',
          'frost.done' => '完成',
          'frost.taskQueued' => '排队中',
          'frost.taskRunning' => '进行中',
          'frost.taskPaused' => '已暂停',
          'frost.taskCompleted' => '已完成',
          'frost.taskCancelled' => '已取消',
          'frost.remove' => '移除',
          'frost.seek' => '播放位置',
          'frost.live' => '直播',
          'frost.showReplies' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(n, other: '显示 ${n} 条回复'),
          'app.synthesis' => '合成',
          'app.engines' => '引擎',
          'app.library' => '声音库',
          'app.jianying' => '剪映',
          'app.history' => '历史',
          'app.settings' => '设置',
          'app.logs' => '日志',
          'app.starting' => '正在启动',
          'app.startupFailed' => ({required Object error}) => '启动失败：${error}',
          'app.gateway' => '供其他软件调用的服务',
          'app.engineFailed' => ({required Object name}) => '「${name}」没有启动成功',
          'app.engineLoading' => ({required Object name}) => '正在加载「${name}」',
          'app.gatewayFailed' => '供其他软件调用的服务没有启动',
          'logs.source' => '日志来源',
          'logs.all' => '全部',
          'logs.engines' => '引擎',
          'logs.copied' => '已复制日志',
          'synthesis.noEngines' => '还没有可用的引擎',
          'synthesis.noEnginesHint' => '软件文件可能不完整。请重新解压完整的安装包，再打开 TTS Studio。',
          'synthesis.goToEngines' => '前往引擎',
          'synthesis.queued' => ({required Object count}) => '排队 ${count}',
          'synthesis.engineSettings' => '引擎设置',
          'synthesis.recent' => '最近生成',
          'synthesis.recentEmpty' => '生成的音频会出现在这里',
          'synthesis.engineNotReady' => '引擎还没有启动',
          'synthesis.enterText' => '先输入要说的话',
          'synthesis.overLimit' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(
                  n,
                  other: '最多 ${n} 字，请删减或分几次生成',
                ),
          'synthesis.completeParams' => ({
            required Object names,
          }) => '还有必填的参数：${names}',
          'synthesis.generationFailed' => '生成失败',
          'synthesis.textPlaceholder' => '输入要说的话',
          'synthesis.characters' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(n, other: '${n} 字'),
          'synthesis.clearText' => '清空',
          'synthesis.cancelling' => '正在取消',
          'synthesis.generate' => '生成',
          'synthesis.elapsed' => ({
            required Object seconds,
          }) => '正在生成，已用 ${seconds} 秒',
          'synthesis.loadingModel' => ({
            required Object seconds,
          }) => '正在加载模型，已用 ${seconds} 秒。第一次可能要几分钟。',
          'synthesis.allResults' => '查看全部',
          'params.unsupportedReference' => '当前引擎版本不支持让训练出的声音参考录音的语气',
          'params.incompatible' => ({
            required Object fields,
          }) => '这些设置已失效，请重新选择：${fields}',
          'params.title' => '参数',
          'params.refresh' => '刷新参数和声音库',
          'params.refreshed' => '参数列表已刷新',
          'params.resetAll' => '恢复默认',
          'params.allReset' => '已全部恢复默认',
          'params.waiting' => '这个引擎的参数要在它启动后才能看到',
          'params.waitingHint' => '点「生成」会自动启动它。',
          'params.none' => '该引擎没有可调参数',
          'params.presets' => '预设',
          'params.applyPreset' => '应用预设',
          'params.presetApplied' => ({
            required Object name,
          }) => '已应用预设「${name}」',
          'params.deletePreset' => '删除预设',
          'params.presetDeleted' => ({
            required Object name,
          }) => '已删除预设「${name}」',
          'params.saveAsPreset' => '保存当前参数为预设',
          'params.savePreset' => '保存预设',
          'params.presetName' => '预设名称',
          'params.presetUpdated' => ({
            required Object name,
          }) => '已更新预设「${name}」',
          'params.presetSaved' => ({required Object name}) => '已保存预设「${name}」',
          'params.advanced' => ({required Object count}) => '高级参数 · ${count}',
          'params.resetOne' => '恢复默认',
          'params.autoOn' => '当前由引擎决定，点击改为手动',
          'params.autoOff' => '交给引擎决定',
          'params.auto' => '自动',
          'params.preview' => '试听',
          'params.chooseFolder' => '选择文件夹',
          'params.chooseFile' => '选择文件',
          'params.noAsset' => '不使用',
          'params.notInLibrary' => '不在声音库中',
          'params.noReferences' => '还没有录音。点旁边的麦克风按钮选一段。',
          'params.noAssets' => '声音库里还没有这类声音。',
          'params.required' => '必填',
          'params.tooSmall' => ({required Object min}) => '不能小于 ${min}',
          'params.tooLarge' => ({required Object max}) => '不能大于 ${max}',
          'params.notNumber' => '需要数字',
          'params.chooseAgain' => '请重新选择',
          'params.chooseRecording' => '选择录音…',
          'engines.notStarted' => '未启动',
          'engines.starting' => '启动中',
          'engines.generating' => '生成中',
          'engines.ready' => '就绪',
          'engines.stopping' => '停止中',
          'engines.stopBusyTitle' => '停止正在使用的引擎？',
          'engines.stopBusyMessage' => ({
            required Object names,
          }) => '${names} 正在生成或有排队的请求。已达到同时运行的引擎上限，启动此引擎会停止它，并取消这些请求。',
          'engines.stopAndStart' => '停止并启动',
          'engines.rescanned' => '已重新扫描引擎目录',
          'engines.scanProblems' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(n, other: '有 ${n} 个引擎文件夹无法读取'),
          'engines.title' => ({required Object count}) => '引擎 · ${count}',
          'engines.listFailed' => ({
            required Object error,
          }) => '读取引擎列表失败：${error}',
          'engines.reading' => '正在读取引擎',
          'engines.noneFound' => '没有找到引擎',
          'engines.noneFoundHint' =>
            '软件文件可能不完整。请重新解压完整的安装包；自己添加的引擎要放进引擎文件夹，每个引擎一个子文件夹。',
          'engines.select' => '选择一个引擎',
          'engines.launchSettings' => '启动设置',
          'engines.restartToApply' => '改动在重启引擎后生效',
          'engines.process' => '进程',
          'engines.weightPrecision' => '权重精度',
          'engines.pluginFolder' => '引擎文件夹',
          'engines.homepage' => '主页',
          'engines.restart' => '重启',
          'engines.stop' => '停止',
          'engines.start' => '启动引擎',
          'engines.runMode' => '运行方式',
          'engines.mode' => '模式',
          'engines.managed' => '由 TTS Studio 运行',
          'engines.external' => '连接别处的服务',
          'engines.managedHint' => '由 TTS Studio 启动和停止，退出软件时一并结束。',
          'engines.externalHint' => '连接一个已经在运行、使用相同接口的服务。',
          'engines.serviceUrl' => '服务地址',
          'engines.autoStart' => '随 TTS Studio 启动',
          'engines.autoStartHint' => '打开软件时自动启动这个引擎。',
          'engines.onDemand' => '收到请求时启动',
          'engines.onDemandHint' =>
            '其他软件需要配音而引擎没有运行时，自动启动它。已达到同时运行上限时请求失败，不会停止其他引擎。',
          'engines.log' => '引擎日志',
          'engines.problem.title' => '引擎没有启动成功',
          'engines.problem.download' => '下载',
          'engines.problem.chooseFile' => '选择已有文件',
          'engines.problem.modelReady' => '模型已经装好，可以启动引擎了。',
          'engines.problem.openModels' => '打开「模型」页',
          'engines.problem.smallerPrecision' => '改用省显存的 Q8_0 精度',
          'engines.problem.useCpu' => '改用 CPU',
          'engines.problem.openDrivers' => '打开驱动下载页',
          'engines.problem.autoDevice' => '设备改为「自动」',
          'engines.problem.defaultPrecision' => '恢复默认精度并启动',
          'engines.problem.startAgain' => '重新启动引擎',
          'engines.problem.openFolder' => '打开软件文件夹',
          'engines.scanProblemsHint' => '它们缺少文件或内容有误，已跳过。详细原因在「日志」里。',
          'engines.runtimeInfo' => '运行信息',
          'library.kindReference' => '录音',
          'library.kindQwen3Voice' => 'Qwen3 声音',
          'library.kindIrodoriLora' => 'Irodori 声音',
          'library.kindSpeakerEmbedding' => '说话人特征',
          'library.kindGptCondition' => 'IndexTTS 声音（条件向量）',
          'library.kindS2melLora' => 'IndexTTS 声音（LoRA）',
          'library.unspecified' => '自动',
          'library.chinese' => '中文',
          'library.japanese' => '日语',
          'library.english' => '英语',
          'library.korean' => '韩语',
          'library.german' => '德语',
          'library.french' => '法语',
          'library.russian' => '俄语',
          'library.portuguese' => '葡萄牙语',
          'library.spanish' => '西班牙语',
          'library.italian' => '意大利语',
          'library.importReference' => '录音（手机录音、MP3、WAV 等）…',
          'library.importTitle' => '导入录音',
          'library.type' => '类型',
          'library.allTypes' => '全部类型',
          'library.allEngines' => '全部引擎',
          'library.openFolder' => '打开声音库文件夹',
          'library.import' => '导入',
          'library.readFailed' => ({
            required Object error,
          }) => '无法读取声音库。${error}',
          'library.reading' => '正在读取声音库',
          'library.empty' => '声音库还是空的',
          'library.emptyHint' => '从训练项目导入声音，或加入一段录音。也可以把录音拖到这里。',
          'library.unreadable' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(n, other: '有 ${n} 个文件夹无法读取'),
          'library.noMatches' => '没有符合筛选条件的声音或录音',
          'library.deleted' => ({required Object name}) => '已删除「${name}」',
          'library.openInExplorer' => '在资源管理器中打开',
          'library.imported' => ({required Object name}) => '已导入「${name}」',
          'library.name' => '名称',
          'library.referenceText' => '录音里说的话',
          'library.referenceTextHelp' => '照录音逐字填写，声音会更像。不填也能用；要让它说另一种语言时，建议不填。',
          'library.language' => '语言',
          'library.unreadableHint' => '文件夹里的内容不完整，已跳过。详细原因在「日志」里。',
          'library.deleteVoice' => '删除声音',
          'library.deleteRecording' => '删除录音',
          'library.deleteVoiceMessage' => ({
            required Object name,
          }) => '从 TTS Studio 中删除「${name}」？只删除软件里的副本，训练文件夹里的原文件不受影响。',
          'library.deleteRecordingMessage' => ({
            required Object name,
          }) => '从 TTS Studio 中删除「${name}」？只删除软件里的副本，你选择的原文件不受影响。',
          'library.nameRequired' => '请填写名称',
          'library.recordingLength' => ({
            required Object seconds,
          }) => '时长 ${seconds} 秒',
          'library.recordingLong' => ({
            required Object seconds,
            required Object kept,
          }) => '这段录音 ${seconds} 秒，建议 3 到 15 秒。已先选取前 ${kept} 秒，可以改成别的一段再试听。',
          'library.recordingShort' => ({
            required Object seconds,
          }) => '这段录音只有 ${seconds} 秒，建议 3 到 15 秒，太短会不够像。',
          'library.readingRecording' => '正在读取录音',
          'library.selectedLength' => ({
            required Object seconds,
          }) => '已选 ${seconds} 秒',
          'library.dropRecording' => '松开鼠标，导入这段录音',
          'library.dropUnsupported' => ({
            required Object formats,
          }) => '不能用这个文件。请拖入一段录音，支持 ${formats}。',
          'library.chooseAnother' => '换一段录音…',
          'models.title' => '模型',
          'models.subtitle' => '语音底模，下载后就能合成',
          'models.reading' => '正在检查模型',
          'models.readFailed' => ({required Object error}) => '检查模型失败：${error}',
          'models.source' => '下载源',
          'models.sourceAuto' => '自动',
          'models.sourceAutoHint' => '优先用魔搭，连不上时自动换另一个',
          'models.size' => ({
            required Object download,
            required Object disk,
          }) => '下载 ${download} · 安装需要 ${disk} 可用空间',
          'models.installedSize' => ({required Object size}) => '占用 ${size}',
          'models.install' => '下载并安装',
          'models.resume' => '继续',
          'models.pause' => '暂停',
          'models.cancel' => '取消安装',
          'models.keepInstalling' => '继续安装',
          'models.cancelTitle' => '取消安装？',
          'models.cancelMessage' => ({
            required Object size,
          }) => '已下载的 ${size} 会被删除。想以后接着下载，请选「暂停」。',
          'models.retry' => '重试',
          'models.use' => '使用',
          'models.inUse' => '正在使用',
          'models.ready' => '已安装',
          'models.usedRestart' => ({
            required Object name,
          }) => '已改用 ${name}，重新启动引擎后生效',
          'models.installed' => ({required Object name}) => '${name} 已安装',
          'models.queued' => '排队中，等前一个模型装好',
          'models.downloading' => ({
            required Object done,
            required Object total,
            required Object source,
          }) => '正在下载 ${done} / ${total}（${source}）',
          'models.connecting' => '正在连接下载源',
          'models.speed' => ({required Object speed}) => '${speed}/s',
          'models.minutesLeft' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(n, other: '约 ${n} 分钟'),
          'models.underMinute' => '不到 1 分钟',
          'models.verifying' => '正在校验下载的文件',
          'models.converting' => '正在转换成可用的模型',
          'models.checking' => '正在检查成品',
          'models.paused' => ({
            required Object done,
            required Object total,
          }) => '已暂停，已下载 ${done} / ${total}',
          'models.damaged' => '文件不完整或已损坏',
          'models.damagedHint' => '请在文件夹中删除或移走它，再重新安装。',
          'models.showFile' => '打开所在文件夹',
          'models.existing' => '使用已有的模型文件',
          'models.existingHint' => '自己下载或从别处复制来的 GGUF 文件也能用。',
          'models.chooseFile' => '选择文件…',
          'models.current' => ({required Object name}) => '正在使用：${name}',
          'models.yourFile' => '正在使用你选择的文件',
          'models.useDownloaded' => '改用下载版',
          'models.chooseExisting' => '选择已有的模型文件…',
          'models.userFile' => ({required Object name}) => '${name}（你选择的文件）',
          'problem.cancelled' => '已取消。',
          'problem.notFound' => ({
            required Object detail,
          }) => '找不到文件或文件夹：${detail}。它可能已被移动或删除，请重新选择。',
          'problem.permissionDenied' => ({
            required Object detail,
          }) => 'Windows 不允许访问：${detail}。请换一个位置，或检查文件夹权限。',
          'problem.diskFull' => ({
            required Object needed,
            required Object available,
          }) => '磁盘空间不足：需要 ${needed}，只剩 ${available}。请清理磁盘后点「继续」。',
          'problem.diskFullPlain' => '磁盘空间不足。请清理磁盘后重试。',
          'problem.network' => '连不上下载源。请检查网络后点「继续」，已下载的部分会保留；也可以在「模型」页换一个下载源。',
          'problem.sourceChanged' => ({
            required Object detail,
          }) => '下载源上的 ${detail} 已被改动或移除。请换一个下载源，或更新 TTS Studio。',
          'problem.hashMismatch' => ({
            required Object detail,
          }) => '${detail} 下载后校验不一致，已丢弃。请重试；仍然失败时换一个下载源。',
          'problem.modelFileExists' => ({
            required Object detail,
          }) => '已经有同名文件：${detail}。为了不覆盖它，请先移走或改名。',
          'problem.converterMissing' => ({
            required Object detail,
          }) => '软件缺少转换程序：${detail}。请重新解压完整的安装包。',
          'problem.conversionFailed' => ({
            required Object detail,
          }) => '模型转换失败：${detail}。请重试；仍然失败时取消安装后重新下载。',
          'problem.notAModel' => ({
            required Object detail,
          }) => '${detail} 不是 GGUF 模型文件。请选择扩展名为 .gguf 的模型，或在「模型」页下载。',
          'problem.foreignModel' => ({
            required Object detail,
          }) => '${detail} 是为别的程序制作的模型，这里用不了。请选择本软件下载的模型。',
          'problem.incompleteModel' => ({
            required Object detail,
          }) => '${detail} 不完整，可能没有下载完。请重新下载。',
          'problem.wrongEngine' => ({
            required Object detail,
          }) => '这个模型属于另一个引擎：${detail}。请到对应的引擎下选择。',
          'problem.unusableVariant' => ({
            required Object detail,
          }) => '不支持这个版本的模型：${detail}。请在「模型」页安装列出的版本。',
          'problem.missingFile' => ({
            required Object detail,
          }) => '缺少文件 ${detail}。请选择训练软件保存的完整文件夹。',
          'problem.missingSpeakerEmbedding' => ({
            required Object detail,
          }) => '缺少 ${detail}。这个文件记录了说话人的声音，少了它无法还原。可以用训练项目的环境重新提取。',
          'problem.damagedFile' => ({
            required Object detail,
          }) => '${detail} 已损坏或不完整。请换一个检查点，或重新复制。',
          'problem.incompleteCheckpoint' => ({
            required Object detail,
          }) => '这个检查点没有保存完整（${detail}），可能是训练中途断了。请选另一个。',
          'problem.fullModel' => '这是完整微调的模型，目前不支持。请用 LoRA 方式训练后再导入。',
          'problem.baseModelFolder' => '这是原版底模，不是训练结果。请选择保存训练结果的文件夹。',
          'problem.unsupportedVersion' => ({
            required Object detail,
          }) => '它是用 ${detail} 训练的，本软件不支持这个版本。请在支持的模型上重新训练。',
          'problem.unknownLora' => ({
            required Object detail,
          }) => '${detail} 不是本软件支持的声音。请确认选的是 Qwen3-TTS、IndexTTS 或 Irodori-TTS 的训练结果（LoRA）。',
          'problem.notTrainingResult' => ({
            required Object detail,
          }) => '这里没有能识别的训练结果：${detail}。请选择训练软件保存结果的文件夹，或它的上级文件夹。',
          'problem.baseMismatch' => ({
            required Object detail,
          }) => '底模对不上：从文件看，它属于 ${detail}。请改选这个模型。',
          'problem.structureMismatch' => ({
            required Object detail,
          }) => '文件结构与 ${detail} 不符，请选择训练时实际使用的模型。',
          'problem.invalidConfig' => ({
            required Object detail,
          }) => '配置内容有问题：${detail}。请换一个检查点，或重新复制整个文件夹。',
          'problem.invalidScale' => ({
            required Object detail,
          }) => '声音强度要在 0 到 ${detail} 之间。',
          'problem.pytorchFormat' => ({
            required Object detail,
          }) => '${detail} 是 PyTorch 格式，需要先用训练项目的环境导出。',
          'problem.pythonUnusable' => ({
            required Object detail,
          }) => '这个 Python 无法运行：${detail}。它可能已被移动或删除，请另选一个。',
          'problem.pythonTooOld' => ({
            required Object detail,
          }) => '版本太旧：${detail}。需要 Python 3.8 和 PyTorch 1.13 以上，请另选一个环境。',
          'problem.modulesMissing' => ({
            required Object detail,
          }) => '这个环境缺少 ${detail}。请选择训练时使用的环境；本软件不会往里面安装任何东西。',
          'problem.unsafePytorchFile' => ({
            required Object detail,
          }) => '${detail} 里除了权重还有别的内容，为安全起见没有打开。请在训练软件里改存为 safetensors 格式，或换一个检查点。',
          'problem.baseFolderUnusable' => ({
            required Object detail,
          }) => '这个文件夹不是 Qwen3-TTS 的原版 Base 模型：${detail}。请选择训练时用的 Base 模型文件夹。',
          'problem.audioUnusable' => ({
            required Object detail,
          }) => '这段音频无法使用：${detail}。请选择训练时用的 WAV 录音。',
          'problem.exportFailed' => ({
            required Object detail,
          }) => '导出失败：${detail}。请换一个 Python 环境重试；完整信息在 user/logs 文件夹中。',
          'problem.modelNotInstalled' => ({
            required Object detail,
          }) => '还没有安装这个模型，找不到文件：${detail}。请下载它，或选择电脑里已有的模型文件。',
          'problem.outOfMemory' => '显存不足。请关闭正在使用显卡的其他程序后重试，或改用更省显存的设置。',
          'problem.driverOutdated' =>
            '显卡驱动版本太旧，引擎用不了显卡，只能用 CPU 或无法启动。请更新 NVIDIA 驱动，然后重新启动引擎。',
          'problem.gpuUnavailable' =>
            '引擎用不了设置里选择的显卡。请把设备改为「自动」；没有可用的 NVIDIA 显卡时会用 CPU，速度较慢。',
          'problem.precisionUnsupported' =>
            '这张显卡不支持所选的精度（BF16 和 TF32 需要 RTX 30 系及以后的显卡）。可以恢复默认精度后再启动。',
          'problem.voiceMismatch' => ({
            required Object detail,
          }) => '声音和底模不匹配：这个声音是用 ${detail} 训练的。请在「模型」页把引擎换成这个底模，或改选别的声音。',
          'problem.voiceMismatchPlain' =>
            '声音和底模不匹配：这个声音是用另一种底模训练的。请在「模型」页换成对应的底模，或改选别的声音。',
          'problem.portInUse' => ({
            required Object detail,
          }) => '端口被占用：${detail} 正被其他程序使用，或被 Windows 保留。请换一个端口，或关闭那个程序后重试。',
          'problem.other' => '没有成功。请重试；如果还是这样，点左下角的「日志」查看详细信息。',
          'problem.engineMissing' =>
            '软件文件不完整，缺少语音引擎。可能被杀毒软件删除了。请重新解压安装包；如果还是这样，把软件文件夹加入杀毒软件的信任列表。',
          'problem.engineExited' =>
            '语音引擎意外退出了。请重试；如果还是这样，先关闭其他占用显卡或内存的程序。详细信息在「日志」里。',
          'problem.engineTimeout' => '语音引擎一直没有准备好。请重试；如果还是这样，先关闭其他占用显卡或内存的程序。',
          'problem.engineUnreachable' =>
            '连不上你填写的语音服务。请确认那个服务正在运行，再检查「引擎」页的服务地址。',
          'problem.audioUnsupported' =>
            '打不开这种录音格式。请在录音软件里另存为 MP3、M4A 或 WAV，再选择一次。',
          'problem.audioUnreadable' => '这个文件无法读取，可能已损坏。请换一段录音。',
          'training.fromProject' => '从训练项目导入…',
          'training.fromFile' => '从文件导入（.zip、.safetensors）…',
          'training.chooseProject' => '选择训练项目或输出文件夹',
          'training.chooseFile' => '选择声音文件',
          'training.title' => '导入训练好的声音',
          'training.scanning' => '正在查找训练结果',
          'training.scanningHint' => '只读取文件，不会改动原项目。',
          'training.empty' => '没有找到训练结果',
          'training.emptyHint' => '支持 Irodori-TTS、Qwen3-TTS 的 LoRA，以及 IndexTTS 的 LoRA 和条件向量。请确认选的是训练输出所在的文件夹；完整微调的模型不支持。',
          'training.chooseAgain' => '换一个文件夹',
          'training.unreadable' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(
                  n,
                  other: '有 ${n} 个文件夹没有读取权限，已跳过',
                ),
          'training.hint' => '勾选要导入的声音。同一次训练可以多选几个，导入后试听比较。',
          'training.importSelected' => ({required Object n}) => '导入 ${n} 个',
          'training.finalStage' => '最终版',
          'training.saved' => '已保存的声音',
          'training.best' => '最佳',
          'training.bestStep' => ({required Object n}) => '最佳（第 ${n} 步）',
          'training.step' => ({required Object n}) => '第 ${n} 步',
          'training.epoch' => ({required Object n}) => '第 ${n} 轮',
          'training.kindVoice' => '声音（LoRA）',
          'training.kindSpeaker' => '说话人特征',
          'training.kindCondition' => '声音（条件向量）',
          'training.base' => '底模',
          'training.baseQuestion' => '训练时用的是哪个模型？',
          'training.baseUnknown' => '文件里没有写明训练时用的模型，需要你来选择',
          'training.chooseBase' => '选择底模',
          'training.evidenceConfig' => '来自训练配置',
          'training.evidenceRecord' => '来自声音的记录',
          'training.evidenceTensors' => '根据模型结构判断',
          'training.evidenceUser' => '由你选择',
          'training.stateImported' => '已在声音库中',
          'training.adjust' => '调整',
          'training.adjustTitle' => ({required Object name}) => '调整「${name}」',
          'training.name' => '名称',
          'training.strength' => '声音强度',
          'training.strengthHelp' => '声音不像时调高，发音不清或失真时调低。以后也能在合成页调整。',
          'training.done' => '完成',
          'training.export' => '使用该项目的环境导出',
          'training.exportTitle' => ({required Object name}) => '导出「${name}」',
          'training.exportAdapter' =>
            '它的权重是 PyTorch 格式，需要借用训练时的 Python 环境转换一次。',
          'training.exportSpeaker' => '它缺少说话人的声音特征，需要用训练时的录音重新提取。',
          'training.exportPromise' =>
            '运行的是 TTS Studio 自带的脚本，不会安装任何东西，也不会改动训练项目。',
          'training.python' => 'Python 环境',
          'training.pythonNone' => '没有在文件夹里找到，请选择 python.exe',
          'training.choosePython' => '选择 python.exe…',
          'training.pythonChecking' => '正在检查这个环境',
          'training.baseFolder' => 'Qwen3-TTS 原版 Base 模型文件夹',
          'training.baseFolderHelp' =>
            '训练时用的那个，里面有 config.json 和 model.safetensors。',
          'training.audio' => '训练时用的录音',
          'training.audioHelp' => '换成别的录音，声音会变。',
          'training.notChosen' => '未选择',
          'training.startExport' => '开始导出',
          'training.exporting' => '正在导出，可能需要一两分钟',
          'training.exported' => '导出完成，可以导入了',
          'training.hintSingle' => '已选好最终版，直接导入即可；也可以多选几个，导入后试听比较。',
          'training.selectAll' => '全选',
          'training.selectNone' => '全不选',
          'guide.title' => '第一次出声',
          'guide.skip' => '跳过引导',
          'guide.tutorial' => '使用教程',
          'guide.tutorialChinese' => '使用教程',
          'guide.tutorialHint' => '在浏览器中打开',
          'guide.reopen' => '首次使用引导',
          'guide.reopenHint' => '重新打开准备模型、添加声音和试听的三步引导',
          'guide.open' => '打开',
          'guide.stepModel' => '准备模型',
          'guide.stepVoice' => '添加声音',
          'guide.stepListen' => '试听',
          'guide.purpose' => '你手上有什么？',
          'guide.trained' => '我有训练好的声音',
          'guide.trainedHint' => '用别的软件训练出来的声音（LoRA）',
          'guide.recording' => '我只有一段录音',
          'guide.recordingHint' => '模仿录音里的声音，不用训练。手机录音就可以',
          'guide.nothing' =>
            '还没有录音，也没有训练好的声音？用手机录一段 3 到 15 秒、只有一个人说话的清晰录音，传到电脑上再回来继续。',
          'guide.modelTrained' => '训练时用的是哪个模型？',
          'guide.modelRecording' => '选择一个模型',
          'guide.modelUnknown' => '不确定？先选择训练文件夹，软件会尽量从文件里读出来。',
          'guide.identify' => '从训练文件夹识别',
          'guide.recommended' => '推荐',
          'guide.emotion' => '可以单独控制情感',
          'guide.noDownload' => ({
            required Object name,
          }) => '软件内暂时不能下载 ${name}，请选择你已有的 GGUF 文件。',
          'guide.voiceTrained' => '选择训练项目的文件夹，勾选要用的声音。',
          'guide.voiceChosen' => '使用的声音',
          'guide.importVoice' => '从训练项目导入…',
          'guide.importFile' => '从文件导入…',
          'guide.choose' => '请选择',
          'guide.noneYet' => '还没有添加',
          'guide.reference' => '录音',
          'guide.referenceHint' =>
            '选一段 3 到 15 秒、只有一个人说话的清晰录音。手机录音、MP3、WAV 都可以，也可以直接拖进窗口。',
          'guide.indexReference' => 'IndexTTS 即使用了训练好的声音，也需要一段录音。',
          'guide.addReference' => '选择录音…',
          'guide.text' => '要说的话',
          'guide.listen' => '生成并试听',
          'guide.listenHint' => '第一次要加载模型，可能要几分钟。',
          'guide.generating' => '正在生成',
          'guide.success' => '成功了！以后在「合成」页输入文字就能生成。',
          'guide.finish' => '开始使用',
          'guide.needModel' => '先完成第 1 步',
          'guide.needVoice' => '先完成第 2 步',
          'guide.engineMissing' => '软件文件不完整，缺少对应的语音引擎。请重新解压安装包。',
          'guide.sampleZh' => '你好，很高兴认识你。今天天气不错，我们一起出去走走吧。',
          'guide.sampleJa' => 'こんにちは。今日はとてもいい天気ですね。一緒に散歩に行きましょう。',
          'guide.sampleEn' => 'Hello, nice to meet you. The weather is lovely today, so let\'s go for a walk.',
          'guide.change' => '更改',
          'guide.next' => '下一步',
          'guide.usingVoice' => ({
            required Object name,
          }) => '正在使用「${name}」，可在上方更换。',
          'guide.regenerate' => '再生成一次',
          'guide.lighter' => '占用更少显存，电脑配置一般时选它',
          'guide.stepDone' => ({
            required Object step,
            required Object value,
          }) => '${step}：${value}',
          'guide.voiceAndRecording' => ({
            required Object voice,
            required Object recording,
          }) => '${voice}，录音「${recording}」',
          'history.searchPlaceholder' => '搜索文本或引擎',
          'history.source' => '来源',
          'history.all' => '全部',
          'history.manual' => '手动',
          'history.readFailed' => ({
            required Object error,
          }) => '读取生成记录失败：${error}',
          'history.reading' => '正在读取生成记录',
          'history.empty' => '还没有生成记录',
          'history.emptyHint' => '手动合成、剪映配音和 API 生成的音频都会保存在这里。',
          'history.summary' =>
            ({required num n, required Object duration}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(
                  n,
                  other: '${n} 条 · 共 ${duration}',
                ),
          'history.date' => ({
            required Object month,
            required Object day,
            required Object time,
          }) => '${month}月${day}日 ${time}',
          'history.deleteTitle' => '删除这条记录？',
          'history.deleteMessage' => '记录和它的音频文件会被永久删除，无法撤销。',
          'history.deleted' => '已删除记录',
          'history.deleteFailed' => ({
            required Object error,
          }) => '删除失败：${error}',
          'history.elapsed' => ({required Object seconds}) => '用时 ${seconds}s',
          'history.seed' => ({required Object seed}) => '种子 ${seed}',
          'history.reuse' => '再次编辑',
          'history.waveform' => '波形',
          'history.hideDetails' => '收起详情',
          'history.details' => '详情',
          'history.saveRecording' => '存为录音',
          'history.openFolder' => '打开文件夹',
          'history.copyJson' => '复制 JSON',
          'history.jsonCopied' => '已复制 JSON',
          'history.warning' => '引擎提示这段声音可能不完整或不符合设置，请听一遍确认。原文在「详情」里。',
          'history.yes' => '是',
          'history.no' => '否',
          'history.auto' => '自动',
          'history.fields.seed' => '随机种子',
          'history.fields.language' => '语言',
          'history.fields.warning' => '引擎提示',
          'history.fields.chunks' => '分段数',
          'jianying.title' => '剪映配音',
          'jianying.intro' => '剪映「文本朗读」生成时改用本地引擎：任选一个朗读音色，实际的声音与参数由下方设置决定。',
          'jianying.stepGateway' => '服务运行中',
          'jianying.stepEngine' => '配音引擎就绪',
          _ => null,
        } ??
        switch (path) {
          'jianying.stepInjected' => '剪映已注入',
          'jianying.interface' => '接口',
          'jianying.stopGateway' => '停止服务',
          'jianying.startGateway' => '启动服务',
          'jianying.injected' => '已注入',
          'jianying.injecting' => '注入中',
          'jianying.unresponsive' => '无响应',
          'jianying.offline' => '未连接',
          'jianying.injection' => '剪映注入',
          'jianying.process' => '剪映进程',
          'jianying.port' => '网关端口',
          'jianying.reinject' => '重新注入',
          'jianying.inject' => '注入剪映',
          'jianying.voiceEngine' => '配音引擎',
          'jianying.saveHistory' => '保存到历史',
          'jianying.saveHistoryHint' => '剪映生成的音频也记录到历史页，便于回听和复用。',
          'jianying.chooseEngine' => '先选择一个引擎。',
          'jianying.engineRequired' =>
            '引擎就绪后才能编辑参数。引擎未运行时，剪映任务会失败，除非在引擎页打开了「收到请求时启动」。',
          'jianying.voiceSettings' => '配音设置',
          'jianying.useDraft' => '使用合成页参数',
          'jianying.draftMismatch' => '合成页选的不是这个引擎，先在合成页切换到它',
          'jianying.draftApplied' => '已使用合成页参数',
          'jianying.defaultsApplied' => '已恢复默认参数',
          'jianying.failed' => '没有连上剪映。请关闭剪映后重新打开，再点「注入剪映」。',
          'settings.appearance' => '外观',
          'settings.gateway' => '供其他软件调用',
          'settings.engines' => '引擎',
          'settings.directories' => '目录',
          'settings.title' => '设置',
          'settings.unreadableTitle' => '设置文件无法读取',
          'settings.unreadableMessage' =>
            '当前使用默认值；下次修改设置时会覆盖它。需要保留旧内容，请先把它复制出来。详细原因在「日志」里。',
          'settings.language' => '语言',
          'settings.languageSystem' => '跟随系统',
          'settings.displayMode' => '显示模式',
          'settings.followSystem' => '跟随系统',
          'settings.light' => '浅色',
          'settings.dark' => '深色',
          'settings.tone' => '色调',
          'settings.neutral' => '中性',
          'settings.cool' => '冷色',
          'settings.warm' => '暖色',
          'settings.followSystemLight' => '跟随系统时使用中性色调；正在编辑浅色模式的强调色。',
          'settings.followSystemDark' => '跟随系统时使用中性色调；正在编辑深色模式的强调色。',
          'settings.lightAccent' => '浅色强调色',
          'settings.darkAccent' => '深色强调色',
          'settings.accentPink' => '粉色',
          'settings.accentBlue' => '蓝色',
          'settings.accentTeal' => '青色',
          'settings.accentPurple' => '紫色',
          'settings.accentAmber' => '琥珀',
          'settings.accentOrange' => '橙色',
          'settings.custom' => '自定义',
          'settings.currentColor' => '当前颜色',
          'settings.defaultColor' => ({required Object hex}) => '#${hex} · 默认',
          'settings.micaBlocked' => '系统已关闭透明效果，窗口暂不显示 Mica。',
          'settings.windowBackground' => '窗口背景',
          'settings.invalidHex' => '请输入 6 位十六进制颜色，例如 #FF5C9A',
          'settings.weakContrast' => '这个颜色的对比度偏低，文字可能不够清晰',
          'settings.tooLight' => '这个颜色在浅色模式下太浅，无法使用',
          'settings.tooDark' => '这个颜色在深色模式下太深，无法使用',
          'settings.customLight' => '自定义浅色强调色',
          'settings.customDark' => '自定义深色强调色',
          'settings.useDefault' => '使用默认',
          'settings.applyAnyway' => '仍然应用',
          'settings.preview' => '预览',
          'settings.buttonPreview' => '按钮预览',
          'settings.hue' => '色相',
          'settings.saturation' => '饱和度',
          'settings.brightness' => '亮度',
          'settings.restartToApply' => '已保存，重启服务后生效',
          'settings.restartNow' => '立即重启',
          'settings.gatewayFooter' => '修改后要重启这项服务才生效。选「局域网」后，同一网络里的其他设备也能使用。',
          'settings.listenAddress' => '监听地址',
          'settings.localOnly' => '仅本机 (127.0.0.1)',
          'settings.lan' => '局域网 (0.0.0.0)',
          'settings.port' => '端口',
          'settings.gatewayAutoStart' => '随 TTS Studio 启动',
          'settings.gatewayHint' => '其他软件可以通过这个地址用 TTS Studio 生成语音（HTTP 接口 POST /tts），剪映也从这里走。不需要时可以不管它。',
          'settings.status' => '当前状态',
          'settings.copyAddress' => '复制地址',
          'settings.addressCopied' => '已复制地址',
          'settings.limitFooter' =>
            '0 表示不限制。达到上限时，手动启动会停止其他引擎（正在使用时先确认）；由请求触发的启动则失败。',
          'settings.runningLimit' => '同时运行的引擎上限',
          'settings.trimFooter' => '对合成页、网关和剪映的所有结果生效：去掉开头和结尾低于峰值 1%（约 −40 dB）的静音，两端各保留 0.1 秒。历史和剪映里保存的都是裁剪后的音频。',
          'settings.trimSilence' => '裁剪首尾静音',
          'settings.relativePaths' => ({
            required Object dir,
          }) => '相对路径以软件文件夹为准：${dir}',
          'settings.outputDir' => '音频输出目录',
          'settings.outputDirHelp' => '每条生成结果保存为 WAV 和同名 JSON 记录。',
          'settings.assetDir' => '声音库文件夹',
          'settings.assetDirHelp' => '声音和录音都保存在这里，每个一个子文件夹。',
          'settings.engineDirs' => '引擎目录',
          'settings.engineDirsHelp' => '扫描这些目录下含 engine.json 的子文件夹，多个目录用分号分隔。',
          'settings.settingsFile' => '设置文件',
          'settings.showSettingsFile' => '打开设置文件位置',
          'settings.otherPort' => '换一个端口',
          'settings.portChanged' => ({
            required Object port,
          }) => '已改用端口 ${port}。填过旧地址的软件需要改成新地址。',
          'settings.general' => '常规',
          'production.alignHint' =>
            '指定 Whisper 后，检查项目录音会为未锁定且没有手动切点的多句段落建议字幕分界。点击秒数试听；仅主动采用后才改变导出。',
          'production.readyCuts' => '可采用的字幕对齐建议',
          'production.verifyCuts' => '低置信度，请试听并手动设置分界',
          'production.activeCuts' => '字幕分界：',
          'production.cutHints' => '建议分界：',
          'production.acceptCuts' => '采用字幕分界',
          'production.acceptBatch' => '采用全部高置信度分界',
          'production.selectReview' => '选中待复核段落',
          'production.preview' => '预览分段',
          'production.continuity' => '跨段续写（Qwen 实验）',
          'production.codesMode' => '复用编码',
          'production.audioMode' => '重编码录音',
          'production.continuityHint' =>
            '按脚本顺序生成，保留固定参考，只借同角色上一段（单块、最多 8 秒）。旧录音、异常段、空行或场景起点不继承；后文仅供连听。',
          'production.sceneStart' => '从这里重置前文',
          'production.independentOnce' => '本次不用前文',
          'production.codesUsed' => '已复用前段编码',
          'production.audioUsed' => '已重编码前段录音',
          'production.noPrior' => '未使用前文',
          'production.scopeReset' => '声音、语言或录音已变，已重置前文',
          'production.noCarry' => '此版本不向下传递',
          'production.changedPrior' => '原前文已变，录音未改',
          'production.checkSeam' => '请连听',
          'production.accelerating' => '连续两段语速加快，暂停传递前文，请复听。',
          'production.overLimit' => '本段超过引擎分段上限，请重新分段',
          'production.contextFull' => '参考和输出超出模型容量，请缩短参考或调低每段字数后重新分段',
          'production.importText' => '导入 TXT',
          'production.roleLabels' => '识别「角色：台词」',
          'production.selectRole' => '按角色选择',
          'production.keepBoundary' => '锁定段尾',
          'production.splitAfter' => '拆分于句后',
          'production.reflow' => '按字数重分本段',
          'production.inQueue' => '等待生成',
          'production.pauseAfter' => '本段完成后暂停',
          'production.pausing' => '正在完成本段',
          'production.resumeQueue' => '继续队列',
          'production.clearQueue' => '清空待生成队列',
          'production.batchVoices' => '按声音排队（独立段落）',
          'production.original' => '未裁剪原音',
          'production.title' => '配音项目',
          'production.script' => '脚本与分段',
          'production.placeholder' => '粘贴脚本，留空使用合成页台词和参数',
          'production.actor' => '角色 / 风格（可选）',
          'production.group' => '连续组段',
          'production.independent' => '独立生成',
          'production.lines' => '保留换行',
          'production.limit' => '每段字数',
          'production.newProject' => '新建项目并分段',
          'production.append' => '追加台词',
          'production.open' => '打开项目',
          'production.recent' => '恢复上次项目',
          'production.all' => '全选 / 取消',
          'production.assign' => '分配当前合成参数',
          'production.review' => '待复核',
          'production.queue' => '生成未完成段落',
          'production.batch' => '重做所选',
          'production.export' => '导出 WAV 与 SRT',
          'production.selected' => '已选',
          'production.select' => '选择',
          'production.lock' => '锁定',
          'production.locked' => '已锁定',
          'production.listen' => '处理后试听',
          'production.context' => '连同前后段试听',
          'production.edit' => '编辑台词与时长',
          'production.assisted' => '借上一段语气生成一次（实验）',
          'production.redo' => '重做',
          'production.merge' => '向下合并',
          'production.split' => '拆出首句',
          'production.ignore' => '忽略提示',
          'production.versions' => '版本试听与选用',
          'production.badRange' => '时间范围无效，请检查起止位置和字幕边界',
          'production.reference' => '存为录音',
          'production.start' => '起点（秒）',
          'production.end' => '终点（秒）',
          'production.relink' => '编辑与重新关联',
          'production.missingStyle' => '请检查失效或不兼容的设置',
          'production.randomSeed' => '每次随机种子',
          'production.literal' => '参考须填写录音的实际原话，不是待合成的台词。',
          'production.audition' => '选择试听片段',
          'production.saveStyle' => '同时保存为风格预设',
          'production.duplicate' => '名称已存在，请换一个名称',
          'production.captions' => '每行一条字幕',
          'production.neighbors' => '修改台词后需要重做本段。相邻段音频不变，请复听衔接。',
          'production.cuts' => '字幕分界（原音频秒数，逗号分隔）',
          'production.estimated' => '自动对齐为估计值，请复核字幕切点',
          'production.nativeTiming' => '合成参数（在合成页调整）',
          'production.lockGaps' => '固定停顿',
          'production.totalTime' => '预计时长',
          'production.sourceTime' => '原录音',
          'production.effectiveTempo' => '实际倍率',
          'production.post' => '音频后处理（不改变模型语气）',
          'production.speed' => '保音高变速',
          'production.pitch' => '音高（半音）',
          'production.sentence' => '句间附加停顿（秒）',
          'production.pause' => '段间停顿（秒）',
          'production.target' => '目标秒数（0 关闭）',
          'production.normalize' => '统一响度与限峰',
          'production.tooFar' => '超出轻微变速范围，请改词或重做',
          'production.stale' => '台词已更改，请重新生成或回退',
          'production.similarity' => '声音相似度',
          'production.changedTakes' => '录音版本已更换，请重新检查。',
          'production.playBatch' => '连听当前列表',
          'production.stopBatch' => '停止连听',
          'production.redoFlags' => '仅选中未锁定的疑点段',
          'production.redoOne' => '选中重做',
          'production.report' => '查看项目报告',
          'production.reviewHint' =>
            '局部疑点可按秒数复听，其余点击整段。数值为本段 / 同组中位数。音高提示不计入疑点。',
          'production.errors' => '误报 / 漏报',
          'production.whole' => '整段',
          'production.silence' => '长静音',
          'production.clip' => '疑似削波',
          'production.tail' => '结尾可能截断',
          'production.noise' => '疑似底噪',
          'production.breath' => '疑似气声',
          'production.music' => '疑似背景音乐',
          'production.short' => '过短或无声',
          'production.reverb' => '疑似混响',
          'production.same' => '录音重复',
          'production.omission' => '疑似漏读',
          'production.repeat' => '疑似重复',
          'production.extra' => '疑似多读',
          'production.substitution' => '疑似错读',
          'production.asrRun' => '连续识别偏差',
          'production.faster' => '持续加速',
          'production.drift' => '连续声音偏移',
          'production.different' => '与同组声音差异较大',
          'production.level' => '响度偏差',
          'production.tempo' => '语速偏差',
          'production.register' => '提示：音高差异',
          'production.loud' => '高音且响度偏高',
          'production.narrow' => '提示：音域较窄',
          'production.laboratory' => '配音质检',
          'production.python' => 'Python 环境中的 python.exe',
          'production.root' => '本地 Qwen3-TTS 源码与模型目录',
          'production.whisper' => 'Whisper 模型目录（选填，留空不转写）',
          'production.speaker' => '检查声音漂移',
          'production.aliases' => '读法映射（JSON，可选）',
          'production.analyze' => '检查项目录音',
          'production.scan' => '分析 WAV 文件夹',
          'production.libraryHint' =>
            '检查项目录音或本地 WAV 文件夹，同名 TXT 作为原文。可定位试听、标注疑点，不会修改原音频。',
          'production.workerFailed' => '请指定可用的本地 Python 解释器',
          'production.reviewText' => '原文',
          'production.annotation' => '人工标注',
          'production.ok' => '正常',
          'production.bad' => '异常',
          'production.previous' => '上一页',
          'production.next' => '下一页',
          'production.noFfmpeg' =>
            '这项功能需要 FFmpeg。请安装它并加入 PATH，然后重新打开 TTS Studio。',
          'production.missingTake' => ({
            required Object n,
          }) => '第 ${n} 段还没有录音，或台词改过没有重做',
          'production.badTiming' => ({
            required Object n,
          }) => '第 ${n} 段的时长或变速设置无法实现，请调整',
          'production.uncertainSplit' => '字幕分界还不确定，请先在「编辑台词与时长」里设置分界再拆分',
          _ => null,
        };
  }
}
