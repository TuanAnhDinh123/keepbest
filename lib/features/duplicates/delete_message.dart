import 'package:keepbest/features/duplicates/duplicates_controller.dart';
import 'package:keepbest/ui/strings.dart';

/// Câu báo cho người dùng sau một lần xóa.
String deleteMessage(DeleteOutcome outcome) => switch (outcome.result) {
  DeleteResult.done => Strings.deleted(
    outcome.deleted.length,
    outcome.deletedBytes,
  ),
  DeleteResult.partial => Strings.deletedPartly(
    outcome.deleted.length,
    outcome.failedCount,
  ),
  DeleteResult.cancelled => Strings.deleteCancelled,
  DeleteResult.unsupported => Strings.deleteUnsupported,
  DeleteResult.failed => Strings.deleteFailed,
};
