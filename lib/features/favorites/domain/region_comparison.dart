import '../../home/domain/air_quality.dart';

/// Uma região na comparação: o GPS atual ou um local favorito, com a leitura
/// de IQAr quando ela já chegou.
class RegionReading {
  final String id;
  final String name;
  final bool isCurrentLocation;

  /// `null` enquanto carrega ou quando a consulta falhou.
  final HomeAirQuality? reading;
  final bool failed;

  const RegionReading({
    required this.id,
    required this.name,
    this.isCurrentLocation = false,
    this.reading,
    this.failed = false,
  });

  bool get isLoading => reading == null && !failed;
}

/// Comparação da qualidade do ar entre bairros ou regiões (Aditivo Unidade
/// II). Ordena do ar mais limpo para o mais poluído; regiões ainda sem
/// leitura ficam no fim, na ordem original.
class RegionComparison {
  final List<RegionReading> ranked;

  RegionComparison(List<RegionReading> regions) : ranked = _rank(regions);

  static List<RegionReading> _rank(List<RegionReading> regions) {
    final withData = [
      for (final r in regions)
        if (r.reading != null) r,
    ]..sort((a, b) => a.reading!.index.compareTo(b.reading!.index));
    return [
      ...withData,
      for (final r in regions)
        if (r.reading == null) r,
    ];
  }

  List<RegionReading> get _withData => [
    for (final r in ranked)
      if (r.reading != null) r,
  ];

  /// Região com o menor IQAr, se ao menos duas já tiverem leitura.
  RegionReading? get best {
    final data = _withData;
    return data.length < 2 ? null : data.first;
  }

  /// Região com o maior IQAr, se ao menos duas já tiverem leitura.
  RegionReading? get worst {
    final data = _withData;
    return data.length < 2 ? null : data.last;
  }

  /// Diferença de IQAr entre a pior e a melhor região.
  int get spread {
    final b = best;
    final w = worst;
    if (b == null || w == null) return 0;
    return w.reading!.index - b.reading!.index;
  }

  /// Maior índice entre as leituras, para escalar as barras (mínimo 200, o
  /// início da faixa "Péssima" do IQAr CONAMA).
  int get scaleMax {
    var max = 200;
    for (final r in _withData) {
      if (r.reading!.index > max) max = r.reading!.index;
    }
    return max;
  }
}
