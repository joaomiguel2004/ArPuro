import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/breathing_status.dart';
import '../domain/daily_health_entry.dart';

/// Persiste localmente até 30 dias de histórico diário de IQAr e check-in
/// respiratório para exibição em gráfico e exportação CSV/PDF.
class LocalHealthHistoryRepository implements HealthHistoryRepository {
  static const _key = 'health_daily_history_v1';
  static const int maxDays = 30;

  const LocalHealthHistoryRepository();

  @override
  Future<List<DailyHealthEntry>> loadEntries() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final entries = <DailyHealthEntry>[];
      for (final item in decoded) {
        final parsed = _fromJson(item);
        if (parsed != null) entries.add(parsed);
      }
      entries.sort((a, b) => a.date.compareTo(b.date));
      return entries;
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<List<DailyHealthEntry>> recordAirQuality({
    required DateTime date,
    required int iqar,
    required String dominantPollutant,
    required String locationLabel,
  }) async {
    final normalizedDay = DateTime(date.year, date.month, date.day);
    final dateKey = DailyHealthEntry.keyForDate(normalizedDay);
    final entries = List<DailyHealthEntry>.from(await loadEntries());
    final index = entries.indexWhere((e) => e.dateKey == dateKey);

    if (index == -1) {
      entries.add(
        DailyHealthEntry(
          dateKey: dateKey,
          date: normalizedDay,
          maxIqar: iqar,
          lastIqar: iqar,
          dominantPollutant: dominantPollutant,
          locationLabel: locationLabel,
        ),
      );
    } else {
      final existing = entries[index];
      entries[index] = existing.copyWith(
        maxIqar: iqar > existing.maxIqar ? iqar : existing.maxIqar,
        lastIqar: iqar,
        dominantPollutant: dominantPollutant,
        locationLabel: locationLabel,
      );
    }

    return _trimAndSave(entries);
  }

  @override
  Future<List<DailyHealthEntry>> recordSymptom({
    required DateTime date,
    required BreathingStatus status,
  }) async {
    final normalizedDay = DateTime(date.year, date.month, date.day);
    final dateKey = DailyHealthEntry.keyForDate(normalizedDay);
    final entries = List<DailyHealthEntry>.from(await loadEntries());
    final index = entries.indexWhere((e) => e.dateKey == dateKey);

    if (index == -1) {
      entries.add(
        DailyHealthEntry(
          dateKey: dateKey,
          date: normalizedDay,
          maxIqar: 0,
          lastIqar: 0,
          dominantPollutant: '-',
          locationLabel: 'Localização atual',
          breathingStatus: status,
        ),
      );
    } else {
      entries[index] = entries[index].copyWith(breathingStatus: status);
    }

    return _trimAndSave(entries);
  }

  Future<List<DailyHealthEntry>> _trimAndSave(
    List<DailyHealthEntry> entries,
  ) async {
    entries.sort((a, b) => a.date.compareTo(b.date));
    final trimmed = entries.length <= maxDays
        ? entries
        : entries.sublist(entries.length - maxDays);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        jsonEncode([for (final entry in trimmed) _toJson(entry)]),
      );
    } catch (_) {}
    return trimmed;
  }

  static Map<String, dynamic> _toJson(DailyHealthEntry entry) => {
    'dateKey': entry.dateKey,
    'date': entry.date.toIso8601String(),
    'maxIqar': entry.maxIqar,
    'lastIqar': entry.lastIqar,
    'dominantPollutant': entry.dominantPollutant,
    'locationLabel': entry.locationLabel,
    if (entry.breathingStatus != null)
      'breathingStatus': entry.breathingStatus!.name,
  };

  static DailyHealthEntry? _fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final dateKey = raw['dateKey'];
    final dateRaw = raw['date'];
    final maxIqar = raw['maxIqar'];
    final lastIqar = raw['lastIqar'];
    final pollutant = raw['dominantPollutant'];
    final label = raw['locationLabel'];
    if (dateKey is! String ||
        dateRaw is! String ||
        maxIqar is! num ||
        lastIqar is! num ||
        pollutant is! String ||
        label is! String) {
      return null;
    }
    final date = DateTime.tryParse(dateRaw);
    if (date == null) return null;
    final statusName = raw['breathingStatus'];
    final status = statusName is String
        ? BreathingStatus.fromName(statusName)
        : null;
    return DailyHealthEntry(
      dateKey: dateKey,
      date: date,
      maxIqar: maxIqar.round(),
      lastIqar: lastIqar.round(),
      dominantPollutant: pollutant,
      locationLabel: label,
      breathingStatus: status,
    );
  }
}
