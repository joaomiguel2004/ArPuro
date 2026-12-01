enum ReportCategory {
  queimada,
  aguaEsgoto,
  lixoEntulho,
  industria,
  outros,
}

enum ReportTimeRange {
  all,
  last24h,
  last7Days,
  last30Days,
}

extension ReportTimeRangeMeta on ReportTimeRange {
  String get label => switch (this) {
    ReportTimeRange.all => 'Todos os períodos',
    ReportTimeRange.last24h => 'Últimas 24h',
    ReportTimeRange.last7Days => 'Última semana',
    ReportTimeRange.last30Days => 'Últimos 30 dias',
  };

  /// Rótulo curto para seletores lado a lado em telas estreitas.
  String get shortLabel => switch (this) {
    ReportTimeRange.all => 'Tudo',
    ReportTimeRange.last24h => '24 h',
    ReportTimeRange.last7Days => '7 dias',
    ReportTimeRange.last30Days => '30 dias',
  };

  Duration? get maxAge => switch (this) {
    ReportTimeRange.all => null,
    ReportTimeRange.last24h => const Duration(hours: 24),
    ReportTimeRange.last7Days => const Duration(days: 7),
    ReportTimeRange.last30Days => const Duration(days: 30),
  };
}

extension ReportCategoryMeta on ReportCategory {
  String get label {
    switch (this) {
      case ReportCategory.queimada:
        return 'Queimada';
      case ReportCategory.aguaEsgoto:
        return 'Água / Esgoto';
      case ReportCategory.lixoEntulho:
        return 'Lixo / Entulho';
      case ReportCategory.industria:
        return 'Indústria';
      case ReportCategory.outros:
        return 'Outros';
    }
  }

  String get filterLabel {
    switch (this) {
      case ReportCategory.queimada:
        return 'Queimadas';
      case ReportCategory.aguaEsgoto:
        return 'Água/Esgoto';
      case ReportCategory.lixoEntulho:
        return 'Lixo/Entulho';
      case ReportCategory.industria:
        return 'Indústria';
      case ReportCategory.outros:
        return 'Outros';
    }
  }

  String get emoji {
    switch (this) {
      case ReportCategory.queimada:
        return '🔥';
      case ReportCategory.aguaEsgoto:
        return '💧';
      case ReportCategory.lixoEntulho:
        return '🗑️';
      case ReportCategory.industria:
        return '🏭';
      case ReportCategory.outros:
        return '⚠️';
    }
  }

  int get markerColorHex {
    switch (this) {
      case ReportCategory.queimada:
        return 0xFFEF4444;
      case ReportCategory.aguaEsgoto:
        return 0xFF3B82F6;
      case ReportCategory.lixoEntulho:
        return 0xFFF59E0B;
      case ReportCategory.industria:
        return 0xFF6366F1;
      case ReportCategory.outros:
        return 0xFF64748B;
    }
  }
}

class MapReport {
  final String id;
  final ReportCategory category;
  final String title;
  final String neighborhood;
  final String distanceText;
  final String timeLabel;
  final DateTime createdAt;
  final int reportCount;

  /// Votos "Foi resolvido" recebidos (o foco sai do mapa com 3 votos).
  final int resolutionVotes;

  /// Sinalizações de foco falso / spam recebidas.
  final int spamFlags;

  /// Coordenadas reais do foco (GPS da foto), usadas pelo `flutter_map`.
  final double latitude;
  final double longitude;
  final bool isAnonymous;
  final bool hasPlume;
  final String? photoUrl;
  final bool exifRemoved;

  /// Foto escondida pela moderação (3 denúncias ou removida pelo time).
  final bool isPhotoHidden;

  /// A foto ainda aceita "Denunciar foto" (não revisada pelo time).
  final bool canFlagPhoto;

  /// Salva só no aparelho, aguardando conexão/Wi-Fi para ir ao Firestore.
  final bool isPendingSync;

  const MapReport({
    required this.id,
    required this.category,
    required this.title,
    required this.neighborhood,
    required this.distanceText,
    required this.timeLabel,
    required this.createdAt,
    this.reportCount = 1,
    this.resolutionVotes = 0,
    this.spamFlags = 0,
    required this.latitude,
    required this.longitude,
    this.isAnonymous = true,
    this.hasPlume = false,
    this.photoUrl,
    this.exifRemoved = false,
    this.isPhotoHidden = false,
    this.canFlagPhoto = false,
    this.isPendingSync = false,
  });

  @override
  bool operator ==(Object other) =>
      other is MapReport &&
      other.id == id &&
      other.category == category &&
      other.title == title &&
      other.neighborhood == neighborhood &&
      other.distanceText == distanceText &&
      other.timeLabel == timeLabel &&
      other.createdAt == createdAt &&
      other.reportCount == reportCount &&
      other.resolutionVotes == resolutionVotes &&
      other.spamFlags == spamFlags &&
      other.latitude == latitude &&
      other.longitude == longitude &&
      other.isAnonymous == isAnonymous &&
      other.hasPlume == hasPlume &&
      other.photoUrl == photoUrl &&
      other.exifRemoved == exifRemoved &&
      other.isPhotoHidden == isPhotoHidden &&
      other.canFlagPhoto == canFlagPhoto &&
      other.isPendingSync == isPendingSync;

  @override
  int get hashCode => Object.hash(
    id,
    category,
    reportCount,
    resolutionVotes,
    spamFlags,
    latitude,
    longitude,
    createdAt,
    timeLabel,
    distanceText,
    photoUrl,
    isPendingSync,
  );
}
