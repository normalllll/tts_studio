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
  String get colon => '：';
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
  String get library => 'LoRA / 参考音频';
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
  String get gateway => '本地网关';
  @override
  String engineFailed({required Object name}) => '「${name}」没有启动成功';
  @override
  String engineLoading({required Object name}) => '正在加载「${name}」';
  @override
  String engineOnCpu({required Object name}) => '「${name}」用不了显卡';
  @override
  String get gatewayFailed => '本地网关没有启动';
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
  String elapsed({required Object time}) => '正在生成 ${time}';
  @override
  String loadingModel({required Object time}) => '正在加载模型 ${time}';
  @override
  String get allResults => '查看全部';
  @override
  String get firstLoad => '第一次可能要几分钟';
  @override
  String get generating => '正在生成';
}

// Path: params
class _Translations$params$zh_CN extends Translations$params$en {
  _Translations$params$zh_CN._(TranslationsZhCn root)
    : this._root = root,
      super.internal(root);

  final TranslationsZhCn _root; // ignore: unused_field

  // Translations
  @override
  String get unsupportedReference => '当前引擎版本不支持同时使用 LoRA 和参考音频';
  @override
  String incompatible({required Object fields}) => '这些设置已失效，请重新选择：${fields}';
  @override
  String get title => '参数';
  @override
  String get refresh => '刷新参数、LoRA 和参考音频';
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
  String get random => '随机';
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
  String get notInLibrary => '未导入';
  @override
  String get noReferences => '还没有参考音频，点旁边的按钮导入';
  @override
  String get noAssets => '还没有导入';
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
  String get chooseRecording => '导入参考音频';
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
  String get onDemand => '收到请求时启动';
  @override
  String get onDemandHint => '达到同时运行上限时请求失败，不会停止其他引擎。';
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
  String get kindReference => '参考音频';
  @override
  String get kindSpeakerEmbedding => '说话人嵌入';
  @override
  String get kindGptCondition => '条件向量';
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
  String get importReference => '导入参考音频';
  @override
  String get importTitle => '导入参考音频';
  @override
  String get type => '类型';
  @override
  String get allTypes => '全部类型';
  @override
  String get allEngines => '全部引擎';
  @override
  String get openFolder => '打开文件夹';
  @override
  String get import => '导入';
  @override
  String readFailed({required Object error}) => '无法读取 LoRA / 参考音频。${error}';
  @override
  String get reading => '正在读取 LoRA / 参考音频';
  @override
  String get empty => '还没有 LoRA 模型或参考音频';
  @override
  String get emptyHint => '点「导入」，或把 LoRA 文件夹、LoRA 文件或音频文件拖到这里。';
  @override
  String unreadable({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '有 ${n} 个文件夹无法读取',
      );
  @override
  String get noMatches => '没有符合筛选条件的项';
  @override
  String deleted({required Object name}) => '已删除「${name}」';
  @override
  String get openInExplorer => '在资源管理器中打开';
  @override
  String imported({required Object name}) => '已导入「${name}」';
  @override
  String get name => '名称';
  @override
  String get referenceText => '参考文本';
  @override
  String get referenceTextHelp => '与参考音频逐字一致，可留空。合成其他语言时建议留空。';
  @override
  String get language => '语言';
  @override
  String get unreadableHint => '文件夹里的内容不完整，已跳过。详细原因在「日志」里。';
  @override
  String get nameRequired => '请填写名称';
  @override
  String recordingLength({required Object seconds}) => '时长 ${seconds} 秒';
  @override
  String recordingLong({required Object seconds, required Object kept}) =>
      '参考音频 ${seconds} 秒，建议 3–15 秒。已选取前 ${kept} 秒，可以改选其他部分。';
  @override
  String recordingShort({required Object seconds}) =>
      '参考音频只有 ${seconds} 秒，建议 3–15 秒。';
  @override
  String get readingRecording => '正在读取参考音频';
  @override
  String selectedLength({required Object seconds}) => '已选 ${seconds} 秒';
  @override
  String get dropRelease => '松开鼠标即可导入';
  @override
  String dropUnsupported({required Object weights, required Object formats}) =>
      '不能用这个文件。请拖入 LoRA 文件夹、LoRA 文件（${weights}）或音频文件（${formats}）。';
  @override
  String get chooseAnother => '重新选择';
  @override
  String get kindLora => 'LoRA 模型';
  @override
  String deleteTitle({required Object name}) => '删除「${name}」？';
  @override
  String get deleteMessage => '只删除软件里的副本，原文件不受影响。';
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
  String downloading({required Object source}) => '正在下载（${source}）';
  @override
  String get connecting => '正在连接下载源';
  @override
  String speed({required Object speed}) => '${speed}/s';
  @override
  String timeLeft({required Object n}) => '剩余 ${n} 分钟';
  @override
  String get verifying => '正在校验下载的文件';
  @override
  String get converting => '正在转换成可用的模型';
  @override
  String get checking => '正在检查成品';
  @override
  String get paused => '已暂停';
  @override
  String get damaged => '文件不完整或已损坏';
  @override
  String get damagedHint => '请在文件夹中删除或移走它，再重新安装。';
  @override
  String get showFile => '打开所在文件夹';
  @override
  String get existing => '使用已有的模型文件';
  @override
  String get existingHint => 'GGUF 格式';
  @override
  String get chooseFile => '选择文件';
  @override
  String current({required Object name}) => '正在使用：${name}';
  @override
  String get yourFile => '正在使用你选择的文件';
  @override
  String get useDownloaded => '改用下载版';
  @override
  String get chooseExisting => '选择已有的模型文件';
  @override
  String userFile({required Object name}) => '${name}（你选择的文件）';
  @override
  String get speechGroup => '可选：配音质检 · 只有配音质检要用，合成不需要';
  @override
  String get speechName => '配音质检模型';
  @override
  String get speechInstalled => '配音质检模型已装好';
  @override
  String get repair => '修复';
  @override
  String get repairHint => '点「修复」只会重新下载损坏的文件。';
  @override
  String get deleteSpeechTitle => '删除配音质检模型？';
  @override
  String deleteSpeechMessage({required Object size}) =>
      '会腾出 ${size}。之后质检只做基础检查；已有的报告、标注和已采用的字幕分界都会保留。';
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
      '磁盘空间不足：需要 ${needed}，只剩 ${available}。请清理磁盘后再继续。';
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
  String get missingSpeakerEmbedding => '缺少说话人嵌入。可以用训练时的参考音频重新提取。';
  @override
  String damagedFile({required Object detail}) =>
      '${detail} 已损坏或不完整。请换一个检查点，或重新复制。';
  @override
  String incompleteCheckpoint({required Object detail}) =>
      '这个检查点没有保存完整（${detail}），可能是训练中途断了。请选另一个。';
  @override
  String get fullModel => '这是完整微调的模型，目前不支持。请用 LoRA 方式训练后再导入。';
  @override
  String get baseModelFolder => '这是底模，不是训练结果。请选择保存训练结果的文件夹。';
  @override
  String unsupportedVersion({required Object detail}) =>
      '它是用 ${detail} 训练的，本软件不支持这个版本。请在支持的模型上重新训练。';
  @override
  String unknownLora({required Object detail}) =>
      '不支持的 LoRA 模型：${detail}。支持 Qwen3-TTS、IndexTTS 和 Irodori-TTS 的 LoRA。';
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
  String invalidScale({required Object detail}) =>
      'LoRA 强度要在 0 到 ${detail} 之间。';
  @override
  String unsupportedPytorchFile({required Object detail}) =>
      '无法读取这种 PyTorch 文件：${detail}。请在训练软件里改存为 safetensors 格式，或换一个检查点。';
  @override
  String trainingStateFile({required Object detail}) =>
      '${detail} 保存的是完整训练状态，用于继续训练，不能直接导入。请选择训练软件保存的 LoRA 文件夹，或在训练软件里单独导出 LoRA。';
  @override
  String notALora({required Object detail}) =>
      '${detail} 里没有 LoRA 权重。请选择训练软件保存的 LoRA 文件夹或文件。';
  @override
  String speakerFailed({required Object detail}) =>
      '没能提取说话人嵌入：${detail}。请重试；如果还是这样，详细信息在「日志」里。';
  @override
  String unsafePytorchFile({required Object detail}) =>
      '${detail} 里除了权重还有别的内容，这些内容没有运行。请只从可信的来源重新获取这个文件，或让作者提供 safetensors 格式。';
  @override
  String get checkRunning => '正在质检。请等它完成，或先停止检查。';
  @override
  String modelNotInstalled({required Object detail}) =>
      '还没有安装这个模型，找不到文件：${detail}。请下载它，或选择电脑里已有的模型文件。';
  @override
  String get outOfMemory => '显存不足。请关闭正在使用显卡的其他程序后重试，或改用更省显存的设置。';
  @override
  String get driverMissing =>
      '电脑里有 NVIDIA 显卡，但没有安装显卡驱动，引擎用不了显卡，只能用 CPU 或无法启动。请安装 NVIDIA 驱动，然后重新启动引擎。';
  @override
  String get driverOutdated =>
      '显卡驱动版本太旧，引擎用不了显卡，只能用 CPU 或无法启动。请更新 NVIDIA 驱动，然后重新启动引擎。';
  @override
  String get gpuUnavailable =>
      '引擎用不了设置里选择的显卡。请把设备改为「自动」；没有可用的 NVIDIA 显卡时会用 CPU，速度较慢。';
  @override
  String get gpuUnusable =>
      '引擎用不了这张 NVIDIA 显卡，正在使用 CPU，速度较慢。请更新 NVIDIA 驱动并重启电脑，然后重新启动引擎。';
  @override
  String get gpuUnsupported =>
      '引擎不支持这张 NVIDIA 显卡，只能用 CPU，速度较慢。需要 GTX 16 系、RTX 20 系或更新的显卡。';
  @override
  String cudaLibraryMissing({required Object detail}) =>
      '软件文件不完整，缺少 ${detail}，引擎用不了显卡，只能用 CPU 或无法启动。请退出软件，把 CUDA 版安装包重新解压到软件文件夹并覆盖原有文件；如果还是这样，把软件文件夹加入杀毒软件的信任列表。';
  @override
  String cudaLibraryMismatch({required Object detail}) =>
      '${detail} 已损坏或来自其他版本，引擎用不了显卡，只能用 CPU 或无法启动。请退出软件，把 CUDA 版安装包重新解压到软件文件夹并覆盖原有文件。';
  @override
  String engineLibraryMissing({required Object detail}) =>
      '软件文件不完整，缺少 ${detail}，引擎无法启动。请退出软件，把安装包重新解压到软件文件夹并覆盖原有文件；如果还是这样，把软件文件夹加入杀毒软件的信任列表。';
  @override
  String engineLibraryMismatch({required Object detail}) =>
      '${detail} 已损坏或来自其他版本，引擎无法启动。请退出软件，把安装包重新解压到软件文件夹并覆盖原有文件。';
  @override
  String get precisionUnsupported =>
      '这张显卡不支持所选的精度（BF16 和 TF32 需要 RTX 30 系及以后的显卡）。可以恢复默认精度后再启动。';
  @override
  String baseModelMismatch({required Object detail}) =>
      '底模不匹配：所选的 LoRA、条件向量或说话人嵌入是用 ${detail} 训练的。请在「模型」页把引擎换成这个底模，或改选其他的。';
  @override
  String get baseModelMismatchPlain =>
      '底模不匹配：所选的 LoRA、条件向量或说话人嵌入是用另一种底模训练的。请在「模型」页换成对应的底模，或改选其他的。';
  @override
  String portInUse({required Object detail}) =>
      '端口被占用：${detail} 正被其他程序使用，或被 Windows 保留。请换一个端口，或关闭那个程序后重试。';
  @override
  String get other => '没有成功。请重试；如果还是这样，点左下角的「日志」查看详细信息。';
  @override
  String engineSdkMissing({required Object detail}) =>
      '这个引擎缺少 tts_studio_engine.py。请把它从 TTS Studio 工具箱的 sdk/python 文件夹复制到引擎文件夹 ${detail}，再重新启动引擎。';
  @override
  String get engineMissing =>
      '软件文件不完整，缺少引擎程序。可能被杀毒软件删除了。请重新解压安装包；如果还是这样，把软件文件夹加入杀毒软件的信任列表。';
  @override
  String get engineExited => '引擎意外退出了。请重试；如果还是这样，先关闭其他占用显卡或内存的程序。详细信息在「日志」里。';
  @override
  String get engineTimeout => '引擎启动超时。请重试；如果还是这样，先关闭其他占用显卡或内存的程序。';
  @override
  String get engineUnreachable => '连不上你填写的服务地址。请确认那个服务正在运行，再检查「引擎」页的服务地址。';
  @override
  String get audioUnsupported => '不支持这种音频格式。请转换为 MP3、M4A 或 WAV 后重新选择。';
  @override
  String get audioUnreadable => '这个文件无法读取，可能已损坏。请换一个音频文件。';
  @override
  String get audioTooShort => '这段音频不足 0.1 秒。请选择完整的参考音频。';
}

// Path: training
class _Translations$training$zh_CN extends Translations$training$en {
  _Translations$training$zh_CN._(TranslationsZhCn root)
    : this._root = root,
      super.internal(root);

