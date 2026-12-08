// Wraps connectivity_plus.
//
// Important: connectivity_plus only says whether the phone is connected to a
// network (Wi-Fi / mobile), NOT whether the server can be reached. So it is
// only used as a hint: "network came back -> try a sync now". Whether we are
// really online is decided by real requests succeeding or failing
// (see SyncService).

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ConnectivityService {
  ConnectivityService([Connectivity? connectivity])
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  static bool _hasNetwork(List<ConnectivityResult> results) =>
      results.any((r) => r != ConnectivityResult.none);

  /// Emits true/false whenever the network connection changes.
  Stream<bool> get onNetworkChanged =>
      _connectivity.onConnectivityChanged.map(_hasNetwork).distinct();

  Future<bool> hasNetwork() async =>
      _hasNetwork(await _connectivity.checkConnectivity());
}

final connectivityServiceProvider = Provider<ConnectivityService>(
  (ref) => ConnectivityService(),
);
