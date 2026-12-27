import 'package:ava/game/domain/loadout/personal_loadout.dart';
import 'package:ava/game/domain/telemetry/game_telemetry.dart';
import 'package:ava/game/domain/telemetry/live_questions.dart';
import 'package:flutter_test/flutter_test.dart';

const LiveShip _ship = (
  name: 'C8R Pisces',
  className: 'ANVL_C8R_Pisces',
  poweredOff: false,
  landed: true,
  gear: GearState.deployed,
  doorsOpen: false,
  doorsLocked: true,
  lightsOn: false,
  hull: 100,
  shields: 80,
  shieldFaces: null,
  hydrogen: 62,
  quantumFuel: 40,
  weaponsReady: null,
  weapons: null,
  flares: null,
  noise: null,
  quantum: null,
  destination: 'Levski',
  secondsToArrival: 125,
);

const _state = LiveState(
  ship: _ship,
  place: (
    name: 'Levski',
    system: 'Nyx',
    jurisdiction: null,
    armistice: true,
    temperature: 21,
    radiation: 0,
    breathable: true,
    pressure: 1,
    gravity: 1,
  ),
  warnings: {LiveWarning.proximity},
);

String? _ask(String text) {
  final topic = liveTopicOf(text);
  return topic == null ? null : answerLive(topic, _state);
}

void main() {
  test('answers questions about right now', () {
    expect(_ask("How's my ship?"), 'C8R Pisces: hull 100%, shields 80%, hydrogen 62%, quantum fuel 40%. Warnings: proximity.');
    expect(_ask('How much fuel do I have?'), 'Hydrogen is at 62%, quantum at 40%.');
    expect(_ask('Can you tell me how are my shields'), 'Shields are at 80%.');
    expect(_ask('Is the landing gear down?'), 'The gear is down.');
    expect(_ask('Where am I?'), "You're at Levski, Nyx.");
    expect(_ask('is the air breathable here'), 'The game reports breathable air here, at 21 °C.');
    expect(_ask('Can I take my helmet off?'), 'The game reports breathable air here, at 21 °C.');
    expect(_ask('How long until we arrive?'), 'About 2 minutes to Levski.');
    expect(_ask("What's my objective?"), "You're not tracking a contract.");
  });

  test('leaves commands and questions about the game data alone', () {
    for (final other in [
      'landing gear down',
      'raise the shields',
      'transfer power to my shields',
      'how much fuel does a Gladius have',
      'how much hydrogen does the Arrow hold',
      'what are the Gladius shields',
      'where can I buy a multitool',
      'is the air breathable on Hurston',
      'how hot is it on Aberdeen',
      'what ships do I own',
      'how much Quantainium do I have',
      "what's on my Gladius",
      'what am I wearing to the party',
      'how are you',
    ]) {
      expect(liveTopicOf(other), isNull, reason: other);
    }
  });

  test('takes either word order', () {
    expect(liveTopicOf('What I am wearing?'), LiveTopic.wearing);
    expect(liveTopicOf("what armor I'm wearing"), LiveTopic.wearing);
    expect(liveTopicOf('tell me where I am'), LiveTopic.where);
    expect(liveTopicOf('where we are?'), LiveTopic.where);
    expect(liveTopicOf('how much fuel I have'), LiveTopic.fuel);
    expect(liveTopicOf('what my objective is'), LiveTopic.contract);
    expect(liveTopicOf('where I am going to buy a Gladius'), isNull);
  });

  test('knows the other ways of asking what is worn', () {
    for (final said in [
      'What am I using?',
      'What am I equiped?',
      "what's my set?",
      'what am I equipped with',
      'what do I have equipped',
      "what's my armor set",
      'what gear I am using',
    ]) {
      expect(liveTopicOf(said), LiveTopic.wearing, reason: said);
    }
    expect(liveTopicOf('what am I using to mine'), isNull);
    expect(liveTopicOf("what's my gear worth"), isNull);
  });

  test('names the pieces of one set together', () {
    expect(
      answerLive(LiveTopic.wearing, const LiveState(), worn: {
        BodySlot.undersuit: 'Sabine Undersuit Daybreaker',
        BodySlot.helmet: 'Geist Armor Helmet Epoque',
        BodySlot.core: 'Geist Armor Core Epoque II',
        BodySlot.arms: 'Geist Armor Arms Epoque II',
        BodySlot.legs: 'Geist Armor Legs Epoque II',
        BodySlot.backpack: 'Chiron Backpack Epoque',
      }),
      "You're wearing Geist helmet, core, arms and legs, a Sabine undersuit and a Chiron backpack.",
    );
  });

  test('answers for the ship last been in, and says how old that is', () {
    expect(
      answerLive(LiveTopic.fuel, const LiveState(), lastShip: _ship, lastSeen: const Duration(minutes: 12)),
      'Hydrogen is at 62%, quantum at 40%.',
    );
    expect(
      answerLive(LiveTopic.shields, const LiveState(), lastShip: _ship, lastSeen: const Duration(minutes: 12)),
      'Last seen 12 minutes ago. Shields are at 80%.',
    );
    expect(answerLive(LiveTopic.trip, const LiveState(), lastShip: _ship), 'No quantum destination is set.');
  });

  test('gives the same fuel answer with the ship switched off', () {
    const off = (
      name: 'C8R Pisces',
      className: 'ANVL_C8R_Pisces',
      poweredOff: true,
      landed: true,
      gear: null,
      doorsOpen: null,
      doorsLocked: null,
      lightsOn: false,
      hull: 100,
      shields: null,
      shieldFaces: null,
      hydrogen: 84,
      quantumFuel: 96,
      weaponsReady: null,
      weapons: null,
      flares: null,
      noise: null,
      quantum: null,
      destination: null,
      secondsToArrival: null,
    );
    expect(answerLive(LiveTopic.fuel, const LiveState(ship: off)), 'Hydrogen is at 84%, quantum at 96%.');
  });

  test('says what it cannot see rather than a zero', () {
    expect(answerLive(LiveTopic.fuel, const LiveState()), "The game doesn't show you in a ship right now.");
    expect(answerLive(LiveTopic.wearing, const LiveState()), "I haven't seen your armor in the game's log yet.");
    expect(
      answerLive(LiveTopic.wearing, const LiveState(), worn: {BodySlot.core: 'Palatino Core', BodySlot.helmet: null}),
      "You're wearing Palatino core. Not worn: helmet.",
    );
  });
}
