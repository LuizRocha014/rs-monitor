import 'package:nav_core/nav_core.dart';

import '../../ui/fmt.dart';

/// Textos da navegação, iguais no celular e no Android Auto.

String gpsLabel(GpsState s, VehicleLocation? last, {bool simulated = false}) => switch (s) {
      _ when simulated => 'GPS SIMULADO',
      GpsState.active || GpsState.weak => 'GPS ±${fmtNum(last?.accuracyMeters ?? 0, 0)} m',
      GpsState.searching => 'GPS buscando…',
      GpsState.serviceDisabled => 'Localização desligada',
      GpsState.permissionDenied => 'GPS sem permissão',
      GpsState.unavailable => 'GPS sem sinal',
    };

/// Mensagem para a pessoa, por código. Não esconde que o recálculo offline não existe fora da região.
String routingErrorText(RoutingException e) => switch (e.code) {
      RoutingErrorCode.noRegion => 'Fora da região offline instalada: rota e recálculo offline indisponíveis aqui.',
      RoutingErrorCode.noRoute => 'Não há caminho de carro até esse ponto.',
      RoutingErrorCode.engineInit => 'O motor de rotas não abriu: ${e.message}',
      RoutingErrorCode.corruptData => 'Pacote de rota inválido: ${e.message}',
      RoutingErrorCode.internal => e.message,
    };

String formatDistance(double meters) =>
    meters < 1000 ? '${(meters / 10).round() * 10} m' : '${fmtNum(meters / 1000, meters < 100000 ? 1 : 0)} km';

String formatDuration(double seconds) {
  final minutes = (seconds / 60).round();
  if (minutes < 60) return '${minutes < 1 ? 1 : minutes} min';
  return '${minutes ~/ 60} h ${(minutes % 60).toString().padLeft(2, '0')}';
}
