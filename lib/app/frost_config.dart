import 'package:flutter/widgets.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/app/icons.g.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/synthesis/logic.dart' show errorText;

FrostIconData _glyph(IconData data) => FrostIconData.glyph(data);

/// All FrostIconSet slots on the app's own StudioIcons font.
final studioIconSet = FrostIconSet(
  back: _glyph(StudioIcons.arrowLeft),
  forward: _glyph(StudioIcons.arrowRight),
  close: _glyph(StudioIcons.x),
  more: _glyph(StudioIcons.ellipsis),
  chevronLeft: _glyph(StudioIcons.chevronLeft),
  chevronRight: _glyph(StudioIcons.chevronRight),
  chevronUp: _glyph(StudioIcons.chevronUp),
  chevronDown: _glyph(StudioIcons.chevronDown),
  arrowDown: _glyph(StudioIcons.arrowDown),
  chevronUpDown: _glyph(StudioIcons.chevronsUpDown),
  expand: _glyph(StudioIcons.chevronDown),
  collapse: _glyph(StudioIcons.chevronUp),
  sidebarExpand: _glyph(StudioIcons.panelLeftOpen),
  sidebarCollapse: _glyph(StudioIcons.panelLeftClose),
  externalLink: _glyph(StudioIcons.externalLink),
  link: _glyph(StudioIcons.link),
  search: _glyph(StudioIcons.search),
  refresh: _glyph(StudioIcons.refreshCw),
  copy: _glyph(StudioIcons.copy),
  share: _glyph(StudioIcons.share2),
  download: _glyph(StudioIcons.download),
  upload: _glyph(StudioIcons.upload),
  delete: _glyph(StudioIcons.trash),
  edit: _glyph(StudioIcons.squarePen),
  add: _glyph(StudioIcons.plus),
  remove: _glyph(StudioIcons.minus),
  filter: _glyph(StudioIcons.listFilter),
  sort: _glyph(StudioIcons.arrowDownUp),
  check: _glyph(StudioIcons.check),
  dragHandle: _glyph(StudioIcons.gripVertical),
  success: _glyph(StudioIcons.circleCheck),
  info: _glyph(StudioIcons.info),
  error: _glyph(StudioIcons.circleAlert),
  empty: _glyph(StudioIcons.inbox),
  play: _glyph(StudioIcons.play),
  pause: _glyph(StudioIcons.pause),
  repeat: _glyph(StudioIcons.repeat),
  volumeOn: _glyph(StudioIcons.volume2),
  volumeOff: _glyph(StudioIcons.volumeX),
  fullscreen: _glyph(StudioIcons.maximize),
  exitFullscreen: _glyph(StudioIcons.minimize),
  zoomIn: _glyph(StudioIcons.zoomIn),
  zoomOut: _glyph(StudioIcons.zoomOut),
  image: _glyph(StudioIcons.image),
  imageError: _glyph(StudioIcons.imageOff),
  multiPage: _glyph(StudioIcons.images),
  minimize: _glyph(StudioIcons.minus),
  maximize: _glyph(StudioIcons.square),
  restore: _glyph(StudioIcons.copy),
  calendar: _glyph(StudioIcons.calendarDays),
  clock: _glyph(StudioIcons.clock),
  folder: _glyph(StudioIcons.folder),
  eye: _glyph(StudioIcons.eye),
  eyeOff: _glyph(StudioIcons.eyeOff),
  user: _glyph(StudioIcons.userRound),
  textFormat: _glyph(StudioIcons.type),
);

/// App icons outside the Frost slots.
abstract final class AppIcons {
  static final synthesis = _glyph(StudioIcons.audioLines);
  static final engines = _glyph(StudioIcons.plugZap);
  static final jianying = _glyph(StudioIcons.library);
  static final library = _glyph(StudioIcons.folder);
  static final history = _glyph(StudioIcons.history);
  static final settings = _glyph(StudioIcons.settings);
  static final logs = _glyph(StudioIcons.terminal);
  static final stop = _glyph(StudioIcons.square);
  static final reuse = _glyph(StudioIcons.repeat);
  static final reset = _glyph(StudioIcons.repeat);
  static final presets = _glyph(StudioIcons.star);
  static final openFolder = _glyph(StudioIcons.folderOpen);
  static final code = _glyph(StudioIcons.code);
  static final warning = _glyph(StudioIcons.triangleAlert);
  static final palette = _glyph(StudioIcons.palette);
}

