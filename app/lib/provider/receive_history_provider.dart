import 'package:localsend_app/model/persistence/receive_history_entry.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_isolates/model/file_type.dart';
import 'package:refena_flutter/refena_flutter.dart';

const _maxHistoryEntries = 100;

/// This provider stores the history of sent and received files.
/// It automatically saves the history to the device's storage.
final receiveHistoryProvider = ReduxProvider<ReceiveHistoryService, List<ReceiveHistoryEntry>>((ref) {
  return ReceiveHistoryService(ref.read(persistenceProvider));
});

class ReceiveHistoryService extends ReduxNotifier<List<ReceiveHistoryEntry>> {
  final PersistenceService _persistence;

  ReceiveHistoryService(this._persistence);

  @override
  List<ReceiveHistoryEntry> init() => _persistence.getReceiveHistory();

  /// The newest entries, also while they are being saved.
  /// Several files can finish at the same time, and the state only changes after each of them has been saved.
  List<ReceiveHistoryEntry>? _pending;

  Future<List<ReceiveHistoryEntry>> _update(List<ReceiveHistoryEntry> Function(List<ReceiveHistoryEntry> entries) change) async {
    final updated = change(_pending ?? state);
    _pending = updated;
    await _persistence.setReceiveHistory(updated);
    return _pending!;
  }
}

/// Adds a history entry.
class AddHistoryEntryAction extends AsyncReduxAction<ReceiveHistoryService, List<ReceiveHistoryEntry>> {
  final String entryId;
  final String fileName;
  final FileType fileType;
  final String? path;
  final bool savedToGallery;
  final bool isMessage;
  final int fileSize;
  final String senderAlias;
  final bool isSent;
  final DateTime timestamp;

  AddHistoryEntryAction({
    required this.entryId,
    required this.fileName,
    required this.fileType,
    required this.path,
    required this.savedToGallery,
    required this.isMessage,
    required this.fileSize,
    required this.senderAlias,
    this.isSent = false,
    required this.timestamp,
  });

  @override
  Future<List<ReceiveHistoryEntry>> reduce() async {
    if (!notifier._persistence.isSaveToHistory()) {
      return state;
    }

    return notifier._update(
      (entries) => [
        ReceiveHistoryEntry(
          id: entryId,
          fileName: fileName,
          fileType: fileType,
          path: path,
          savedToGallery: savedToGallery,
          isMessage: isMessage,
          fileSize: fileSize,
          senderAlias: senderAlias,
          isSent: isSent,
          timestamp: timestamp,
        ),
        ...entries,
      ].take(_maxHistoryEntries).toList(),
    );
  }
}

/// Removes a history entry.
class RemoveHistoryEntryAction extends AsyncReduxAction<ReceiveHistoryService, List<ReceiveHistoryEntry>> {
  final String entryId;

  RemoveHistoryEntryAction(this.entryId);

  @override
  Future<List<ReceiveHistoryEntry>> reduce() async {
    if (state.every((e) => e.id != entryId)) {
      return state;
    }
    return notifier._update((entries) {
      final index = entries.indexWhere((e) => e.id == entryId);
      return index == -1 ? entries : ([...entries]..removeAt(index));
    });
  }
}

/// Removes all history entries.
class RemoveAllHistoryEntriesAction extends AsyncReduxAction<ReceiveHistoryService, List<ReceiveHistoryEntry>> {
  @override
  Future<List<ReceiveHistoryEntry>> reduce() async {
    return notifier._update((_) => []);
  }
}
