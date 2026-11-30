/// Tipos de aviso que aparecem no sino do Perfil.
enum ProfileNotificationKind {
  /// Alguém tocou em "Eu também vi isso" numa denúncia sua.
  reportConfirmed,

  /// Uma denúncia sua foi marcada como resolvida.
  reportResolved,

  /// Você subiu de nível.
  levelUp;

  static ProfileNotificationKind? tryParse(Object? name) {
    for (final kind in values) {
      if (kind.name == name) return kind;
    }
    return null;
  }
}

/// Aviso dentro do app, guardado só no aparelho (RNF02).
class ProfileNotification {
  final String id;
  final ProfileNotificationKind kind;
  final String title;
  final String body;
  final DateTime createdAt;
  final bool read;

  /// Denúncia relacionada, quando houver (para abrir no mapa no futuro).
  final String? reportId;

  const ProfileNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.createdAt,
    this.read = false,
    this.reportId,
  });

  ProfileNotification markRead() => ProfileNotification(
    id: id,
    kind: kind,
    title: title,
    body: body,
    createdAt: createdAt,
    read: true,
    reportId: reportId,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'kind': kind.name,
    'title': title,
    'body': body,
    'createdAt': createdAt.millisecondsSinceEpoch,
    'read': read,
    'reportId': reportId,
  };

  /// Retorna `null` para registros corrompidos ou de versões desconhecidas.
  static ProfileNotification? fromJson(Object? json) {
    if (json is! Map) return null;
    final kind = ProfileNotificationKind.tryParse(json['kind']);
    final id = json['id'];
    final title = json['title'];
    final body = json['body'];
    final createdAt = json['createdAt'];
    if (kind == null ||
        id is! String ||
        title is! String ||
        body is! String ||
        createdAt is! int) {
      return null;
    }
    return ProfileNotification(
      id: id,
      kind: kind,
      title: title,
      body: body,
      createdAt: DateTime.fromMillisecondsSinceEpoch(createdAt),
      read: json['read'] == true,
      reportId: json['reportId'] as String?,
    );
  }
}

/// Último estado conhecido de uma denúncia sua, para perceber mudanças.
class TrackedReportState {
  final int confirmations;
  final bool resolved;

  const TrackedReportState({
    required this.confirmations,
    required this.resolved,
  });

  Map<String, Object?> toJson() => {'c': confirmations, 'r': resolved};

  static TrackedReportState? fromJson(Object? json) {
    if (json is! Map) return null;
    final confirmations = json['c'];
    if (confirmations is! int) return null;
    return TrackedReportState(
      confirmations: confirmations,
      resolved: json['r'] == true,
    );
  }
}
