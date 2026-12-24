import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/shared/steady.dart';
import 'package:tts_studio/src/rust/api/problem.dart';
import 'package:tts_studio/src/rust/api/studio.dart' show logError;

/// A failure already described for the user.
class UserMessage implements Exception {
  const UserMessage(this.text);

  final String text;

  @override
  String toString() => text;
}

/// What the user reads about [error]. Failures without a description of their
/// own are only ever raw program output: that goes to the log, and the user is
/// told where to find it.
String errorText(Object error) {
  switch (error) {
    case Problem(:final code) when code != ProblemCode.other:
      return problemText(error);
    case UserMessage(:final text):
      return text;
    // Windows reports a full disk with either code.
    case FileSystemException(osError: OSError(errorCode: 39 || 112)):
      return t.problem.diskFullPlain;
  }
  logFailure(error is Problem ? error.detail : error.toString());
  return t.problem.other;
}

final _logged = <String>{};

/// Lets every failure be logged again.
@visibleForTesting
void forgetFailures() => _logged.clear();

/// Keeps raw program output for the log page. Widgets describe the same failure
/// on every rebuild; it is logged once.
void logFailure(String text) {
  if (_logged.add(text)) logError(text: text);
}

/// Bytes in the units Explorer shows.
String sizeText(BigInt bytes) {
  const mega = 1024 * 1024;
  final value = bytes.toDouble();
  if (value >= 1000 * mega) {
    return '${(value / mega / 1024).toStringAsFixed(1)} GB';
  }
  return '${(value / mega).toStringAsFixed(value < 10 * mega ? 1 : 0)} MB';
}

/// How much of [total] is done, and [total] with its unit; both in that unit
/// and as wide as each other, so the text only changes in its figures.
(String, String) progressSizes(BigInt done, BigInt total) {
  const mega = 1024 * 1024;
  final giga = total.toDouble() >= 1000 * mega;
  String text(BigInt bytes) => giga
      ? (bytes.toDouble() / mega / 1024).toStringAsFixed(2)
      : (bytes.toDouble() / mega).toStringAsFixed(0);
  final whole = text(total);
  return (padFigures(text(done), whole.length), '$whole ${giga ? 'GB' : 'MB'}');
}

/// Bytes per second, always in MB so the unit does not change.
String speedText(BigInt bytes) =>
    '${padFigures((bytes.toDouble() / (1024 * 1024)).toStringAsFixed(1), 5)} MB';

/// What went wrong and what to do about it.
String problemText(Problem problem) {
  final l = t.problem;
  final detail = problem.detail;
  return switch (problem.code) {
    ProblemCode.other => l.other,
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
    ProblemCode.unsafePytorchFile => l.unsafePytorchFile(detail: detail),
    ProblemCode.unsupportedPytorchFile => l.unsupportedPytorchFile(
      detail: detail,
    ),
    ProblemCode.trainingStateFile => l.trainingStateFile(detail: detail),
    ProblemCode.notALora => l.notALora(detail: detail),
    ProblemCode.pythonUnusable => l.pythonUnusable(detail: detail),
    ProblemCode.pythonTooOld => l.pythonTooOld(detail: detail),
    ProblemCode.modulesMissing => l.modulesMissing(detail: detail),
    ProblemCode.baseFolderUnusable => l.baseFolderUnusable(detail: detail),
    ProblemCode.audioUnusable => l.audioUnusable(detail: detail),
    ProblemCode.exportFailed => l.exportFailed(detail: detail),
    ProblemCode.checkRunning => l.checkRunning,
    ProblemCode.modelNotInstalled => l.modelNotInstalled(detail: detail),
    ProblemCode.outOfMemory => l.outOfMemory,
    ProblemCode.driverMissing => l.driverMissing,
    ProblemCode.driverOutdated => l.driverOutdated,
    ProblemCode.gpuUnavailable => l.gpuUnavailable,
    ProblemCode.gpuUnusable => l.gpuUnusable,
    ProblemCode.gpuUnsupported => l.gpuUnsupported,
    ProblemCode.cudaLibraryMissing => l.cudaLibraryMissing(detail: detail),
    ProblemCode.cudaLibraryMismatch => l.cudaLibraryMismatch(detail: detail),
    ProblemCode.engineLibraryMissing => l.engineLibraryMissing(detail: detail),
    ProblemCode.engineLibraryMismatch => l.engineLibraryMismatch(
      detail: detail,
    ),
    ProblemCode.precisionUnsupported => l.precisionUnsupported,
    ProblemCode.voiceMismatch =>
      detail.isEmpty ? l.voiceMismatchPlain : l.voiceMismatch(detail: detail),
    ProblemCode.portInUse => l.portInUse(detail: detail),
    ProblemCode.engineMissing => l.engineMissing,
    ProblemCode.engineExited => l.engineExited,
    ProblemCode.engineTimeout => l.engineTimeout,
    ProblemCode.engineUnreachable => l.engineUnreachable,
    ProblemCode.audioUnsupported => l.audioUnsupported,
    ProblemCode.audioUnreadable => l.audioUnreadable,
    ProblemCode.invalidAudioRange => t.production.badRange,
  };
}
