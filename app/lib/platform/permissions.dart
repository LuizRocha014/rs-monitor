import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../app/settings.dart';

/// Pede o que o tipo de adaptador precisa. Devolve a mensagem de erro, ou nulo se está tudo liberado.
///
/// Pedir permissão exige uma Activity. Com só o Android Auto aberto (app fechado no celular) não há nenhuma, e o
/// plugin lança "Unable to detect current Android Activity": aí só confere o que já foi liberado.
Future<String?> requestAdapterPermissions(AdapterKind kind) async {
  final needed = switch (kind) {
    AdapterKind.bluetooth => [Permission.bluetoothConnect],
    AdapterKind.ble => [Permission.bluetoothScan, Permission.bluetoothConnect, Permission.locationWhenInUse],
    AdapterKind.simulated || AdapterKind.wifi => <Permission>[],
  };
  for (final permission in needed) {
    final (status, canAsk) = await _requestOrCheck(permission);
    // Abaixo do Android 12 as permissões novas de Bluetooth não existem e vêm "restricted"/"granted".
    if (status.isDenied || status.isPermanentlyDenied) {
      return canAsk
          ? 'Sem permissão de ${_label(permission)}. Libere nas configurações do Android.'
          : 'Sem permissão de ${_label(permission)}. Abra o RS Monitor no celular uma vez para liberar.';
    }
  }
  // Notificação do serviço: se negar (ou não der para pedir agora), o app funciona igual, só sem a notificação.
  await _requestOrCheck(Permission.notification);
  return null;
}

/// Pede se houver Activity; sem ela, devolve o estado atual. O segundo valor diz se deu para pedir.
Future<(PermissionStatus, bool)> _requestOrCheck(Permission permission) async {
  try {
    return (await permission.request(), true);
  } on PlatformException {
    return (await permission.status, false);
  }
}

String _label(Permission p) => switch (p) {
      Permission.bluetoothConnect => 'conexão Bluetooth',
      Permission.bluetoothScan => 'busca Bluetooth',
      Permission.locationWhenInUse => 'localização (exigida para BLE no Android antigo)',
      _ => p.toString(),
    };
