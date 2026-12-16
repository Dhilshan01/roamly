enum EntityType {
  trip('trips', 'trip'),
  stop('stops', 'stop'),
  expense('expenses', 'expense'),
  journal('journal', 'journal entry'),
  packing('packing', 'packing item');

  const EntityType(this.apiName, this.label);
  final String apiName;
  final String label; // for messages, e.g. "This trip was changed..."
}


enum OutboxOperation { create, update, patch, delete }


class QueuedChange {
  const QueuedChange({
    required this.operation,
    required this.payload,
    this.baseVersion,
  });

  final OutboxOperation operation;
  final Map<String, dynamic> payload;


  final int? baseVersion;
}


QueuedChange? coalesceChanges(QueuedChange queued, QueuedChange incoming) {
  final merged = {...queued.payload, ...incoming.payload};

  switch ((queued.operation, incoming.operation)) {
    case (OutboxOperation.create, OutboxOperation.delete):
      return null;

    case (OutboxOperation.create, _):
      return QueuedChange(operation: OutboxOperation.create, payload: merged);

    case (OutboxOperation.delete, _):
      return queued;

    case (_, OutboxOperation.delete):
      return QueuedChange(
        operation: OutboxOperation.delete,
        payload: const {},
        baseVersion: queued.baseVersion,
      );

    case (OutboxOperation.patch, OutboxOperation.patch):
      return QueuedChange(
        operation: OutboxOperation.patch,
        payload: merged,
        baseVersion: queued.baseVersion,
      );

    default: // update+update, update+patch, patch+update
      return QueuedChange(
        operation: OutboxOperation.update,
        payload: merged,
        baseVersion: queued.baseVersion,
      );
  }
}