  final TranslationsZhCn _root; // ignore: unused_field

  // Translations
  @override
  String get fromProject => '导入 LoRA 文件夹';
  @override
  String get fromFile => '导入 LoRA 文件（.zip / .safetensors / .bin / .pt）';
  @override
  String get chooseProject => '选择 LoRA 文件夹';
  @override
  String get chooseFile => '选择 LoRA 文件';
  @override
  String get titleBoth => '导入 LoRA 模型 / 条件向量';
  @override
  String get titleLora => '导入 LoRA 模型';
  @override
  String get titleCondition => '导入条件向量';
  @override
  String get titleSpeaker => '导入说话人嵌入';
  @override
  String get scanning => '正在读取所选文件';
  @override
  String get scanningHint => '只读取文件，不会改动原项目。';
  @override
  String get empty => '没有找到 LoRA 模型或条件向量';
  @override
  String get emptyHint =>
      '支持 Irodori-TTS、Qwen3-TTS 的 LoRA，以及 IndexTTS 的 LoRA 和条件向量；不支持完整微调的模型。请选择训练的输出文件夹。';
  @override
  String get chooseAgain => '换一个文件夹';
  @override
  String unreadable({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '有 ${n} 个文件夹没有读取权限，已跳过',
      );
  @override
  String get hint => '可以多选，导入后试听比较。';
  @override
  String selected({required Object n}) => '已选 ${n} 个';
  @override
  String get finalStage => '最终版';
  @override
  String get saved => '已保存的版本';
  @override
  String get best => '最佳';
  @override
  String bestStep({required Object n}) => '最佳（第 ${n} 步）';
  @override
  String step({required Object n}) => '第 ${n} 步';
  @override
  String epoch({required Object n}) => '第 ${n} 轮';
  @override
  String get kindLora => 'LoRA 模型';
  @override
  String get kindSpeaker => '说话人嵌入';
  @override
  String get kindCondition => '条件向量';
  @override
  String get base => '底模';
  @override
  String get baseQuestion => '训练用的底模';
  @override
  String get baseUnknown => '文件里没有写明训练用的底模，请选择';
  @override
  String get chooseBase => '选择底模';
  @override
  String get evidenceConfig => '来自训练配置';
  @override
  String get evidenceRecord => '来自文件附带的记录';
  @override
  String get evidenceTensors => '根据模型结构判断';
  @override
  String get evidenceUser => '由你选择';
  @override
  String get stateImported => '已导入';
  @override
  String get adjust => '调整';
  @override
  String adjustTitle({required Object name}) => '调整「${name}」';
  @override
  String get name => '名称';
  @override
  String get strength => 'LoRA 强度';
  @override
  String get strengthHelp => '相似度不够时调高，发音不清或失真时调低。';
  @override
  String get done => '完成';
  @override
  String get extract => '提取说话人嵌入';
  @override
  String extractTitle({required Object name}) => '为「${name}」提取说话人嵌入';
  @override
  String get confirmAudio => '请确认下面就是训练时用的参考音频。';
  @override
  String get chooseAudio => '没有在训练文件夹中找到参考音频，请选择训练时用的那一段。';
  @override
  String get audio => '训练时用的参考音频';
  @override
  String get audioHelp => '用其他音频会得到不同的说话人嵌入。';
  @override
  String get notChosen => '未选择';
  @override
  String needsBase({required Object name}) => '提取时要用底模 ${name}，请先下载。装好后就可以继续。';
  @override
  String get startExtract => '提取';
  @override
  String get extracting => '正在提取说话人嵌入';
  @override
  String get extracted => '已提取说话人嵌入';
  @override
  String get hintSingle => '已选中最终版。可以多选，导入后试听比较。';
  @override
  String get selectAll => '全选';
  @override
  String get selectNone => '全不选';
  @override
  String get withConditionFolder => '导入 LoRA / 条件向量文件夹';
  @override
  String get withConditionFile =>
      '导入 LoRA / 条件向量文件（.zip / .safetensors / .bin / .pt）';
}

// Path: guide
class _Translations$guide$zh_CN extends Translations$guide$en {
  _Translations$guide$zh_CN._(TranslationsZhCn root)
    : this._root = root,
      super.internal(root);

  final TranslationsZhCn _root; // ignore: unused_field

