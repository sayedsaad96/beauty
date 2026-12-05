class CommandEnvelope {
  const CommandEnvelope({
    required this.command,
    required this.requestId,
    required this.idempotencyKey,
    required this.payload,
    this.aggregateId,
    this.expectedVersion,
  });
  final String command;
  final String requestId;
  final String idempotencyKey;
  final String? aggregateId;
  final int? expectedVersion;
  final Map<String, dynamic> payload;

  Map<String, dynamic> toJson() => {
    'command': command,
    'request_id': requestId,
    'idempotency_key': idempotencyKey,
    'aggregate_id': aggregateId,
    'expected_version': expectedVersion,
    'payload': payload,
  };
}

class CommandResponse {
  const CommandResponse({
    required this.requestId,
    required this.entityId,
    required this.state,
    required this.version,
    required this.nextAction,
    required this.auditEventId,
  });
  final String requestId;
  final String entityId;
  final String state;
  final int version;
  final String? nextAction;
  final String auditEventId;

  static final _requestIdPattern = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  factory CommandResponse.fromJson(Map<String, dynamic> json) {
    const fields = {
      'request_id',
      'entity_id',
      'state',
      'version',
      'next_action',
      'audit_event_id',
    };
    if (json.length != fields.length ||
        !json.keys.toSet().containsAll(fields)) {
      throw const FormatException('Invalid command response');
    }
    final requestId = json['request_id'];
    if (requestId is! String ||
        requestId.length != 36 ||
        !_requestIdPattern.hasMatch(requestId)) {
      throw const FormatException('Invalid command response request ID');
    }
    return CommandResponse(
      requestId: requestId,
      entityId: json['entity_id'] as String,
      state: json['state'] as String,
      version: json['version'] as int,
      nextAction: json['next_action'] as String?,
      auditEventId: json['audit_event_id'] as String,
    );
  }
}