const studioPalettes = FrostPalettes.pink;

/// Names of [studioPalettes]' accent presets, in their order.
List<String> get accentPresetNames => [
  t.settings.accentPink,
  t.settings.accentBlue,
  t.settings.accentTeal,
  t.settings.accentPurple,
  t.settings.accentAmber,
  t.settings.accentOrange,
];

FrostLabels studioLabels(BuildContext context) => FrostLabels(
  retry: t.frost.retry,
  error: t.frost.error,
  errorDetails: t.frost.errorDetails,
  copyDetails: t.frost.copyDetails,
  copied: t.frost.copied,
  loading: t.frost.loading,
  actionSucceeded: t.frost.actionSucceeded,
  actionFailed: t.frost.actionFailed,
  loadFailed: t.frost.loadFailed,
  noMoreItems: t.frost.noMoreItems,
  noItems: t.frost.noItems,
  pullToRefresh: t.frost.pullToRefresh,
  releaseToRefresh: t.frost.releaseToRefresh,
  refreshing: t.frost.refreshing,
  refreshComplete: t.frost.refreshComplete,
  refreshFailed: t.frost.refreshFailed,
  previous: t.frost.previous,
  next: t.frost.next,
  back: t.frost.back,
  more: t.frost.more,
  expandNavigation: t.frost.expandNavigation,
  collapseNavigation: t.frost.collapseNavigation,
  clearText: t.frost.clearText,
  search: t.frost.search,
  clearSearch: t.frost.clearSearch,
  dismiss: t.frost.dismiss,
  expandText: t.frost.expandText,
  collapseText: t.frost.collapseText,
  showAll: t.frost.showAll,
  copy: t.frost.copy,
  clearAll: t.frost.clearAll,
  showPassword: t.frost.showPassword,
  hidePassword: t.frost.hidePassword,
  chooseDate: t.frost.chooseDate,
  chooseTime: t.frost.chooseTime,
  increment: t.frost.increment,
  decrement: t.frost.decrement,
  reorderHandle: t.frost.reorderHandle,
  sortAscending: t.frost.sortAscending,
  sortDescending: t.frost.sortDescending,
  loop: t.frost.loop,
  mute: t.frost.mute,
  unmute: t.frost.unmute,
  fullscreen: t.frost.fullscreen,
  exitFullscreen: t.frost.exitFullscreen,
  minimize: t.frost.minimize,
  maximize: t.frost.maximize,
  restore: t.frost.restore,
  close: t.frost.close,
  clear: t.frost.clear,
  choose: t.frost.choose,
  showInFolder: t.frost.showInFolder,
  selectAll: t.frost.selectAll,
  done: t.frost.done,
  taskQueued: t.frost.taskQueued,
  taskRunning: t.frost.taskRunning,
  taskPaused: t.frost.taskPaused,
  taskCompleted: t.frost.taskCompleted,
  taskCancelled: t.frost.taskCancelled,
  remove: t.frost.remove,
  seek: t.frost.seek,
  live: t.frost.live,
  retryAfter: (seconds) => t.frost.retryAfter(n: seconds),
  navigationStatus: (count, progress) => [
    if (count > 0) t.frost.navigationItems(n: count),
    if (progress != null) '$progress%',
  ].join(t.frost.navigationSeparator),
  noResults: (query) => t.frost.noResults(query: query),
  play: t.common.play,
  pause: t.common.pause,
  cancel: t.common.cancel,
  apply: t.common.apply,
  taskFailed: t.common.failed,
  selectedCount: (count) => t.frost.selectedCount(n: count),
  pageOf: (page, total) => t.frost.pageOf(page: page, total: total),
  itemPosition: (position, total) => '$position / $total',
  tableDimensions: (rows, columns) => '$rows × $columns',
  showReplies: (count) => t.frost.showReplies(n: count),
  moreMedia: (count) => '+$count',
);

/// Bridge errors carry their message, with a backtrace when one was captured;
/// users see the message only.
final studioErrors = FrostErrorPresenter(
  message: (context, error) => errorText(error),
  details: (error) => null,
);

final studioFrostConfig = FrostConfig(
  palettes: studioPalettes,
  fonts: const FrostFonts(
    body: 'NotoSansSC',
    simplifiedChinese: 'NotoSansSC',
    monospace: 'JetBrainsMono',
  ),
  icons: studioIconSet,
  labels: studioLabels,
  errors: studioErrors,
);