  // Translations
  @override
  String get title => '首次使用引导';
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
  String get open => '打开';
  @override
  String get stepModel => '底模';
  @override
  String get stepSpeaker => 'LoRA 模型 / 参考音频';
  @override
  String get stepListen => '试听';
  @override
  String get trained => 'LoRA 模型';
  @override
  String get recording => '参考音频（zero-shot）';
  @override
  String get modelUnknown => 'LoRA 模型只能用于训练它的底模。';
  @override
  String get identify => '从 LoRA 文件夹识别底模';
  @override
  String get recommended => '推荐';
  @override
  String get emotion => '可单独控制情感';
  @override
  String noDownload({required Object name}) =>
      '软件内暂时不能下载 ${name}，请选择你已有的 GGUF 文件。';
  @override
  String get choose => '请选择';
  @override
  String get noneYet => '未添加';
  @override
  String get reference => '参考音频';
  @override
  String get referenceHint => '3–15 秒，单人';
  @override
  String get indexReference => 'IndexTTS 使用 LoRA 或条件向量时仍需参考音频';
  @override
  String get text => '要说的话';
  @override
  String get listen => '生成并试听';
  @override
  String get listenHint => '第一次要加载模型，可能要几分钟。';
  @override
  String get success => '生成成功。以后在「合成」页输入文字即可生成。';
  @override
  String get finish => '完成';
  @override
  String get needModel => '先完成第 1 步';
  @override
  String get needSpeaker => '先完成第 2 步';
  @override
  String get engineMissing => '软件文件不完整，缺少对应的引擎。请重新解压安装包。';
  @override
  String get sampleZh => '你好，很高兴认识你。今天天气不错，我们一起出去走走吧。';
  @override
  String get sampleJa => 'こんにちは。今日はとてもいい天気ですね。一緒に散歩に行きましょう。';
  @override
  String get sampleEn =>
      'Hello, nice to meet you. The weather is lovely today, so let\'s go for a walk.';
  @override
  String get next => '下一步';
  @override
  String usingLora({required Object name}) => '正在使用「${name}」';
  @override
  String get regenerate => '再生成一次';
  @override
  String get lighter => '显存占用更少';
  @override
  String get trainedOrCondition => 'LoRA 模型 / 条件向量';
  @override
  String languages({required Object n}) => '${n} 种语言';
  @override
  String get chooseModel => '先选择底模';
  @override
  String get installModel => '先安装所选的底模';
  @override
  String get chooseSpeaker => '先选择 LoRA 模型或参考音频';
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
  String get saveRecording => '存为参考音频';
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
  @override
  String newResults({required Object n}) => '显示 ${n} 条新结果';
  @override
  String get warningShort => '请听一遍确认';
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
  String get intro => '剪映「文本朗读」改用本地引擎生成，使用下方的设置；在剪映里选哪个朗读音色都一样。';
  @override
  String get stepGateway => '网关运行中';
  @override
  String get stepEngine => '引擎就绪';
  @override
  String get stepInjected => '剪映已注入';
  @override
  String get interface => '接口';
  @override
  String get stopGateway => '停止网关';
  @override
  String get startGateway => '启动网关';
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
  String get dubbingEngine => '引擎';
  @override
  String get saveHistory => '保存到历史';
  @override
  String get chooseEngine => '先选择一个引擎。';
  @override
  String get engineRequired => '引擎就绪后才能编辑参数。引擎未运行时，剪映任务会失败，除非在引擎页打开了「收到请求时启动」。';
  @override
  String get dubbingSettings => '配音设置';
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
  String get gateway => '网关';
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
  String get restartToApply => '已保存，重启网关后生效';
  @override
  String get restartNow => '立即重启';
  @override
  String get gatewayFooter => '修改后要重启网关才生效。选「局域网」后，同一网络里的其他设备也能访问。';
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
  String get gatewayHint => 'HTTP 接口：POST /tts。剪映配音也使用网关。';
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
  String get assetDir => 'LoRA / 参考音频文件夹';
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
  String get title => '配音项目';
  @override
  String get actor => '角色 / 风格（可选）';
  @override
  String get badRange => '时间范围无效，请检查起止位置和字幕分界';
  @override
  String get reference => '存为参考音频';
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
  String get literal => '参考文本要写音频里实际说的话，不是要合成的台词。';
  @override
  String get audition => '选择试听片段';
  @override
  String get saveStyle => '同时保存为风格预设';
  @override
  String get duplicate => '名称已存在，请换一个名称';
  @override
  String missingTake({required Object n}) => '第 ${n} 段还没有音频，或台词改过没有重做';
  @override
  String badTiming({required Object n}) => '第 ${n} 段的时长或变速设置无法实现，请调整';
  @override
  String get uncertainSplit => '还没有可靠的字幕分界。请先在台词之间设定分界时间，再拆开';
  @override
  String get startTitle => '把台词变成一整段配音';
  @override
  String get stepPaste => '贴台词';
  @override
  String get stepChoices => '选 LoRA / 参考音频';
  @override
  String get stepGenerate => '生成';
  @override
  String get stepListen => '逐段听和重做';
  @override
  String get stepExport => '导出';
  @override
  String get placeholder => '把台词贴在这里。写成“林晚：有人吗？”就能自动分出角色。';
  @override
  String get importText => '导入 TXT';
  @override
  String get notUtf8 => '这个文件不是 UTF-8 编码。请另存为 UTF-8 后再导入';
  @override
  String get useSynthesisText => '用合成页的台词';
  @override
  String get noSynthesisText => '合成页还没有台词';
  @override
  String get toPreview => '下一步：预览分段';
  @override
  String get resume => '继续以前的项目';
  @override
  String get noRecent => '还没有打开过项目';
  @override
  String lastOpened({required Object n, required Object done}) =>
      '上次打开 · ${n} 段，完成 ${done} 段';
  @override
  String get continueProject => '继续';
  @override
  String get back => '返回';
  @override
  String get newTitle => '新的配音项目';
  @override
  String get append => '追加台词';
  @override
  String get discard => '放弃';
  @override
  String get discarded => '台词已放弃';
  @override
  String create({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '创建 ${n} 段',
      );
  @override
  String appendCount({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '追加 ${n} 段',
      );
  @override
  String get script => '台词';
  @override
  String splitInto({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '会分成 ${n} 段',
      );
  @override
  String get previewEmpty => '贴上台词，这里就会显示怎么分段';
  @override
  String get labels => '识别「角色：台词」';
  @override
  String get breakLines => '换行就分段';
  @override
  String get limit => '一段最多';
  @override
  String get chars => '字';
  @override
  String get group => '几句合成一段';
  @override
  String get single => '一句一段';
  @override
  String get roles => '角色';
  @override
  String get rolesHint => '先都用合成页当前的设置';
  @override
  String get rolesHintAppend => '已有的角色用项目里的设置';
  @override
  String get narratorField => '没写角色的台词算作';
  @override
  String get narrator => '旁白';
  @override
  String get untitled => '未命名';
  @override
  String choiceProblem({required Object role, required Object reason}) =>
      '${role}：${reason}';
  @override
  String get saveTo => '保存到';
  @override
  String get changeLocation => '更改';
  @override
  String get nameAndPlace => '名称和位置';
  @override
  String get projectName => '项目名称';
  @override
  String get defaultPlace => '用默认位置';
  @override
  String get newProject => '新建项目';
  @override
  String get open => '打开项目';
  @override
  String get recent => '继续上次的项目';
  @override
  String get rename => '重命名';
  @override
  String get showFolder => '打开所在文件夹';
  @override
  String progress({required Object done, required Object n}) =>
      '${done} / ${n} 段完成';
  @override
  String progressLength({
    required Object done,
    required Object n,
    required Object time,
  }) => '${done} / ${n} 段完成 · 全长约 ${time}';
  @override
  String get inspect => '质检';
  @override
  String get export => '导出';
  @override
  String exportBlocked({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '还差 ${n} 段，全部生成完才能导出',
      );
  @override
  String generateRest({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '生成剩余 ${n} 段',
      );
  @override
  String continueQueue({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '继续生成 ${n} 段',
      );
  @override
  String get generateOptions => '生成设置';
  @override
  String get retryFailed => '只重试失败的段落';
  @override
  String countSegments({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '${n} 段',
      );
  @override
  String get qwenOnly => '仅 Qwen3';
  @override
  String get byLora => '相同的 LoRA / 参考音频排在一起生成';
  @override
  String get continuity => '前后段连贯（实验）';
  @override
  String get continuityOff => '关闭，每段独立生成';
  @override
  String get continuityCodes => '接着上一段生成';
  @override
  String get continuityAudio => '参考上一段的音频生成';
  @override
  String get continuityHint =>
      '按台词顺序生成，保留固定的参考音频，只借同角色的上一段（最多 8 秒）。旧音频、有疑点的段落、空行和重新开始的地方不会往下接。';
  @override
  String generating({required Object n}) => '正在生成第 ${n} 段';
  @override
  String batchNote({required Object step, required Object total}) =>
      '这一批 ${step} / ${total} · 其他段落可以照常修改';
  @override
  String loadingEngine({required Object name, required Object n}) =>
      '正在启动 ${name}，准备生成第 ${n} 段';
  @override
  String get pauseAfter => '本段完成后暂停';
  @override
  String get pausing => '这一段完成后就暂停';
  @override
  String get cancelling => '正在取消';
  @override
  String get paused => '已暂停';
  @override
  String pausedNote({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '还剩 ${n} 段没有生成，已完成的都保留',
      );
  @override
  String get clearQueue => '清空队列';
  @override
  String someFailed({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '${n} 段生成失败',
      );
  @override
  String get someFailedNote => '点开段落查看原因；以前的版本都保留';
  @override
  String assetGone({required Object name, required Object path}) =>
      '找不到「${name}」：${path}。它可能已被移动或删除，请重新选择后重试。';
  @override
  String rest({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '${n} 段还没有生成',
      );
  @override
  String restChanged({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '${n} 段台词已改',
      );
  @override
  String restBoth({required Object rest, required Object changed}) =>
      '${rest}，${changed}';
  @override
  String get restNote => '生成可随时暂停，已完成的段落会保留';
  @override
  String get finished => '全部生成完了';
  @override
  String finishedReview({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '还有 ${n} 段待复核，听过没问题就可以导出',
      );
  @override
  String get finishedClean => '没有待复核的段落，可以导出了';
  @override
  String get onlyReview => '只看待复核';
  @override
  String get synthesisBusy => '合成页正在生成，完成后再继续';
  @override
  String allRoles({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '全部 ${n} 个角色',
      );
  @override
  String get fewerRoles => '收起';
  @override
  String get mixedChoices => '多种设置';
  @override
  String get changeChoice => 'LoRA / 参考音频';
  @override
  String choiceFor({required Object role}) => '${role} · LoRA / 参考音频';
  @override
  String get noChoice => '选择 LoRA / 参考音频';
  @override
  String get synthesisChoice => '用合成页当前的设置';
  @override
  String get presetChoices => '预设（点三角先试听）';
  @override
  String get loraModels => 'LoRA 模型';
  @override
  String get recordings => '参考音频';
  @override
  String get conditions => '条件向量 / 说话人嵌入';
  @override
  String get recordingsWith => '引擎';
  @override
  String get noMatches => '没有符合的项';
  @override
  String get searchChoices => '搜索';
  @override
  String get listenChoice => '试听';
  @override
  String get noPreview => '没有试听音频';
  @override
  String get noEngineFits => '没有能用它的引擎';
  @override
  String needsModel({required Object name}) => '需要 ${name} 底模';
  @override
  String saveChoiceOf({required Object n}) => '把第 ${n} 段的设置存为预设';
  @override
  String changeChoiceTitle({required Object name}) => '换成“${name}”？';
  @override
  String changeEngine({required Object name, required Object engine}) =>
      '“${name}”用 ${engine} 生成，和现在的引擎不同，第一次生成前要先载入它。';
  @override
  String changeRedo({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '${n} 段已有的音频要重做，旧的留在“版本”里。',
      );
  @override
  String changeLocked({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '${n} 段已锁定，保持不变。',
      );
  @override
  String get changeConfirm => '更换';
  @override
  String choiceChanged({required Object name}) => '已换成“${name}”';
  @override
  String get allLocked => '这些段落都已锁定';
  @override
  String get all => '全部';
  @override
  String get unfinished => '未完成';
  @override
  String get review => '待复核';
  @override
  String get selectAll => '全选';
  @override
  String selectSegment({required Object n}) => '选择第 ${n} 段';
  @override
  String get selectReview => '选中所有待复核的段落';
  @override
  String get acceptBatch => '采用全部可靠的字幕分界';
  @override
  String boundariesUsed({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '已采用 ${n} 段的字幕分界',
      );
  @override
  String get nothingSelectable => '没有能选的段落';
  @override
  String selectedCount({required Object n}) => '已选 ${n} 段';
  @override
  String get byRole => '按角色选';
  @override
  String get selectFlagged => '选中待复核';
  @override
  String get redoSelected => '重做所选';
  @override
  String get clearSelection => '取消选择';
  @override
  String get stateDone => '已完成';
  @override
  String get stateReview => '待复核';
  @override
  String get stateFailed => '失败';
  @override
  String get stateRunning => '正在生成';
  @override
  String get stateQueued => '等待生成';
  @override
  String get stateMissing => '还没生成';
  @override
  String get stateStale => '台词已改';
  @override
  String get lockedHint => '已锁定，不会被重做';
  @override
  String get listen => '试听';
  @override
  String get retry => '重试';
  @override
  String seconds({required Object n}) => '${n} 秒';
  @override
  String get emptyUnfinished => '都生成好了';
  @override
  String get emptyReview => '没有待复核的段落';
  @override
  String get emptyProject => '项目里没有段落';
  @override
  String get segmentList => '段落';
  @override
  String segment({required Object n}) => '第 ${n} 段';
  @override
  String get previousSegment => '上一段';
  @override
  String get nextSegment => '下一段';
  @override
  String get lock => '锁定，重做时跳过';
  @override
  String get unlock => '解锁';
  @override
  String get recording => '音频';
  @override
  String get processed => '处理后';
  @override
  String get neighbours => '连同前后段';
  @override
  String get listenMode => '试听方式';
  @override
  String onTrack({required Object from, required Object to}) =>
      '在整条音轨的 ${from} 到 ${to}';
  @override
  String get captionsHint => '一行是一条字幕';
  @override
  String get captionsCutHint => '一行是一条字幕，中间是分界时间';
  @override
  String caption({required Object n}) => '第 ${n} 条字幕';
  @override
  String get setCut => '设定分界';
  @override
  String get cutAt => '分界时间';
  @override
  String get cutHelp => '上一句在音频里结束的时间。留空由导出时估算';
  @override
  String get clearCut => '不设定';
  @override
  String get listenHere => '听这个位置';
  @override
  String get estimatedCuts => '字幕分界会在导出时估算';
  @override
  String suggestedCuts({required Object times}) => '建议分界 ${times}，可靠';
  @override
  String suggestedCutsUnsure({required Object times}) =>
      '建议分界 ${times}，不可靠，请先听';
  @override
  String get useCuts => '采用';
  @override
  String get cutsIncomplete => '每两句之间都要设定分界，或者全部不设定';
  @override
  String get versions => '版本';
  @override
  String versionsHint({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '共 ${n} 个，重做不会覆盖旧的',
      );
  @override
  String get inUse => '正在用';
  @override
  String get useVersion => '用这个';
  @override
  String versionInfo({required Object seed}) => '种子 ${seed}';
  @override
  String get timing => '时长和停顿';
  @override
  String timingSummary({required Object speed, required Object pause}) =>
      '${speed} 倍 · 段后停 ${pause} 秒';
  @override
  String timingSummaryLast({required Object speed}) => '${speed} 倍';
  @override
  String get speed => '语速';
  @override
  String get speedUnit => '倍';
  @override
  String get pitch => '音高';
  @override
  String get pitchUnit => '半音';
  @override
  String get secondsUnit => '秒';
  @override
  String get sentencePause => '句子之间停';
  @override
  String get segmentPause => '和下一段之间停';
  @override
  String get target => '整段目标时长';
  @override
  String get noTarget => '0 表示不限';
  @override
  String get lockGaps => '停顿固定不变';
  @override
  String get lockGapsHint => '凑目标时长时只调语速';
  @override
  String get normalize => '统一音量';
  @override
  String timingResult({
    required Object source,
    required Object total,
    required Object speed,
  }) => '音频 ${source} 秒，处理后约 ${total} 秒，语速 ${speed} 倍';
  @override
  String get tooFar => '超出轻微变速的范围，请改台词或重做';
  @override
  String nativeTiming({required Object values}) => '引擎参数在合成页调整：${values}';
  @override
  String get revert => '还原';
  @override
  String get apply => '应用修改';
  @override
  String get redo => '重做这一段';
  @override
  String get generateOne => '生成这一段';
  @override
  String get textChanged => '台词已改，要重做才会更新音频';
  @override
  String get lockedNote => '已锁定。解锁后才能改动或重做';
  @override
  String get heldRunning => '正在生成，生成完才能修改';
  @override
  String get heldQueued => '在队列中，生成完才能修改';
  @override
  String get heldContext => '队列中的后续段落要接着这一段生成，生成完才能修改';
  @override
  String get heldLines => '其中有段落正用于这一批生成，生成结束后才能更换';
  @override
  String get heldProject => '正在生成，结束或取消后才能使用';
  @override
  String leaveTitle({required Object n}) => '第 ${n} 段的修改还没有应用';
  @override
  String get leaveMessage => '要先应用这些修改吗？';
  @override
  String get discardEdits => '放弃修改';
  @override
  String get keepEditing => '继续编辑';
  @override
  String get emptyDetails => '选一段，在这里听和修改';
  @override
  String get splitAfter => '在第几句后拆开';
  @override
  String get mergeNext => '和下一段合并';
  @override
  String reflow({required Object n}) => '按每段 ${n} 字重新分段';
  @override
  String get moveUp => '往前移';
  @override
  String get moveDown => '往后移';
  @override
  String get keepBoundary => '不和下一段合并';
  @override
  String get contextGroup => '和上一段的语气连起来（Qwen3）';
  @override
  String get sceneStart => '从这里重新开始';
  @override
  String get independentOnce => '这次不接上一段，重做';
  @override
  String get assisted => '借上一段的语气，重做一次';
  @override
  String get original => '听未裁剪的音频';
  @override
  String get saveChoice => '存为预设';
  @override
  String get ignore => '忽略提示';
  @override
  String get unignore => '恢复提示';
  @override
  String get deleteSegment => '删除这一段';
  @override
  String segmentDeleted({required Object n}) => '第 ${n} 段已删除';
  @override
  String get codesUsed => '接着上一段生成';
  @override
  String get audioUsed => '参考了上一段的音频';
  @override
  String get noPrior => '没有接上一段';
  @override
  String get scopeReset => 'LoRA、语言或参考音频变过，已重新开始';
  @override
  String get noCarry => '这个版本不往下接';
  @override
  String get changedPrior => '前面那段后来换过音频，这一段没有变';
  @override
  String checkSeam({required Object places}) => '请连着听 ${places} 的衔接';
  @override
  String get accelerating => '连续几段越说越快，后面不再接着生成，请听一下';
  @override
  String get acceleratingShort => '越说越快';
  @override
  String get seamShort => '衔接要听';
  @override
  String get cutOff => '可能没说完';
  @override
  String overLimit({required Object chars, required Object limit}) =>
      '这一段有 ${chars} 字，超过引擎一次能说的 ${limit} 字，请重新分段';
  @override
  String get overShort => '太长';
  @override
  String get contextFull => '参考音频和台词超出模型的上下文长度，请换短一些的参考音频，或把每段字数调小后重新分段';
  @override
  String get exportTitle => '导出配音';
  @override
  String exportSummary({required num n, required Object time}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '${n} 段，全长约 ${time}',
      );
  @override
  String get exportTrack => '一条完整的音轨';
  @override
  String get exportTrackNote => 'mix.wav，48 kHz 单声道';
  @override
  String get exportCaptions => '一份字幕';
  @override
  String get exportCaptionsNote => 'mix.srt，时间和音轨对齐';
  @override
  String get exportParts => '每一段和每一句的音频';
  @override
  String get exportPartsNote => '按顺序和角色命名';
  @override
  String exportEstimated({required Object list}) =>
      '第 ${list} 段的字幕分界是估算的，导出后请听一下这几处。';
  @override
  String exportEstimatedMore({required Object list, required Object n}) =>
      '第 ${list} 等 ${n} 段的字幕分界是估算的，导出后请听一下这几处。';
  @override
  String get goSee => '查看段落';
  @override
  String get exportNewFolder => '每次导出都放进新的文件夹';
  @override
  String get exporting => '正在导出';
  @override
  String get exported => '已导出';
  @override
  String get openFolder => '打开文件夹';
  @override
  String get toSegments => '回到段落';
  @override
  String get qcTitle => '质检';
  @override
  String qcSummary({required Object n, required Object bad}) =>
      '检查了 ${n} 段，${bad} 段有疑点';
  @override
  String qcFolderSummary({required Object n, required Object bad}) =>
      '检查了 ${n} 个文件，${bad} 个有疑点';
  @override
  String get qcIdle => '还没有检查';
  @override
  String get qcEmptyTitle => '检查音频里有没有问题';
  @override
  String get qcEmpty => '会检查音量、停顿、削波、语速和音高。装了配音质检模型，还能找出漏读、多读和错读，并建议字幕在哪里分开。';
  @override
  String get qcNoRecordings => '还没有音频可以检查';
  @override
  String get qcNoDoubts => '没有发现疑点';
  @override
  String get qcSettings => '设置';
  @override
  String get qcSettingsTitle => '质检设置';
  @override
  String get check => '检查';
  @override
  String get checkAgain => '重新检查';
  @override
  String get checking => '正在检查';
  @override
  String get checkFolder => '检查别的 WAV 文件夹';
  @override
  String get projectReport => '查看项目报告';
  @override
  String get selectSuspects => '选中所有有疑点的段落';
  @override
  String get doubtful => '有疑点';
  @override
  String get playAll => '连着听一遍';
  @override
  String get stopPlaying => '停止';
  @override
  String redoChosen({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(
        n,
        other: '重做选中的 ${n} 段',
      );
  @override
  String get redoOne => '选中重做';
  @override
  String get good => '正常';
  @override
  String get bad => '异常';
  @override
  String get verdict => '听过的结论';
  @override
  String get ignoreShort => '忽略';
  @override
  String heard({required Object text}) => '听起来是：${text}';
  @override
  String get suggestAt => '建议在';
  @override
  String get suggestBefore => '上次完整检查建议在';
  @override
  String get suggestSure => '分开字幕，可靠';
  @override
  String get suggestUnsure => '分开字幕，不可靠，请先听';
  @override
  String get whole => '整段';
  @override
  String labelled({
    required Object n,
    required Object wrong,
    required Object missed,
  }) => '已标注 ${n} 段，其中误报 ${wrong} 段、漏报 ${missed} 段。检查结果只供参考，不会改动音频。';
  @override
  String get qcReference => '检查结果只供参考，不会改动音频。';
  @override
  String pitchValue({required Object hz}) => '音高 ${hz} Hz';
  @override
  String similarity({required Object n}) => '说话人相似度 ${n}';
  @override
  String get changedTakes => '音频换过了，请重新检查';
  @override
  String get aliases => '读法对照';
  @override
  String get aliasesHelp => '按这里的读法念不算错读，例如 TTS 读作「提提艾斯」；读法留空表示不念。';
  @override
  String get aliasWord => '原文写法';
  @override
  String get aliasReading => '读法';
  @override
  String get aliasAdd => '添加一行';
  @override
  String get aliasRemove => '删除这一行';
  @override
  String get aliasNoWord => '有一行只填了读法，请补上原文写法';
  @override
  String aliasTwice({required Object word}) => '「${word}」填了不止一行，请只保留一行';
  @override
  String get badAliases => '读法对照的设置无法读取，请在质检的「设置」里重新填写';
  @override
  String qcSummaryBasic({required Object n, required Object bad}) =>
      '基础检查了 ${n} 段，${bad} 段有疑点';
  @override
  String qcFolderSummaryBasic({required Object n, required Object bad}) =>
      '基础检查了 ${n} 个文件，${bad} 个有疑点';
  @override
  String get qcNoDoubtsBasic => '基础检查没有发现问题，台词内容未检查。';
  @override
  String qcRestBasic({required Object n}) => '其余 ${n} 段的基础检查没有发现问题，台词内容未检查。';
  @override
  String qcNoDoubtsPart({required Object n}) => '没有发现疑点，其中 ${n} 段的台词内容未检查。';
  @override
  String get qcPromptTitle => '下载配音质检模型？';
  @override
  String get qcPrompt => '用来找出漏读、多读和错读，并建议字幕在哪里分开。只有质检要用，合成和导出不需要。';
  @override
  String qcPromptSize({required Object download, required Object disk}) =>
      '下载 ${download} · 需要约 ${disk} 可用空间';
  @override
  String qcPromptShort({required Object size}) =>
      '磁盘空间不足，还差 ${size}。清理磁盘后可以再下载。';
  @override
  String get qcPromptNote => '不下载也能检查音量、停顿、削波、语速和音高。以后可在「模型」页下载或删除。';
  @override
  String get qcPromptDownload => '下载并检查';
  @override
  String get qcPromptLater => '稍后再说';
  @override
  String get qcBasicOnly => '只做基础检查';
  @override
  String get qcNotSpeech => '没有检查漏读、多读、错读和字幕分界';
  @override
  String get qcNotSpeechNote => '这些需要配音质检模型。';
  @override
  String get qcOnlyBasic => '现在只能做基础检查';
  @override
  String get qcOnlyBasicNote => '漏读、多读、错读和字幕分界需要配音质检模型。';
  @override
  String qcDownload({required Object size}) => '下载（${size}）';
  @override
  String get qcDownloading => '正在下载配音质检模型';
  @override
  String get qcThenCheck => '装好后接着检查';
  @override
  String get qcPaused => '配音质检模型的下载已暂停';
  @override
  String get qcDownloadFailed => '配音质检模型没有装好';
  @override
  String get qcDamaged => '配音质检模型不完整或已损坏';
  @override
  String get qcDamagedNote => '修复只会重新下载损坏的文件，在那之前只能做基础检查。';
  @override
  String qcMeasuring({required Object done, required Object n}) =>
      '正在检查声音 ${done} / ${n}';
  @override
  String qcRecognizing({required Object done, required Object n}) =>
      '正在识别台词 ${done} / ${n}';
  @override
  String qcAligning({required Object done, required Object n}) =>
      '正在对齐字词 ${done} / ${n}';
  @override
  String get qcRunningNote => '可以离开这一页，检查会继续。';
  @override
  String get qcStop => '停止检查';
  @override
  String get qcFailed => '检查没有完成';
  @override
  String get qcOutOfMemory => '显存不足。请先停止引擎再检查，或改用 CPU（较慢）。';
  @override
  String get qcGpuUnavailable => '用不了选择的显卡。可以改用 CPU（较慢），或在「设置」里换一个设备。';
  @override
  String get qcExited => '质检程序意外退出了。请重试；如果还是这样，先关闭其他占用显卡或内存的程序。详细信息在「日志」里。';
  @override
  String qcLibraryMissing({required Object name}) =>
      '缺少 ${name}。请退出软件，把安装包重新解压到软件文件夹并覆盖原有文件。';
  @override
  String qcLibraryMismatch({required Object name}) =>
      '${name} 已损坏或来自其他版本。请退出软件，把安装包重新解压到软件文件夹并覆盖原有文件。';
  @override
  String get qcUseCpu => '用 CPU 检查';
  @override
  String get qcStopEngines => '停止引擎再检查';
  @override
  String get qcReady => '会检查声音、台词内容和字幕分界';
  @override
  String get qcReadyNote => '配音质检模型已安装。';
  @override
  String get qcFull => '检查了声音、台词内容和字幕分界';
  @override
  String qcPart({required Object n}) => '有 ${n} 段没有检查台词内容和字幕分界';
  @override
  String get qcPartNote => '重新检查就会一起检查。';
  @override
  String qcPartLong({required Object n}) =>
      '其中 ${n} 段超过 115 秒，质检模型处理不了。请拆短台词重新生成，再检查。';
  @override
  String get qcTooLong => '这段音频超过 115 秒，没有检查台词内容和字幕分界。';
  @override
  String get qcUnread => '这段音频没能识别，没有检查台词内容和字幕分界。请重新检查，或自己听一遍。';
  @override
  String get qcFellBackDriver => '显卡驱动没有安装或版本太旧，这次改用了 CPU。请安装最新的 NVIDIA 驱动。';
  @override
  String qcFellBackLibrary({required Object name}) =>
      '${name} 缺失或已损坏，这次改用了 CPU。请重新解压 CUDA 版安装包并覆盖原有文件。';
  @override
  String get qcFellBackGpu => '显卡用不了，这次改用了 CPU。';
  @override
  String get qcDevice => '设备';
  @override
  String get qcDeviceAuto => '自动';
  @override
  String get qcDeviceHelp => '识别台词用的设备。自动会优先用显卡，用不了时改用 CPU。';
  @override
  String get silence => '停顿太长';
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
  String get same => '音频重复';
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
  String get faster => '越说越快';
  @override
  String get drift => '说话人连续偏移';
  @override
  String get different => '和同组说话人差异较大';
  @override
  String get level => '音量偏差';
  @override
  String get tempo => '语速偏差';
  @override
  String get register => '提示：音高差异';
  @override
  String get loud => '音高且响';
  @override
  String get narrow => '提示：音域较窄';
  @override
  String versusGroup({
    required Object name,
    required Object value,
    required Object unit,
    required Object median,
  }) => '${name}：${value} ${unit}（同组中位数 ${median} ${unit}）';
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
  @override
  String get openEngineFolder => '打开引擎文件夹';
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
          'common.colon' => '：',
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
          'app.library' => 'LoRA / 参考音频',
          'app.jianying' => '剪映',
          'app.history' => '历史',
          'app.settings' => '设置',
          'app.logs' => '日志',
          'app.starting' => '正在启动',
          'app.startupFailed' => ({required Object error}) => '启动失败：${error}',
          'app.gateway' => '本地网关',
          'app.engineFailed' => ({required Object name}) => '「${name}」没有启动成功',
          'app.engineLoading' => ({required Object name}) => '正在加载「${name}」',
          'app.engineOnCpu' => ({required Object name}) => '「${name}」用不了显卡',
          'app.gatewayFailed' => '本地网关没有启动',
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
          'synthesis.elapsed' => ({required Object time}) => '正在生成 ${time}',
          'synthesis.loadingModel' => ({
            required Object time,
          }) => '正在加载模型 ${time}',
          'synthesis.allResults' => '查看全部',
          'synthesis.firstLoad' => '第一次可能要几分钟',
          'synthesis.generating' => '正在生成',
          'params.unsupportedReference' => '当前引擎版本不支持同时使用 LoRA 和参考音频',
          'params.incompatible' => ({
            required Object fields,
          }) => '这些设置已失效，请重新选择：${fields}',
          'params.title' => '参数',
          'params.refresh' => '刷新参数、LoRA 和参考音频',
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
          'params.random' => '随机',
          'params.auto' => '自动',
          'params.preview' => '试听',
          'params.chooseFolder' => '选择文件夹',
          'params.chooseFile' => '选择文件',
          'params.noAsset' => '不使用',
          'params.notInLibrary' => '未导入',
          'params.noReferences' => '还没有参考音频，点旁边的按钮导入',
          'params.noAssets' => '还没有导入',
          'params.required' => '必填',
          'params.tooSmall' => ({required Object min}) => '不能小于 ${min}',
          'params.tooLarge' => ({required Object max}) => '不能大于 ${max}',
          'params.notNumber' => '需要数字',
          'params.chooseAgain' => '请重新选择',
          'params.chooseRecording' => '导入参考音频',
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
          'engines.onDemand' => '收到请求时启动',
          'engines.onDemandHint' => '达到同时运行上限时请求失败，不会停止其他引擎。',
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
          'engines.problem.openEngineFolder' => '打开引擎文件夹',
          'engines.scanProblemsHint' => '它们缺少文件或内容有误，已跳过。详细原因在「日志」里。',
          'engines.runtimeInfo' => '运行信息',
          'library.kindReference' => '参考音频',
          'library.kindSpeakerEmbedding' => '说话人嵌入',
          'library.kindGptCondition' => '条件向量',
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
          'library.importReference' => '导入参考音频',
          'library.importTitle' => '导入参考音频',
          'library.type' => '类型',
          'library.allTypes' => '全部类型',
          'library.allEngines' => '全部引擎',
          'library.openFolder' => '打开文件夹',
          'library.import' => '导入',
          'library.readFailed' => ({
            required Object error,
          }) => '无法读取 LoRA / 参考音频。${error}',
          'library.reading' => '正在读取 LoRA / 参考音频',
          'library.empty' => '还没有 LoRA 模型或参考音频',
          'library.emptyHint' => '点「导入」，或把 LoRA 文件夹、LoRA 文件或音频文件拖到这里。',
          'library.unreadable' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(n, other: '有 ${n} 个文件夹无法读取'),
          'library.noMatches' => '没有符合筛选条件的项',
          'library.deleted' => ({required Object name}) => '已删除「${name}」',
          'library.openInExplorer' => '在资源管理器中打开',
          'library.imported' => ({required Object name}) => '已导入「${name}」',
          'library.name' => '名称',
          'library.referenceText' => '参考文本',
          'library.referenceTextHelp' => '与参考音频逐字一致，可留空。合成其他语言时建议留空。',
          'library.language' => '语言',
          'library.unreadableHint' => '文件夹里的内容不完整，已跳过。详细原因在「日志」里。',
          'library.nameRequired' => '请填写名称',
          'library.recordingLength' => ({
            required Object seconds,
          }) => '时长 ${seconds} 秒',
          'library.recordingLong' => ({
            required Object seconds,
            required Object kept,
          }) => '参考音频 ${seconds} 秒，建议 3–15 秒。已选取前 ${kept} 秒，可以改选其他部分。',
          'library.recordingShort' => ({
            required Object seconds,
          }) => '参考音频只有 ${seconds} 秒，建议 3–15 秒。',
          'library.readingRecording' => '正在读取参考音频',
          'library.selectedLength' => ({
            required Object seconds,
          }) => '已选 ${seconds} 秒',
          'library.dropRelease' => '松开鼠标即可导入',
          'library.dropUnsupported' => ({
            required Object weights,
            required Object formats,
          }) => '不能用这个文件。请拖入 LoRA 文件夹、LoRA 文件（${weights}）或音频文件（${formats}）。',
          'library.chooseAnother' => '重新选择',
          'library.kindLora' => 'LoRA 模型',
          'library.deleteTitle' => ({required Object name}) => '删除「${name}」？',
          'library.deleteMessage' => '只删除软件里的副本，原文件不受影响。',
          'models.title' => '模型',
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
            required Object source,
          }) => '正在下载（${source}）',
          'models.connecting' => '正在连接下载源',
          'models.speed' => ({required Object speed}) => '${speed}/s',
          'models.timeLeft' => ({required Object n}) => '剩余 ${n} 分钟',
          'models.verifying' => '正在校验下载的文件',
          'models.converting' => '正在转换成可用的模型',
          'models.checking' => '正在检查成品',
          'models.paused' => '已暂停',
          'models.damaged' => '文件不完整或已损坏',
          'models.damagedHint' => '请在文件夹中删除或移走它，再重新安装。',
          'models.showFile' => '打开所在文件夹',
          'models.existing' => '使用已有的模型文件',
          'models.existingHint' => 'GGUF 格式',
          'models.chooseFile' => '选择文件',
          'models.current' => ({required Object name}) => '正在使用：${name}',
          'models.yourFile' => '正在使用你选择的文件',
          'models.useDownloaded' => '改用下载版',
          'models.chooseExisting' => '选择已有的模型文件',
          'models.userFile' => ({required Object name}) => '${name}（你选择的文件）',
          'models.speechGroup' => '可选：配音质检 · 只有配音质检要用，合成不需要',
          'models.speechName' => '配音质检模型',
          'models.speechInstalled' => '配音质检模型已装好',
          'models.repair' => '修复',
          'models.repairHint' => '点「修复」只会重新下载损坏的文件。',
          'models.deleteSpeechTitle' => '删除配音质检模型？',
          'models.deleteSpeechMessage' => ({
            required Object size,
          }) => '会腾出 ${size}。之后质检只做基础检查；已有的报告、标注和已采用的字幕分界都会保留。',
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
          }) => '磁盘空间不足：需要 ${needed}，只剩 ${available}。请清理磁盘后再继续。',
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
          'problem.missingSpeakerEmbedding' => '缺少说话人嵌入。可以用训练时的参考音频重新提取。',
          'problem.damagedFile' => ({
            required Object detail,
          }) => '${detail} 已损坏或不完整。请换一个检查点，或重新复制。',
          'problem.incompleteCheckpoint' => ({
            required Object detail,
          }) => '这个检查点没有保存完整（${detail}），可能是训练中途断了。请选另一个。',
          'problem.fullModel' => '这是完整微调的模型，目前不支持。请用 LoRA 方式训练后再导入。',
          'problem.baseModelFolder' => '这是底模，不是训练结果。请选择保存训练结果的文件夹。',
          'problem.unsupportedVersion' => ({
            required Object detail,
          }) => '它是用 ${detail} 训练的，本软件不支持这个版本。请在支持的模型上重新训练。',
          'problem.unknownLora' => ({
            required Object detail,
          }) => '不支持的 LoRA 模型：${detail}。支持 Qwen3-TTS、IndexTTS 和 Irodori-TTS 的 LoRA。',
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
          }) => 'LoRA 强度要在 0 到 ${detail} 之间。',
          'problem.unsupportedPytorchFile' => ({
            required Object detail,
          }) => '无法读取这种 PyTorch 文件：${detail}。请在训练软件里改存为 safetensors 格式，或换一个检查点。',
          'problem.trainingStateFile' => ({
            required Object detail,
          }) => '${detail} 保存的是完整训练状态，用于继续训练，不能直接导入。请选择训练软件保存的 LoRA 文件夹，或在训练软件里单独导出 LoRA。',
          'problem.notALora' => ({
            required Object detail,
          }) => '${detail} 里没有 LoRA 权重。请选择训练软件保存的 LoRA 文件夹或文件。',
          'problem.speakerFailed' => ({
            required Object detail,
          }) => '没能提取说话人嵌入：${detail}。请重试；如果还是这样，详细信息在「日志」里。',
          'problem.unsafePytorchFile' => ({
            required Object detail,
          }) => '${detail} 里除了权重还有别的内容，这些内容没有运行。请只从可信的来源重新获取这个文件，或让作者提供 safetensors 格式。',
          'problem.checkRunning' => '正在质检。请等它完成，或先停止检查。',
          'problem.modelNotInstalled' => ({
            required Object detail,
          }) => '还没有安装这个模型，找不到文件：${detail}。请下载它，或选择电脑里已有的模型文件。',
          'problem.outOfMemory' => '显存不足。请关闭正在使用显卡的其他程序后重试，或改用更省显存的设置。',
          'problem.driverMissing' => '电脑里有 NVIDIA 显卡，但没有安装显卡驱动，引擎用不了显卡，只能用 CPU 或无法启动。请安装 NVIDIA 驱动，然后重新启动引擎。',
          'problem.driverOutdated' =>
            '显卡驱动版本太旧，引擎用不了显卡，只能用 CPU 或无法启动。请更新 NVIDIA 驱动，然后重新启动引擎。',
          'problem.gpuUnavailable' =>
            '引擎用不了设置里选择的显卡。请把设备改为「自动」；没有可用的 NVIDIA 显卡时会用 CPU，速度较慢。',
          'problem.gpuUnusable' =>
            '引擎用不了这张 NVIDIA 显卡，正在使用 CPU，速度较慢。请更新 NVIDIA 驱动并重启电脑，然后重新启动引擎。',
          'problem.gpuUnsupported' =>
            '引擎不支持这张 NVIDIA 显卡，只能用 CPU，速度较慢。需要 GTX 16 系、RTX 20 系或更新的显卡。',
          'problem.cudaLibraryMissing' => ({
            required Object detail,
          }) => '软件文件不完整，缺少 ${detail}，引擎用不了显卡，只能用 CPU 或无法启动。请退出软件，把 CUDA 版安装包重新解压到软件文件夹并覆盖原有文件；如果还是这样，把软件文件夹加入杀毒软件的信任列表。',
          'problem.cudaLibraryMismatch' => ({
            required Object detail,
          }) => '${detail} 已损坏或来自其他版本，引擎用不了显卡，只能用 CPU 或无法启动。请退出软件，把 CUDA 版安装包重新解压到软件文件夹并覆盖原有文件。',
          'problem.engineLibraryMissing' => ({
            required Object detail,
          }) => '软件文件不完整，缺少 ${detail}，引擎无法启动。请退出软件，把安装包重新解压到软件文件夹并覆盖原有文件；如果还是这样，把软件文件夹加入杀毒软件的信任列表。',
          'problem.engineLibraryMismatch' => ({
            required Object detail,
          }) => '${detail} 已损坏或来自其他版本，引擎无法启动。请退出软件，把安装包重新解压到软件文件夹并覆盖原有文件。',
          'problem.precisionUnsupported' =>
            '这张显卡不支持所选的精度（BF16 和 TF32 需要 RTX 30 系及以后的显卡）。可以恢复默认精度后再启动。',
          'problem.baseModelMismatch' => ({
            required Object detail,
          }) => '底模不匹配：所选的 LoRA、条件向量或说话人嵌入是用 ${detail} 训练的。请在「模型」页把引擎换成这个底模，或改选其他的。',
          'problem.baseModelMismatchPlain' =>
            '底模不匹配：所选的 LoRA、条件向量或说话人嵌入是用另一种底模训练的。请在「模型」页换成对应的底模，或改选其他的。',
          'problem.portInUse' => ({
            required Object detail,
          }) => '端口被占用：${detail} 正被其他程序使用，或被 Windows 保留。请换一个端口，或关闭那个程序后重试。',
          'problem.other' => '没有成功。请重试；如果还是这样，点左下角的「日志」查看详细信息。',
          'problem.engineSdkMissing' => ({
            required Object detail,
          }) => '这个引擎缺少 tts_studio_engine.py。请把它从 TTS Studio 工具箱的 sdk/python 文件夹复制到引擎文件夹 ${detail}，再重新启动引擎。',
          'problem.engineMissing' =>
            '软件文件不完整，缺少引擎程序。可能被杀毒软件删除了。请重新解压安装包；如果还是这样，把软件文件夹加入杀毒软件的信任列表。',
          'problem.engineExited' =>
            '引擎意外退出了。请重试；如果还是这样，先关闭其他占用显卡或内存的程序。详细信息在「日志」里。',
          'problem.engineTimeout' => '引擎启动超时。请重试；如果还是这样，先关闭其他占用显卡或内存的程序。',
          'problem.engineUnreachable' =>
            '连不上你填写的服务地址。请确认那个服务正在运行，再检查「引擎」页的服务地址。',
          'problem.audioUnsupported' => '不支持这种音频格式。请转换为 MP3、M4A 或 WAV 后重新选择。',
          'problem.audioUnreadable' => '这个文件无法读取，可能已损坏。请换一个音频文件。',
          'problem.audioTooShort' => '这段音频不足 0.1 秒。请选择完整的参考音频。',
          'training.fromProject' => '导入 LoRA 文件夹',
          'training.fromFile' => '导入 LoRA 文件（.zip / .safetensors / .bin / .pt）',
          'training.chooseProject' => '选择 LoRA 文件夹',
          'training.chooseFile' => '选择 LoRA 文件',
          'training.titleBoth' => '导入 LoRA 模型 / 条件向量',
          'training.titleLora' => '导入 LoRA 模型',
          'training.titleCondition' => '导入条件向量',
          'training.titleSpeaker' => '导入说话人嵌入',
          'training.scanning' => '正在读取所选文件',
          'training.scanningHint' => '只读取文件，不会改动原项目。',
          'training.empty' => '没有找到 LoRA 模型或条件向量',
          'training.emptyHint' => '支持 Irodori-TTS、Qwen3-TTS 的 LoRA，以及 IndexTTS 的 LoRA 和条件向量；不支持完整微调的模型。请选择训练的输出文件夹。',
          'training.chooseAgain' => '换一个文件夹',
          'training.unreadable' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(
                  n,
                  other: '有 ${n} 个文件夹没有读取权限，已跳过',
                ),
          'training.hint' => '可以多选，导入后试听比较。',
          'training.selected' => ({required Object n}) => '已选 ${n} 个',
          'training.finalStage' => '最终版',
          'training.saved' => '已保存的版本',
          'training.best' => '最佳',
          'training.bestStep' => ({required Object n}) => '最佳（第 ${n} 步）',
          'training.step' => ({required Object n}) => '第 ${n} 步',
          'training.epoch' => ({required Object n}) => '第 ${n} 轮',
          'training.kindLora' => 'LoRA 模型',
          'training.kindSpeaker' => '说话人嵌入',
          'training.kindCondition' => '条件向量',
          'training.base' => '底模',
          'training.baseQuestion' => '训练用的底模',
          'training.baseUnknown' => '文件里没有写明训练用的底模，请选择',
          'training.chooseBase' => '选择底模',
          'training.evidenceConfig' => '来自训练配置',
          'training.evidenceRecord' => '来自文件附带的记录',
          'training.evidenceTensors' => '根据模型结构判断',
          'training.evidenceUser' => '由你选择',
          'training.stateImported' => '已导入',
          'training.adjust' => '调整',
          'training.adjustTitle' => ({required Object name}) => '调整「${name}」',
          'training.name' => '名称',
          'training.strength' => 'LoRA 强度',
          'training.strengthHelp' => '相似度不够时调高，发音不清或失真时调低。',
          'training.done' => '完成',
          'training.extract' => '提取说话人嵌入',
          'training.extractTitle' => ({
            required Object name,
          }) => '为「${name}」提取说话人嵌入',
          'training.confirmAudio' => '请确认下面就是训练时用的参考音频。',
          'training.chooseAudio' => '没有在训练文件夹中找到参考音频，请选择训练时用的那一段。',
          'training.audio' => '训练时用的参考音频',
          'training.audioHelp' => '用其他音频会得到不同的说话人嵌入。',
          'training.notChosen' => '未选择',
          'training.needsBase' => ({
            required Object name,
          }) => '提取时要用底模 ${name}，请先下载。装好后就可以继续。',
          'training.startExtract' => '提取',
          'training.extracting' => '正在提取说话人嵌入',
          'training.extracted' => '已提取说话人嵌入',
          'training.hintSingle' => '已选中最终版。可以多选，导入后试听比较。',
          'training.selectAll' => '全选',
          'training.selectNone' => '全不选',
          'training.withConditionFolder' => '导入 LoRA / 条件向量文件夹',
          'training.withConditionFile' =>
            '导入 LoRA / 条件向量文件（.zip / .safetensors / .bin / .pt）',
          'guide.title' => '首次使用引导',
          'guide.skip' => '跳过引导',
          'guide.tutorial' => '使用教程',
          'guide.tutorialChinese' => '使用教程',
          'guide.tutorialHint' => '在浏览器中打开',
          'guide.reopen' => '首次使用引导',
          'guide.open' => '打开',
          'guide.stepModel' => '底模',
          'guide.stepSpeaker' => 'LoRA 模型 / 参考音频',
          'guide.stepListen' => '试听',
          'guide.trained' => 'LoRA 模型',
          'guide.recording' => '参考音频（zero-shot）',
          'guide.modelUnknown' => 'LoRA 模型只能用于训练它的底模。',
          'guide.identify' => '从 LoRA 文件夹识别底模',
          'guide.recommended' => '推荐',
          'guide.emotion' => '可单独控制情感',
          'guide.noDownload' => ({
            required Object name,
          }) => '软件内暂时不能下载 ${name}，请选择你已有的 GGUF 文件。',
          'guide.choose' => '请选择',
          'guide.noneYet' => '未添加',
          'guide.reference' => '参考音频',
          'guide.referenceHint' => '3–15 秒，单人',
          'guide.indexReference' => 'IndexTTS 使用 LoRA 或条件向量时仍需参考音频',
          'guide.text' => '要说的话',
          'guide.listen' => '生成并试听',
          'guide.listenHint' => '第一次要加载模型，可能要几分钟。',
          'guide.success' => '生成成功。以后在「合成」页输入文字即可生成。',
          'guide.finish' => '完成',
          'guide.needModel' => '先完成第 1 步',
          'guide.needSpeaker' => '先完成第 2 步',
          'guide.engineMissing' => '软件文件不完整，缺少对应的引擎。请重新解压安装包。',
          'guide.sampleZh' => '你好，很高兴认识你。今天天气不错，我们一起出去走走吧。',
          'guide.sampleJa' => 'こんにちは。今日はとてもいい天気ですね。一緒に散歩に行きましょう。',
          'guide.sampleEn' => 'Hello, nice to meet you. The weather is lovely today, so let\'s go for a walk.',
          'guide.next' => '下一步',
          'guide.usingLora' => ({required Object name}) => '正在使用「${name}」',
          'guide.regenerate' => '再生成一次',
          'guide.lighter' => '显存占用更少',
          'guide.trainedOrCondition' => 'LoRA 模型 / 条件向量',
          'guide.languages' => ({required Object n}) => '${n} 种语言',
          'guide.chooseModel' => '先选择底模',
          'guide.installModel' => '先安装所选的底模',
          'guide.chooseSpeaker' => '先选择 LoRA 模型或参考音频',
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
          'history.saveRecording' => '存为参考音频',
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
          'history.newResults' => ({required Object n}) => '显示 ${n} 条新结果',
          'history.warningShort' => '请听一遍确认',
          'jianying.title' => '剪映配音',
          _ => null,
        } ??
        switch (path) {
          'jianying.intro' => '剪映「文本朗读」改用本地引擎生成，使用下方的设置；在剪映里选哪个朗读音色都一样。',
          'jianying.stepGateway' => '网关运行中',
          'jianying.stepEngine' => '引擎就绪',
          'jianying.stepInjected' => '剪映已注入',
          'jianying.interface' => '接口',
          'jianying.stopGateway' => '停止网关',
          'jianying.startGateway' => '启动网关',
          'jianying.injected' => '已注入',
          'jianying.injecting' => '注入中',
          'jianying.unresponsive' => '无响应',
          'jianying.offline' => '未连接',
          'jianying.injection' => '剪映注入',
          'jianying.process' => '剪映进程',
          'jianying.port' => '网关端口',
          'jianying.reinject' => '重新注入',
          'jianying.inject' => '注入剪映',
          'jianying.dubbingEngine' => '引擎',
          'jianying.saveHistory' => '保存到历史',
          'jianying.chooseEngine' => '先选择一个引擎。',
          'jianying.engineRequired' =>
            '引擎就绪后才能编辑参数。引擎未运行时，剪映任务会失败，除非在引擎页打开了「收到请求时启动」。',
          'jianying.dubbingSettings' => '配音设置',
          'jianying.useDraft' => '使用合成页参数',
          'jianying.draftMismatch' => '合成页选的不是这个引擎，先在合成页切换到它',
          'jianying.draftApplied' => '已使用合成页参数',
          'jianying.defaultsApplied' => '已恢复默认参数',
          'jianying.failed' => '没有连上剪映。请关闭剪映后重新打开，再点「注入剪映」。',
          'settings.appearance' => '外观',
          'settings.gateway' => '网关',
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
          'settings.restartToApply' => '已保存，重启网关后生效',
          'settings.restartNow' => '立即重启',
          'settings.gatewayFooter' => '修改后要重启网关才生效。选「局域网」后，同一网络里的其他设备也能访问。',
          'settings.listenAddress' => '监听地址',
          'settings.localOnly' => '仅本机 (127.0.0.1)',
          'settings.lan' => '局域网 (0.0.0.0)',
          'settings.port' => '端口',
          'settings.gatewayAutoStart' => '随 TTS Studio 启动',
          'settings.gatewayHint' => 'HTTP 接口：POST /tts。剪映配音也使用网关。',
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
          'settings.assetDir' => 'LoRA / 参考音频文件夹',
          'settings.engineDirs' => '引擎目录',
          'settings.engineDirsHelp' => '扫描这些目录下含 engine.json 的子文件夹，多个目录用分号分隔。',
          'settings.settingsFile' => '设置文件',
          'settings.showSettingsFile' => '打开设置文件位置',
          'settings.otherPort' => '换一个端口',
          'settings.portChanged' => ({
            required Object port,
          }) => '已改用端口 ${port}。填过旧地址的软件需要改成新地址。',
          'settings.general' => '常规',
          'production.title' => '配音项目',
          'production.actor' => '角色 / 风格（可选）',
          'production.badRange' => '时间范围无效，请检查起止位置和字幕分界',
          'production.reference' => '存为参考音频',
          'production.start' => '起点（秒）',
          'production.end' => '终点（秒）',
          'production.relink' => '编辑与重新关联',
          'production.missingStyle' => '请检查失效或不兼容的设置',
          'production.randomSeed' => '每次随机种子',
          'production.literal' => '参考文本要写音频里实际说的话，不是要合成的台词。',
          'production.audition' => '选择试听片段',
          'production.saveStyle' => '同时保存为风格预设',
          'production.duplicate' => '名称已存在，请换一个名称',
          'production.missingTake' => ({
            required Object n,
          }) => '第 ${n} 段还没有音频，或台词改过没有重做',
          'production.badTiming' => ({
            required Object n,
          }) => '第 ${n} 段的时长或变速设置无法实现，请调整',
          'production.uncertainSplit' => '还没有可靠的字幕分界。请先在台词之间设定分界时间，再拆开',
          'production.startTitle' => '把台词变成一整段配音',
          'production.stepPaste' => '贴台词',
          'production.stepChoices' => '选 LoRA / 参考音频',
          'production.stepGenerate' => '生成',
          'production.stepListen' => '逐段听和重做',
          'production.stepExport' => '导出',
          'production.placeholder' => '把台词贴在这里。写成“林晚：有人吗？”就能自动分出角色。',
          'production.importText' => '导入 TXT',
          'production.notUtf8' => '这个文件不是 UTF-8 编码。请另存为 UTF-8 后再导入',
          'production.useSynthesisText' => '用合成页的台词',
          'production.noSynthesisText' => '合成页还没有台词',
          'production.toPreview' => '下一步：预览分段',
          'production.resume' => '继续以前的项目',
          'production.noRecent' => '还没有打开过项目',
          'production.lastOpened' => ({
            required Object n,
            required Object done,
          }) => '上次打开 · ${n} 段，完成 ${done} 段',
          'production.continueProject' => '继续',
          'production.back' => '返回',
          'production.newTitle' => '新的配音项目',
          'production.append' => '追加台词',
          'production.discard' => '放弃',
          'production.discarded' => '台词已放弃',
          'production.create' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(n, other: '创建 ${n} 段'),
          'production.appendCount' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(n, other: '追加 ${n} 段'),
          'production.script' => '台词',
          'production.splitInto' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(n, other: '会分成 ${n} 段'),
          'production.previewEmpty' => '贴上台词，这里就会显示怎么分段',
          'production.labels' => '识别「角色：台词」',
          'production.breakLines' => '换行就分段',
          'production.limit' => '一段最多',
          'production.chars' => '字',
          'production.group' => '几句合成一段',
          'production.single' => '一句一段',
          'production.roles' => '角色',
          'production.rolesHint' => '先都用合成页当前的设置',
          'production.rolesHintAppend' => '已有的角色用项目里的设置',
          'production.narratorField' => '没写角色的台词算作',
          'production.narrator' => '旁白',
          'production.untitled' => '未命名',
          'production.choiceProblem' => ({
            required Object role,
            required Object reason,
          }) => '${role}：${reason}',
          'production.saveTo' => '保存到',
          'production.changeLocation' => '更改',
          'production.nameAndPlace' => '名称和位置',
          'production.projectName' => '项目名称',
          'production.defaultPlace' => '用默认位置',
          'production.newProject' => '新建项目',
          'production.open' => '打开项目',
          'production.recent' => '继续上次的项目',
          'production.rename' => '重命名',
          'production.showFolder' => '打开所在文件夹',
          'production.progress' => ({
            required Object done,
            required Object n,
          }) => '${done} / ${n} 段完成',
          'production.progressLength' => ({
            required Object done,
            required Object n,
            required Object time,
          }) => '${done} / ${n} 段完成 · 全长约 ${time}',
          'production.inspect' => '质检',
          'production.export' => '导出',
          'production.exportBlocked' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(
                  n,
                  other: '还差 ${n} 段，全部生成完才能导出',
                ),
          'production.generateRest' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(n, other: '生成剩余 ${n} 段'),
          'production.continueQueue' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(n, other: '继续生成 ${n} 段'),
          'production.generateOptions' => '生成设置',
          'production.retryFailed' => '只重试失败的段落',
          'production.countSegments' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(n, other: '${n} 段'),
          'production.qwenOnly' => '仅 Qwen3',
          'production.byLora' => '相同的 LoRA / 参考音频排在一起生成',
          'production.continuity' => '前后段连贯（实验）',
          'production.continuityOff' => '关闭，每段独立生成',
          'production.continuityCodes' => '接着上一段生成',
          'production.continuityAudio' => '参考上一段的音频生成',
          'production.continuityHint' =>
            '按台词顺序生成，保留固定的参考音频，只借同角色的上一段（最多 8 秒）。旧音频、有疑点的段落、空行和重新开始的地方不会往下接。',
          'production.generating' => ({required Object n}) => '正在生成第 ${n} 段',
          'production.batchNote' => ({
            required Object step,
            required Object total,
          }) => '这一批 ${step} / ${total} · 其他段落可以照常修改',
          'production.loadingEngine' => ({
            required Object name,
            required Object n,
          }) => '正在启动 ${name}，准备生成第 ${n} 段',
          'production.pauseAfter' => '本段完成后暂停',
          'production.pausing' => '这一段完成后就暂停',
          'production.cancelling' => '正在取消',
          'production.paused' => '已暂停',
          'production.pausedNote' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(
                  n,
                  other: '还剩 ${n} 段没有生成，已完成的都保留',
                ),
          'production.clearQueue' => '清空队列',
          'production.someFailed' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(n, other: '${n} 段生成失败'),
          'production.someFailedNote' => '点开段落查看原因；以前的版本都保留',
          'production.assetGone' => ({
            required Object name,
            required Object path,
          }) => '找不到「${name}」：${path}。它可能已被移动或删除，请重新选择后重试。',
          'production.rest' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(n, other: '${n} 段还没有生成'),
          'production.restChanged' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(n, other: '${n} 段台词已改'),
          'production.restBoth' => ({
            required Object rest,
            required Object changed,
          }) => '${rest}，${changed}',
          'production.restNote' => '生成可随时暂停，已完成的段落会保留',
          'production.finished' => '全部生成完了',
          'production.finishedReview' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(
                  n,
                  other: '还有 ${n} 段待复核，听过没问题就可以导出',
                ),
          'production.finishedClean' => '没有待复核的段落，可以导出了',
          'production.onlyReview' => '只看待复核',
          'production.synthesisBusy' => '合成页正在生成，完成后再继续',
          'production.allRoles' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(n, other: '全部 ${n} 个角色'),
          'production.fewerRoles' => '收起',
          'production.mixedChoices' => '多种设置',
          'production.changeChoice' => 'LoRA / 参考音频',
          'production.choiceFor' => ({
            required Object role,
          }) => '${role} · LoRA / 参考音频',
          'production.noChoice' => '选择 LoRA / 参考音频',
          'production.synthesisChoice' => '用合成页当前的设置',
          'production.presetChoices' => '预设（点三角先试听）',
          'production.loraModels' => 'LoRA 模型',
          'production.recordings' => '参考音频',
          'production.conditions' => '条件向量 / 说话人嵌入',
          'production.recordingsWith' => '引擎',
          'production.noMatches' => '没有符合的项',
          'production.searchChoices' => '搜索',
          'production.listenChoice' => '试听',
          'production.noPreview' => '没有试听音频',
          'production.noEngineFits' => '没有能用它的引擎',
          'production.needsModel' => ({
            required Object name,
          }) => '需要 ${name} 底模',
          'production.saveChoiceOf' => ({
            required Object n,
          }) => '把第 ${n} 段的设置存为预设',
          'production.changeChoiceTitle' => ({
            required Object name,
          }) => '换成“${name}”？',
          'production.changeEngine' => ({
            required Object name,
            required Object engine,
          }) => '“${name}”用 ${engine} 生成，和现在的引擎不同，第一次生成前要先载入它。',
          'production.changeRedo' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(
                  n,
                  other: '${n} 段已有的音频要重做，旧的留在“版本”里。',
                ),
          'production.changeLocked' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(n, other: '${n} 段已锁定，保持不变。'),
          'production.changeConfirm' => '更换',
          'production.choiceChanged' => ({
            required Object name,
          }) => '已换成“${name}”',
          'production.allLocked' => '这些段落都已锁定',
          'production.all' => '全部',
          'production.unfinished' => '未完成',
          'production.review' => '待复核',
          'production.selectAll' => '全选',
          'production.selectSegment' => ({required Object n}) => '选择第 ${n} 段',
          'production.selectReview' => '选中所有待复核的段落',
          'production.acceptBatch' => '采用全部可靠的字幕分界',
          'production.boundariesUsed' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(n, other: '已采用 ${n} 段的字幕分界'),
          'production.nothingSelectable' => '没有能选的段落',
          'production.selectedCount' => ({required Object n}) => '已选 ${n} 段',
          'production.byRole' => '按角色选',
          'production.selectFlagged' => '选中待复核',
          'production.redoSelected' => '重做所选',
          'production.clearSelection' => '取消选择',
          'production.stateDone' => '已完成',
          'production.stateReview' => '待复核',
          'production.stateFailed' => '失败',
          'production.stateRunning' => '正在生成',
          'production.stateQueued' => '等待生成',
          'production.stateMissing' => '还没生成',
          'production.stateStale' => '台词已改',
          'production.lockedHint' => '已锁定，不会被重做',
          'production.listen' => '试听',
          'production.retry' => '重试',
          'production.seconds' => ({required Object n}) => '${n} 秒',
          'production.emptyUnfinished' => '都生成好了',
          'production.emptyReview' => '没有待复核的段落',
          'production.emptyProject' => '项目里没有段落',
          'production.segmentList' => '段落',
          'production.segment' => ({required Object n}) => '第 ${n} 段',
          'production.previousSegment' => '上一段',
          'production.nextSegment' => '下一段',
          'production.lock' => '锁定，重做时跳过',
          'production.unlock' => '解锁',
          'production.recording' => '音频',
          'production.processed' => '处理后',
          'production.neighbours' => '连同前后段',
          'production.listenMode' => '试听方式',
          'production.onTrack' => ({
            required Object from,
            required Object to,
          }) => '在整条音轨的 ${from} 到 ${to}',
          'production.captionsHint' => '一行是一条字幕',
          'production.captionsCutHint' => '一行是一条字幕，中间是分界时间',
          'production.caption' => ({required Object n}) => '第 ${n} 条字幕',
          'production.setCut' => '设定分界',
          'production.cutAt' => '分界时间',
          'production.cutHelp' => '上一句在音频里结束的时间。留空由导出时估算',
          'production.clearCut' => '不设定',
          'production.listenHere' => '听这个位置',
          'production.estimatedCuts' => '字幕分界会在导出时估算',
          'production.suggestedCuts' => ({
            required Object times,
          }) => '建议分界 ${times}，可靠',
          'production.suggestedCutsUnsure' => ({
            required Object times,
          }) => '建议分界 ${times}，不可靠，请先听',
          'production.useCuts' => '采用',
          'production.cutsIncomplete' => '每两句之间都要设定分界，或者全部不设定',
          'production.versions' => '版本',
          'production.versionsHint' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(n, other: '共 ${n} 个，重做不会覆盖旧的'),
          'production.inUse' => '正在用',
          'production.useVersion' => '用这个',
          'production.versionInfo' => ({required Object seed}) => '种子 ${seed}',
          'production.timing' => '时长和停顿',
          'production.timingSummary' => ({
            required Object speed,
            required Object pause,
          }) => '${speed} 倍 · 段后停 ${pause} 秒',
          'production.timingSummaryLast' => ({
            required Object speed,
          }) => '${speed} 倍',
          'production.speed' => '语速',
          'production.speedUnit' => '倍',
          'production.pitch' => '音高',
          'production.pitchUnit' => '半音',
          'production.secondsUnit' => '秒',
          'production.sentencePause' => '句子之间停',
          'production.segmentPause' => '和下一段之间停',
          'production.target' => '整段目标时长',
          'production.noTarget' => '0 表示不限',
          'production.lockGaps' => '停顿固定不变',
          'production.lockGapsHint' => '凑目标时长时只调语速',
          'production.normalize' => '统一音量',
          'production.timingResult' => ({
            required Object source,
            required Object total,
            required Object speed,
          }) => '音频 ${source} 秒，处理后约 ${total} 秒，语速 ${speed} 倍',
          'production.tooFar' => '超出轻微变速的范围，请改台词或重做',
          'production.nativeTiming' => ({
            required Object values,
          }) => '引擎参数在合成页调整：${values}',
          'production.revert' => '还原',
          'production.apply' => '应用修改',
          'production.redo' => '重做这一段',
          'production.generateOne' => '生成这一段',
          'production.textChanged' => '台词已改，要重做才会更新音频',
          'production.lockedNote' => '已锁定。解锁后才能改动或重做',
          'production.heldRunning' => '正在生成，生成完才能修改',
          'production.heldQueued' => '在队列中，生成完才能修改',
          'production.heldContext' => '队列中的后续段落要接着这一段生成，生成完才能修改',
          'production.heldLines' => '其中有段落正用于这一批生成，生成结束后才能更换',
          'production.heldProject' => '正在生成，结束或取消后才能使用',
          'production.leaveTitle' => ({
            required Object n,
          }) => '第 ${n} 段的修改还没有应用',
          'production.leaveMessage' => '要先应用这些修改吗？',
          'production.discardEdits' => '放弃修改',
          'production.keepEditing' => '继续编辑',
          'production.emptyDetails' => '选一段，在这里听和修改',
          'production.splitAfter' => '在第几句后拆开',
          'production.mergeNext' => '和下一段合并',
          'production.reflow' => ({required Object n}) => '按每段 ${n} 字重新分段',
          'production.moveUp' => '往前移',
          'production.moveDown' => '往后移',
          'production.keepBoundary' => '不和下一段合并',
          'production.contextGroup' => '和上一段的语气连起来（Qwen3）',
          'production.sceneStart' => '从这里重新开始',
          'production.independentOnce' => '这次不接上一段，重做',
          'production.assisted' => '借上一段的语气，重做一次',
          'production.original' => '听未裁剪的音频',
          'production.saveChoice' => '存为预设',
          'production.ignore' => '忽略提示',
          'production.unignore' => '恢复提示',
          'production.deleteSegment' => '删除这一段',
          'production.segmentDeleted' => ({required Object n}) => '第 ${n} 段已删除',
          'production.codesUsed' => '接着上一段生成',
          'production.audioUsed' => '参考了上一段的音频',
          'production.noPrior' => '没有接上一段',
          'production.scopeReset' => 'LoRA、语言或参考音频变过，已重新开始',
          'production.noCarry' => '这个版本不往下接',
          'production.changedPrior' => '前面那段后来换过音频，这一段没有变',
          'production.checkSeam' => ({
            required Object places,
          }) => '请连着听 ${places} 的衔接',
          'production.accelerating' => '连续几段越说越快，后面不再接着生成，请听一下',
          'production.acceleratingShort' => '越说越快',
          'production.seamShort' => '衔接要听',
          'production.cutOff' => '可能没说完',
          'production.overLimit' => ({
            required Object chars,
            required Object limit,
          }) => '这一段有 ${chars} 字，超过引擎一次能说的 ${limit} 字，请重新分段',
          'production.overShort' => '太长',
          'production.contextFull' =>
            '参考音频和台词超出模型的上下文长度，请换短一些的参考音频，或把每段字数调小后重新分段',
          'production.exportTitle' => '导出配音',
          'production.exportSummary' =>
            ({required num n, required Object time}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(n, other: '${n} 段，全长约 ${time}'),
          'production.exportTrack' => '一条完整的音轨',
          'production.exportTrackNote' => 'mix.wav，48 kHz 单声道',
          'production.exportCaptions' => '一份字幕',
          'production.exportCaptionsNote' => 'mix.srt，时间和音轨对齐',
          'production.exportParts' => '每一段和每一句的音频',
          'production.exportPartsNote' => '按顺序和角色命名',
          'production.exportEstimated' => ({
            required Object list,
          }) => '第 ${list} 段的字幕分界是估算的，导出后请听一下这几处。',
          'production.exportEstimatedMore' => ({
            required Object list,
            required Object n,
          }) => '第 ${list} 等 ${n} 段的字幕分界是估算的，导出后请听一下这几处。',
          'production.goSee' => '查看段落',
          'production.exportNewFolder' => '每次导出都放进新的文件夹',
          'production.exporting' => '正在导出',
          'production.exported' => '已导出',
          'production.openFolder' => '打开文件夹',
          'production.toSegments' => '回到段落',
          'production.qcTitle' => '质检',
          'production.qcSummary' => ({
            required Object n,
            required Object bad,
          }) => '检查了 ${n} 段，${bad} 段有疑点',
          'production.qcFolderSummary' => ({
            required Object n,
            required Object bad,
          }) => '检查了 ${n} 个文件，${bad} 个有疑点',
          'production.qcIdle' => '还没有检查',
          'production.qcEmptyTitle' => '检查音频里有没有问题',
          'production.qcEmpty' =>
            '会检查音量、停顿、削波、语速和音高。装了配音质检模型，还能找出漏读、多读和错读，并建议字幕在哪里分开。',
          'production.qcNoRecordings' => '还没有音频可以检查',
          'production.qcNoDoubts' => '没有发现疑点',
          'production.qcSettings' => '设置',
          'production.qcSettingsTitle' => '质检设置',
          'production.check' => '检查',
          'production.checkAgain' => '重新检查',
          'production.checking' => '正在检查',
          'production.checkFolder' => '检查别的 WAV 文件夹',
          'production.projectReport' => '查看项目报告',
          'production.selectSuspects' => '选中所有有疑点的段落',
          'production.doubtful' => '有疑点',
          'production.playAll' => '连着听一遍',
          'production.stopPlaying' => '停止',
          'production.redoChosen' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('zh'))(n, other: '重做选中的 ${n} 段'),
          'production.redoOne' => '选中重做',
          'production.good' => '正常',
          'production.bad' => '异常',
          'production.verdict' => '听过的结论',
          'production.ignoreShort' => '忽略',
          'production.heard' => ({required Object text}) => '听起来是：${text}',
          'production.suggestAt' => '建议在',
          'production.suggestBefore' => '上次完整检查建议在',
          'production.suggestSure' => '分开字幕，可靠',
          'production.suggestUnsure' => '分开字幕，不可靠，请先听',
          'production.whole' => '整段',
          'production.labelled' => ({
            required Object n,
            required Object wrong,
            required Object missed,
          }) => '已标注 ${n} 段，其中误报 ${wrong} 段、漏报 ${missed} 段。检查结果只供参考，不会改动音频。',
          'production.qcReference' => '检查结果只供参考，不会改动音频。',
          'production.pitchValue' => ({required Object hz}) => '音高 ${hz} Hz',
          'production.similarity' => ({required Object n}) => '说话人相似度 ${n}',
          'production.changedTakes' => '音频换过了，请重新检查',
          'production.aliases' => '读法对照',
          'production.aliasesHelp' => '按这里的读法念不算错读，例如 TTS 读作「提提艾斯」；读法留空表示不念。',
          'production.aliasWord' => '原文写法',
          'production.aliasReading' => '读法',
          'production.aliasAdd' => '添加一行',
          'production.aliasRemove' => '删除这一行',
          'production.aliasNoWord' => '有一行只填了读法，请补上原文写法',
          'production.aliasTwice' => ({
            required Object word,
          }) => '「${word}」填了不止一行，请只保留一行',
          'production.badAliases' => '读法对照的设置无法读取，请在质检的「设置」里重新填写',
          'production.qcSummaryBasic' => ({
            required Object n,
            required Object bad,
          }) => '基础检查了 ${n} 段，${bad} 段有疑点',
          'production.qcFolderSummaryBasic' => ({
            required Object n,
            required Object bad,
          }) => '基础检查了 ${n} 个文件，${bad} 个有疑点',
          'production.qcNoDoubtsBasic' => '基础检查没有发现问题，台词内容未检查。',
          'production.qcRestBasic' => ({
            required Object n,
          }) => '其余 ${n} 段的基础检查没有发现问题，台词内容未检查。',
          'production.qcNoDoubtsPart' => ({
            required Object n,
          }) => '没有发现疑点，其中 ${n} 段的台词内容未检查。',
          'production.qcPromptTitle' => '下载配音质检模型？',
          'production.qcPrompt' => '用来找出漏读、多读和错读，并建议字幕在哪里分开。只有质检要用，合成和导出不需要。',
          'production.qcPromptSize' => ({
            required Object download,
            required Object disk,
          }) => '下载 ${download} · 需要约 ${disk} 可用空间',
          'production.qcPromptShort' => ({
            required Object size,
          }) => '磁盘空间不足，还差 ${size}。清理磁盘后可以再下载。',
          'production.qcPromptNote' => '不下载也能检查音量、停顿、削波、语速和音高。以后可在「模型」页下载或删除。',
          'production.qcPromptDownload' => '下载并检查',
          'production.qcPromptLater' => '稍后再说',
          'production.qcBasicOnly' => '只做基础检查',
          'production.qcNotSpeech' => '没有检查漏读、多读、错读和字幕分界',
          'production.qcNotSpeechNote' => '这些需要配音质检模型。',
          'production.qcOnlyBasic' => '现在只能做基础检查',
          'production.qcOnlyBasicNote' => '漏读、多读、错读和字幕分界需要配音质检模型。',
          'production.qcDownload' => ({required Object size}) => '下载（${size}）',
          'production.qcDownloading' => '正在下载配音质检模型',
          'production.qcThenCheck' => '装好后接着检查',
          'production.qcPaused' => '配音质检模型的下载已暂停',
          'production.qcDownloadFailed' => '配音质检模型没有装好',
          'production.qcDamaged' => '配音质检模型不完整或已损坏',
          'production.qcDamagedNote' => '修复只会重新下载损坏的文件，在那之前只能做基础检查。',
          'production.qcMeasuring' => ({
            required Object done,
            required Object n,
          }) => '正在检查声音 ${done} / ${n}',
          'production.qcRecognizing' => ({
            required Object done,
            required Object n,
          }) => '正在识别台词 ${done} / ${n}',
          'production.qcAligning' => ({
            required Object done,
            required Object n,
          }) => '正在对齐字词 ${done} / ${n}',
          'production.qcRunningNote' => '可以离开这一页，检查会继续。',
          'production.qcStop' => '停止检查',
          'production.qcFailed' => '检查没有完成',
          'production.qcOutOfMemory' => '显存不足。请先停止引擎再检查，或改用 CPU（较慢）。',
          'production.qcGpuUnavailable' =>
            '用不了选择的显卡。可以改用 CPU（较慢），或在「设置」里换一个设备。',
          'production.qcExited' =>
            '质检程序意外退出了。请重试；如果还是这样，先关闭其他占用显卡或内存的程序。详细信息在「日志」里。',
          'production.qcLibraryMissing' => ({
            required Object name,
          }) => '缺少 ${name}。请退出软件，把安装包重新解压到软件文件夹并覆盖原有文件。',
          'production.qcLibraryMismatch' => ({
            required Object name,
          }) => '${name} 已损坏或来自其他版本。请退出软件，把安装包重新解压到软件文件夹并覆盖原有文件。',
          'production.qcUseCpu' => '用 CPU 检查',
          'production.qcStopEngines' => '停止引擎再检查',
          'production.qcReady' => '会检查声音、台词内容和字幕分界',
          'production.qcReadyNote' => '配音质检模型已安装。',
          'production.qcFull' => '检查了声音、台词内容和字幕分界',
          'production.qcPart' => ({
            required Object n,
          }) => '有 ${n} 段没有检查台词内容和字幕分界',
          'production.qcPartNote' => '重新检查就会一起检查。',
          'production.qcPartLong' => ({
            required Object n,
          }) => '其中 ${n} 段超过 115 秒，质检模型处理不了。请拆短台词重新生成，再检查。',
          'production.qcTooLong' => '这段音频超过 115 秒，没有检查台词内容和字幕分界。',
          'production.qcUnread' => '这段音频没能识别，没有检查台词内容和字幕分界。请重新检查，或自己听一遍。',
          'production.qcFellBackDriver' =>
            '显卡驱动没有安装或版本太旧，这次改用了 CPU。请安装最新的 NVIDIA 驱动。',
          'production.qcFellBackLibrary' => ({
            required Object name,
          }) => '${name} 缺失或已损坏，这次改用了 CPU。请重新解压 CUDA 版安装包并覆盖原有文件。',
          'production.qcFellBackGpu' => '显卡用不了，这次改用了 CPU。',
          'production.qcDevice' => '设备',
          'production.qcDeviceAuto' => '自动',
          'production.qcDeviceHelp' => '识别台词用的设备。自动会优先用显卡，用不了时改用 CPU。',
          'production.silence' => '停顿太长',
          'production.clip' => '疑似削波',
          'production.tail' => '结尾可能截断',
          'production.noise' => '疑似底噪',
          'production.breath' => '疑似气声',
          'production.music' => '疑似背景音乐',
          'production.short' => '过短或无声',
          'production.reverb' => '疑似混响',
          'production.same' => '音频重复',
          'production.omission' => '疑似漏读',
          'production.repeat' => '疑似重复',
          'production.extra' => '疑似多读',
          'production.substitution' => '疑似错读',
          'production.asrRun' => '连续识别偏差',
          'production.faster' => '越说越快',
          'production.drift' => '说话人连续偏移',
          'production.different' => '和同组说话人差异较大',
          'production.level' => '音量偏差',
          'production.tempo' => '语速偏差',
          'production.register' => '提示：音高差异',
          'production.loud' => '音高且响',
          'production.narrow' => '提示：音域较窄',
          'production.versusGroup' => ({
            required Object name,
            required Object value,
            required Object unit,
            required Object median,
          }) => '${name}：${value} ${unit}（同组中位数 ${median} ${unit}）',
          _ => null,
        };
  }
}
