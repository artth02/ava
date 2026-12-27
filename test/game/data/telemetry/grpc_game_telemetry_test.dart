import 'package:ava/game/data/telemetry/grpc_game_telemetry.dart';
import 'package:ava/game/data/telemetry/live_state_mapper.dart';
import 'package:ava/game/data/telemetry/proto/sc/game/telemetry/v1/api.pb.dart';
import 'package:ava/game/data/telemetry/proto/sc/game/telemetry/v1/types.pb.dart';
import 'package:ava/game/domain/telemetry/game_telemetry.dart';
import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grpc/grpc.dart';

LiveState _map(TelemetryStreamResponse frame) => LiveStateMapper().map(frame);

TelemetryStreamResponse _ship(VehicleState state) =>
    TelemetryStreamResponse(vehicle: VehicleFrame(state: state..className = 'ANVL_C8R_Pisces'));

void main() {
  test('takes the ship, the place and its system', () {
    final state = _map(TelemetryStreamResponse(
      vehicle: VehicleFrame(state: VehicleState(name: 'C8R Pisces', className: 'ANVL_C8R_Pisces', health: 0.87)),
      actor: ActorFrame(
        state: ActorState(
          location: ActorLocation(hierarchy: [LocationName(displayName: 'Nyx'), LocationName(displayName: 'Levski')]),
        ),
      ),
    ));

    expect(state.ship!.name, 'C8R Pisces');
    expect(state.ship!.hull, 87);
    expect((state.place!.name, state.place!.system), ('Levski', 'Nyx'));
  });

  test('outside a ship and with nothing reported, nothing is known', () {
    expect(_map(TelemetryStreamResponse()), const LiveState());
  });

  test('a powered-off ship reports no shields or fuel rather than zero', () {
    final ship = _map(_ship(VehicleState(
      power: VehiclePowerState(powerplants: false),
      shields: VehicleShields(level: 0),
      flight: VehicleFlight(instruments: VehicleFlightInstruments(hydrogenFuel: 0)),
    ))).ship!;

    expect(ship.poweredOff, isTrue);
    expect((ship.shields, ship.hydrogen), (null, null));
  });

  test('a ship switched off keeps the fuel levels from before', () {
    final mapper = LiveStateMapper();
    LiveShip read(VehicleFlightInstruments instruments) =>
        mapper.map(_ship(VehicleState(flight: VehicleFlight(instruments: instruments)))).ship!;

    read(VehicleFlightInstruments(hydrogenFuel: 0.87, quantumFuel: 0.96));
    final off = read(VehicleFlightInstruments(hydrogenFuel: 0));
    expect((off.poweredOff, off.hydrogen, off.quantumFuel), (true, 87, 96));

    final dry = read(VehicleFlightInstruments(hydrogenFuel: 0, quantumFuel: 0.5));
    expect((dry.poweredOff, dry.hydrogen), (false, 0));
  });

  test('a lit or flashing lamp is a warning, a nominal or off one is not', () {
    final state = _map(_ship(VehicleState(
      annunciators: VehicleAnnunciator(
        misl: VehicleAnnunciator_AnnunciatorState.ANNUNCIATOR_STATE_MAJOR_FLASHING,
        shld: VehicleAnnunciator_AnnunciatorState.ANNUNCIATOR_STATE_OFF,
      ),
    )));

    expect(state.warnings, {LiveWarning.missile});
  });

  test('keeps a contract while the game leaves its details out, until untracked', () {
    final mapper = LiveStateMapper();
    TelemetryStreamResponse frame(ActorContract? tracked, int now) => TelemetryStreamResponse(
          header: FrameHeader(gameTimeUnixMs: Int64(now)),
          actor: ActorFrame(state: ActorState(trackedContract: tracked)),
        );

    final first = mapper.map(frame(
        ActorContract(details: ContractDetails(title: 'Haul it', endsAtUnixMs: Int64(600000))), 0));
    final later = mapper.map(frame(ActorContract(), 540000));

    expect((first.contract!.title, first.contract!.minutesLeft), ('Haul it', 10));
    expect((later.contract!.title, later.contract!.minutesLeft), ('Haul it', 1));
    expect(mapper.map(frame(null, 540000)).contract, isNull);
  });

  test('only UNAUTHENTICATED counts as a refused passphrase', () {
    expect(telemetryFailureOf(const GrpcError.unauthenticated()).kind, TelemetryFailureKind.refused);
    expect(telemetryFailureOf(const GrpcError.unavailable()).kind, TelemetryFailureKind.unavailable);
    expect(telemetryFailureOf(const GrpcError.resourceExhausted()).kind, TelemetryFailureKind.unavailable);
  });
}
