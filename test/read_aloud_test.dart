import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/models/bible.dart';
import 'package:pravoslaven/services/read_aloud.dart';
import 'package:pravoslaven/viewmodels/bible_viewmodel.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'read_aloud_fake.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeNative native;
  late ReadAloud reader;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    native = FakeNative();
    reader = native.reader();
  });

  tearDown(() => native.dispose());

  group('ReadAloud', () {
    test('is unavailable where there is no voice', () async {
      final desktop = FakeNative(supported: false);
      addTearDown(desktop.dispose);
      final r = desktop.reader();
      await r.ensureReady();
      expect(r.isSupported, isFalse);
      expect(r.isAvailable, isFalse);
      expect(r.showsButtons, isFalse);
      expect(desktop.calls, isEmpty);
      await r.speak('x', ['Амин.']);
      expect(desktop.calls, isEmpty);
      expect(r.state, ReadAloudState.idle);
    });

    test('the voice is on both phones, and not on the desktop', () {
      try {
        for (final (platform, expected) in [
          (TargetPlatform.iOS, true),
          (TargetPlatform.android, true),
          (TargetPlatform.macOS, false),
          (TargetPlatform.windows, false),
          (TargetPlatform.linux, false),
        ]) {
          debugDefaultTargetPlatformOverride = platform;
          ReadAloud.instance = null;
          expect(ReadAloud.instance.isSupported, expected, reason: '$platform');
        }
      } finally {
        debugDefaultTargetPlatformOverride = null;
        ReadAloud.instance = null;
      }
    });

    test('is unavailable when the voice did not load', () async {
      native.available = false;
      await reader.ensureReady();
      expect(reader.isAvailable, isFalse);
      expect(reader.showsButtons, isFalse);
    });

    test('reads the saved speed and switch', () async {
      SharedPreferences.setMockInitialValues({
        'read_aloud_rate': 1.25,
        'read_aloud_enabled': false,
      });
      await reader.ensureReady();
      expect(reader.rate, 1.25);
      expect(reader.enabled.value, isFalse);
      expect(reader.showsButtons, isFalse);
    });

    test('speak sends the items, start, speed and a session', () async {
      await reader.speak('prayer', ['Прво.', 'Второ.'], start: 1);
      final speak = native.last('speak');
      expect(speak.arguments, {
        'items': ['Прво.', 'Второ.'],
        'startIndex': 1,
        'rate': 1.0,
        'session': 1,
      });
      expect(reader.state, ReadAloudState.playing);
      expect(reader.owner, 'prayer');
      expect(reader.index, 1);
      expect(reader.isReading('prayer'), isTrue);
      expect(reader.isReading('other'), isFalse);
    });

    test('follows the native side item by item to the end', () async {
      final heard = <int>[];
      var finished = 0;
      await reader.speak(
        'p',
        ['А.', 'Б.', 'В.'],
        onItem: heard.add,
        onFinished: () => finished++,
      );
      await native.event('itemStarted', index: 0);
      await native.event('itemStarted', index: 1);
      expect(reader.index, 1);
      await native.event('itemStarted', index: 2);
      await native.event('finished');
      expect(heard, [0, 1, 2]);
      expect(finished, 1);
      expect(reader.state, ReadAloudState.idle);
      expect(reader.owner, isNull);
      expect(reader.index, isNull);
    });

    test('pause and resume, from the bar and from the phone', () async {
      await reader.speak('p', ['А.', 'Б.']);
      await reader.pause();
      expect(native.last('pause').method, 'pause');
      expect(reader.state, ReadAloudState.paused);
      await reader.resume();
      expect(reader.state, ReadAloudState.playing);
      // A call, or the headphones unplugged.
      await native.event('paused');
      expect(reader.state, ReadAloudState.paused);
      await native.event('resumed');
      expect(reader.state, ReadAloudState.playing);
    });

    test('stop ends it without calling onFinished', () async {
      var finished = 0;
      await reader.speak('p', ['А.'], onFinished: () => finished++);
      await reader.stop();
      expect(native.last('stop').method, 'stop');
      expect(reader.state, ReadAloudState.idle);
      // News of the stopped reading arriving late changes nothing.
      await native.event('finished', session: 1);
      expect(finished, 0);
    });

    test('a new reading takes over; the old one\'s news is ignored', () async {
      var firstFinished = 0;
      await reader.speak('first', ['А.'], onFinished: () => firstFinished++);
      await reader.speak('second', ['Б.', 'В.']);
      expect(reader.owner, 'second');
      await native.event('itemStarted', index: 0, session: 1);
      await native.event('finished', session: 1);
      expect(firstFinished, 0);
      expect(reader.owner, 'second');
      expect(reader.state, ReadAloudState.playing);
    });

    test('next, previous and jumpTo speak again from there', () async {
      await reader.speak('p', ['А.', 'Б.', 'В.']);
      await reader.next();
      expect(native.last('speak').arguments['startIndex'], 1);
      expect(reader.index, 1);
      await reader.previous();
      expect(native.last('speak').arguments['startIndex'], 0);
      await reader.previous();
      expect(native.last('speak').arguments['startIndex'], 0);
      await reader.jumpTo(2);
      expect(native.last('speak').arguments['startIndex'], 2);
      expect(reader.owner, 'p');
    });

    test('next past the last item finishes the text', () async {
      var finished = 0;
      await reader.speak(
        'p',
        ['А.', 'Б.'],
        start: 1,
        onFinished: () => finished++,
      );
      await reader.next();
      expect(finished, 1);
      expect(reader.state, ReadAloudState.idle);
    });

    test('stopFor stops only its own reading', () async {
      await reader.speak('mine', ['А.']);
      await reader.stopFor('someone else');
      expect(reader.state, ReadAloudState.playing);
      await reader.stopFor('mine');
      expect(reader.state, ReadAloudState.idle);
    });

    test('the speed is kept and sent to a reading in progress', () async {
      await reader.setRate(1.25);
      expect(native.calls.where((c) => c.method == 'setRate'), isEmpty);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getDouble('read_aloud_rate'), 1.25);
      await reader.speak('p', ['А.']);
      expect(native.last('speak').arguments['rate'], 1.25);
      await reader.cycleRate();
      expect(reader.rate, 1.5);
      expect(native.last('setRate').arguments, {'rate': 1.5});
      await reader.cycleRate();
      expect(reader.rate, 0.75);
    });

    test('turning it off hides the buttons, stops and is kept', () async {
      await reader.speak('p', ['А.']);
      await reader.setEnabled(false);
      expect(reader.state, ReadAloudState.idle);
      expect(reader.showsButtons, isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('read_aloud_enabled'), isFalse);
    });

    test('a native error ends the reading', () async {
      await reader.speak('p', ['А.']);
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = previous);
      await native.event('error', message: 'boom');
      expect(reader.state, ReadAloudState.idle);
      expect(errors, hasLength(1));
    });
  });

  group('BibleViewModel reading aloud', () {
    const genesis = Book(
      bookNumber: 10,
      shortName: 'Бит',
      longName: 'Битие',
      bookColor: '',
      sortingOrder: 1,
    );

    Future<(List<Verse>, List<Story>)> chapters(int book, int chapter) async =>
        (
          [
            Verse(
              bookNumber: book,
              chapter: chapter,
              verse: 1,
              text: 'Прв $chapter.',
            ),
            Verse(
              bookNumber: book,
              chapter: chapter,
              verse: 2,
              text: 'Втор $chapter.',
            ),
          ],
          chapter == 1
              ? const [
                Story(
                  bookNumber: 10,
                  chapter: 1,
                  verse: 2,
                  orderIfSeveral: 0,
                  title: 'Создавањето',
                ),
              ]
              : const <Story>[],
        );

    Future<BibleViewModel> open({int chapter = 1, int? startVerse}) async {
      final vm = BibleViewModel.forTesting(
        loadChapter: chapters,
        book: genesis,
        chapters: const [1, 2],
        reader: reader,
      );
      await vm.openChapter(genesis, chapter, startVerse: startVerse);
      return vm;
    }

    test(
      'one utterance a verse: the chapter first, titles before verses',
      () async {
        final vm = await open();
        expect(vm.spokenChapter(), [
          'Битие, глава 1. Прв 1.',
          'Создавањето. Втор 1.',
        ]);
      },
    );

    test(
      'reads from the first verse, or the one the chapter opened at',
      () async {
        final vm = await open();
        await vm.startReading();
        expect(native.last('speak').arguments['startIndex'], 0);
        expect(vm.isReading, isTrue);
        final atVerse = await open(startVerse: 2);
        await atVerse.startReading();
        expect(native.last('speak').arguments['startIndex'], 1);
      },
    );

    test('tracks the verse being read and a tapped verse', () async {
      final vm = await open();
      var notified = 0;
      vm.addListener(() => notified++);
      await vm.startReading();
      await native.event('itemStarted', index: 0);
      expect(vm.readingIndex, 0);
      await native.event('itemStarted', index: 1);
      expect(vm.readingIndex, 1);
      expect(notified, greaterThanOrEqualTo(2));
      await vm.readFromVerse(0);
      expect(native.last('speak').arguments['startIndex'], 0);
    });

    test(
      'carries on into the next chapter, and stops at the book\'s end',
      () async {
        final vm = await open();
        await vm.startReading();
        await native.event('finished');
        await pumpEventQueue();
        expect(vm.selectedChapter, 2);
        expect(vm.isReading, isTrue);
        expect(native.last('speak').arguments['items'], [
          'Битие, глава 2. Прв 2.',
          'Втор 2.',
        ]);
        await native.event('finished', session: 2);
        await pumpEventQueue();
        expect(vm.selectedChapter, 2);
        expect(vm.isReading, isFalse);
      },
    );

    test('changing chapter by hand stops the reading', () async {
      final vm = await open();
      await vm.startReading();
      await vm.nextChapter();
      expect(vm.isReading, isFalse);
      expect(native.last('stop').method, 'stop');
    });

    test('another screen\'s reading is not the Bible\'s', () async {
      final vm = await open();
      await reader.speak('prayer', ['Амин.']);
      expect(vm.isReading, isFalse);
      expect(vm.readingIndex, isNull);
    });
  });
}
