import 'package:flutter_test/flutter_test.dart';
import 'package:goban/features/map/bloc/map_event.dart';

void main() {
  test('tile failure remains visible until a tile renders after retry', () {
    var state = const MapTileState();

    state = state.failed();
    expect(state.status, MapTileStatus.unavailable);
    expect(state.message, contains('tidak tersedia'));

    state = state.retry();
    expect(state.status, MapTileStatus.retrying);
    expect(state.retryVersion, 1);

    state = state.rendered();
    expect(state.status, MapTileStatus.available);
  });

  test('a map fallback is distinct from a device or manual location', () {
    expect(MapLocationSource.mapFallback.isUsableForOrders, isFalse);
    expect(MapLocationSource.device.isUsableForOrders, isTrue);
    expect(MapLocationSource.manual.isUsableForOrders, isTrue);
  });
}
