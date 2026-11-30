import '../../home/domain/home_location.dart';
import '../../report/domain/pollution_report.dart';
import 'seasonal_forecast.dart';

abstract interface class SeasonalForecastDataSource {
  Future<SeasonalForecast> fetch(
    HomeLocation location, {
    required DateTime now,
  });
}

abstract interface class SeasonalForecastRepository {
  Future<SeasonalForecast> getForecast(
    HomeLocation location, {
    required DateTime now,
    List<PollutionReport> reports = const [],
  });
}
