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
