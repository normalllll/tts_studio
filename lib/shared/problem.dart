import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/src/rust/api/problem.dart';

/// Bytes in the units Explorer shows.
String sizeText(BigInt bytes) {
  const mega = 1024 * 1024;
  final value = bytes.toDouble();
  if (value >= 1000 * mega) {
    return '${(value / mega / 1024).toStringAsFixed(1)} GB';
  }
  return '${(value / mega).toStringAsFixed(value < 10 * mega ? 1 : 0)} MB';
}

/// What went wrong and what to do about it.
String problemText(Problem problem) {
  final l = t.problem;
  final detail = problem.detail;
  return switch (problem.code) {
    ProblemCode.other => detail,
    ProblemCode.cancelled => l.cancelled,
    ProblemCode.notFound => l.notFound(detail: detail),
    ProblemCode.permissionDenied => l.permissionDenied(detail: detail),
    ProblemCode.diskFull =>
      problem.needed == null || problem.available == null
          ? l.diskFullPlain
          : l.diskFull(
              needed: sizeText(problem.needed!),
              available: sizeText(problem.available!),
            ),
    ProblemCode.network => l.network,
    ProblemCode.sourceChanged => l.sourceChanged(detail: detail),
    ProblemCode.hashMismatch => l.hashMismatch(detail: detail),
    ProblemCode.modelFileExists => l.modelFileExists(detail: detail),
    ProblemCode.converterMissing => l.converterMissing(detail: detail),
    ProblemCode.conversionFailed => l.conversionFailed(detail: detail),
    ProblemCode.notAModel => l.notAModel(detail: detail),
    ProblemCode.foreignModel => l.foreignModel(detail: detail),
    ProblemCode.incompleteModel => l.incompleteModel(detail: detail),
    ProblemCode.wrongEngine => l.wrongEngine(detail: detail),
    ProblemCode.unusableVariant => l.unusableVariant(detail: detail),
    ProblemCode.missingFile => l.missingFile(detail: detail),
    ProblemCode.missingSpeakerEmbedding => l.missingSpeakerEmbedding(
      detail: detail,
    ),
    ProblemCode.damagedFile => l.damagedFile(detail: detail),
    ProblemCode.incompleteCheckpoint => l.incompleteCheckpoint(detail: detail),
    ProblemCode.fullModel => l.fullModel,
    ProblemCode.baseModelFolder => l.baseModelFolder,
    ProblemCode.unsupportedVersion => l.unsupportedVersion(detail: detail),
    ProblemCode.unknownLora => l.unknownLora(detail: detail),
    ProblemCode.notTrainingResult => l.notTrainingResult(detail: detail),
    ProblemCode.baseMismatch => l.baseMismatch(detail: detail),
    ProblemCode.structureMismatch => l.structureMismatch(detail: detail),
    ProblemCode.invalidConfig => l.invalidConfig(detail: detail),
    ProblemCode.invalidScale => l.invalidScale(detail: detail),
    ProblemCode.pytorchFormat => l.pytorchFormat(detail: detail),
    ProblemCode.pythonUnusable => l.pythonUnusable(detail: detail),
    ProblemCode.pythonTooOld => l.pythonTooOld(detail: detail),
    ProblemCode.modulesMissing => l.modulesMissing(detail: detail),
    ProblemCode.unsafePytorchFile => l.unsafePytorchFile(detail: detail),
    ProblemCode.baseFolderUnusable => l.baseFolderUnusable(detail: detail),
    ProblemCode.audioUnusable => l.audioUnusable(detail: detail),
    ProblemCode.exportFailed => l.exportFailed(detail: detail),
    ProblemCode.modelNotInstalled => l.modelNotInstalled(detail: detail),
    ProblemCode.outOfMemory => l.outOfMemory,
    ProblemCode.driverOutdated => l.driverOutdated,
    ProblemCode.gpuUnavailable => l.gpuUnavailable,
    ProblemCode.precisionUnsupported => l.precisionUnsupported,
    ProblemCode.voiceMismatch =>
      detail.isEmpty ? l.voiceMismatchPlain : l.voiceMismatch(detail: detail),
    ProblemCode.portInUse => l.portInUse(detail: detail),
    _ => detail,
  };
}
