import 'package:flutter/material.dart';

enum ReportCategory {
  queimada,
  aguaEsgoto,
  lixoEntulho,
  industria,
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
    }
  }

  IconData get icon {
    switch (this) {
      case ReportCategory.queimada:
        return Icons.local_fire_department_outlined;
      case ReportCategory.aguaEsgoto:
        return Icons.water_drop_outlined;
      case ReportCategory.lixoEntulho:
        return Icons.delete_outline;
      case ReportCategory.industria:
        return Icons.factory_outlined;
    }
  }

  Color get markerColor {
    switch (this) {
      case ReportCategory.queimada:
        return const Color(0xFFEF4444);
      case ReportCategory.aguaEsgoto:
        return const Color(0xFF3B82F6);
      case ReportCategory.lixoEntulho:
        return const Color(0xFFF59E0B);
      case ReportCategory.industria:
        return const Color(0xFF6366F1);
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
  final int reportCount;

  /// Votos "Foi resolvido" recebidos (o foco sai do mapa com
  /// [PollutionReport.resolutionVoteLimit]).
  final int resolutionVotes;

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

  /// Salva só no aparelho, aguardando conexão para ir ao Firestore.
  final bool isPendingSync;

  const MapReport({
    required this.id,
    required this.category,
    required this.title,
    required this.neighborhood,
    required this.distanceText,
    required this.timeLabel,
    this.reportCount = 1,
    this.resolutionVotes = 0,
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

  /// Igualdade por valor: o mapa só recria os marcadores quando algum foco
  /// muda de fato, não a cada atualização da tela.
  @override
  bool operator ==(Object other) =>
      other is MapReport &&
      other.id == id &&
      other.category == category &&
      other.title == title &&
      other.neighborhood == neighborhood &&
      other.distanceText == distanceText &&
      other.timeLabel == timeLabel &&
      other.reportCount == reportCount &&
      other.resolutionVotes == resolutionVotes &&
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
    latitude,
    longitude,
    timeLabel,
    distanceText,
    photoUrl,
    isPendingSync,
  );
}
