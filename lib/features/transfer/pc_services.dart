import 'package:keepbest/data/pc_share_store.dart';
import 'package:keepbest/data/pc_transfer.dart';
import 'package:keepbest/data/transfer_device.dart';
import 'package:keepbest/ui/strings.dart';

/// Những thứ cần để chép clip sang PC.
typedef PcServices = ({
  PcTransfer transfer,
  PcShareStore store,
  TransferDevice device,
});

String transferErrorText(TransferError error) => switch (error) {
  TransferError.unreachable => Strings.pcUnreachable,
  TransferError.nameNotFound => Strings.pcNameNotFound,
  TransferError.wrongPassword => Strings.pcWrongPassword,
  TransferError.shareNotFound => Strings.pcShareNotFound,
  TransferError.noPermission => Strings.pcNoPermission,
  TransferError.diskFull => Strings.pcDiskFull,
  TransferError.mismatch => Strings.transferMismatch,
  TransferError.unreadable => Strings.transferUnreadable,
  TransferError.other => Strings.transferOther,
};
