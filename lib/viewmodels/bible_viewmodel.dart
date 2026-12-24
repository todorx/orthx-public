import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/bible_book_reference.dart';
import '../data/bible_repository.dart';
import '../models/bible.dart';
import '../services/app_error.dart';
import '../services/app_preferences.dart';
import '../services/read_aloud.dart';

/// Loads a chapter's verses and the section titles set above them.
typedef ChapterLoader =
    Future<(List<Verse>, List<Story>)> Function(int bookNumber, int chapter);

/// Loads the verses that contain a search text.
typedef VerseSearch = Future<List<Verse>> Function(String query);

/// Bible reading and search state.
///
/// The tab opens on a chapter: the one last read, or the first of the first
/// book. [books] and the chapters of every book are loaded together, once.
class BibleViewModel extends ChangeNotifier {
  BibleViewModel()
    : _loadChapterText = _chapterFromRepository,
      _loadBooks = BibleRepository.getBooks,
      _loadAllChapters = BibleRepository.getAllChapters,
      _search = BibleRepository.searchVerses,
      _loadPosition = AppPreferences.bibleLastPosition,
      _savePosition = AppPreferences.setBibleLastPosition,
      _saveFontSize = AppPreferences.setBibleFontSize,
      _readerOverride = null {
    _reader.addListener(_onReaderChanged);
    loadBooks();
    _restoreFontSize();
  }

  /// A view model with [book] open at none of its [chapters], taking chapter
  /// text from [loadChapter]. Give [booksLoader] (and [allChaptersLoader]) and
  /// [start] to have it open on the last position the way the app does.
  @visibleForTesting
  BibleViewModel.forTesting({
    required ChapterLoader loadChapter,
    Book? book,
    List<int> chapters = const [],
    Future<List<Book>> Function()? booksLoader,
    Future<Map<int, List<int>>> Function()? allChaptersLoader,
    VerseSearch? search,
    Future<(int, int)?> Function()? loadPosition,
    Future<void> Function(int book, int chapter)? savePosition,
    ReadAloud? reader,
    bool start = false,
  }) : _loadChapterText = loadChapter,
       _readerOverride = reader,
       _loadBooks = booksLoader ?? (() async => const <Book>[]),
       _loadAllChapters =
           allChaptersLoader ?? (() async => const <int, List<int>>{}),
       _search = search ?? ((_) async => const <Verse>[]),
       _loadPosition = loadPosition ?? (() async => null),
       _savePosition = savePosition ?? ((_, _) async {}),
       _saveFontSize = ((_) async {}),
       _selectedBook = book,
       _chapters = chapters {
    _reader.addListener(_onReaderChanged);
    if (start) loadBooks();
  }

  final ChapterLoader _loadChapterText;
  final Future<List<Book>> Function() _loadBooks;
  final Future<Map<int, List<int>>> Function() _loadAllChapters;
  final VerseSearch _search;
  final Future<(int, int)?> Function() _loadPosition;
  final Future<void> Function(int book, int chapter) _savePosition;
  final Future<void> Function(double size) _saveFontSize;
  final ReadAloud? _readerOverride;

  /// What the chapter is read aloud through.
  ReadAloud get _reader => _readerOverride ?? ReadAloud.instance;

  static Future<(List<Verse>, List<Story>)> _chapterFromRepository(
    int bookNumber,
    int chapter,
  ) async {
    return (
      await BibleRepository.getVerses(bookNumber, chapter),
      await BibleRepository.getStories(bookNumber, chapter),
    );
  }

  List<Book> _books = const [];
  Map<int, List<int>> _chaptersByBook = const {};
  bool _isLoadingBooks = false;
  bool _booksFailed = false;

  Book? _selectedBook;
  List<int> _chapters = const [];
  int? _selectedChapter;
  List<Verse> _verses = const [];
  List<Story> _stories = const [];
  bool _isLoadingChapter = false;
  bool _chapterFailed = false;
  int _openGeneration = 0;

  String _searchQuery = '';
  List<Verse> _searchResults = const [];
  bool _isSearching = false;
  Timer? _searchDebounce;
  int _searchGeneration = 0;

  static const double defaultFontSize = 20;
  static const double minFontSize = 14;
  static const double maxFontSize = 32;
  double _fontSize = defaultFontSize;

  List<Book> get books => _books;
  bool get isLoadingBooks => _isLoadingBooks;

  /// The database could not be opened or read; [retry] tries again.
  bool get failed => _booksFailed || _chapterFailed;
  Book? get selectedBook => _selectedBook;
  List<int> get chapters => _chapters;
  int? get selectedChapter => _selectedChapter;
  List<Verse> get verses => _verses;
  List<Story> get stories => _stories;
  bool get isLoadingChapter => _isLoadingChapter;
  String get searchQuery => _searchQuery;
  List<Verse> get searchResults => _searchResults;
  bool get isSearching => _isSearching;
  double get fontSize => _fontSize;

  /// The chapters of [book]: from the database's one listing, or, for the
  /// open book, as it was opened.
  List<int> chaptersOf(Book book) =>
      _chaptersByBook[book.bookNumber] ??
      (book.bookNumber == _selectedBook?.bookNumber ? _chapters : const []);

  /// The book before or after the open one in the Bible's order, if it has
  /// chapters.
  Book? _adjacentBook(int step) {
    final open = _selectedBook;
    if (open == null) return null;
    final at = _books.indexWhere((b) => b.bookNumber == open.bookNumber);
    if (at < 0) return null;
    var i = at + step;
    while (i >= 0 && i < _books.length) {
      if (chaptersOf(_books[i]).isNotEmpty) return _books[i];
      i += step;
    }
    return null;
  }

  bool get hasPrevious {
    final at = _chapters.indexOf(_selectedChapter ?? -1);
    if (at < 0) return false;
    return at > 0 || _adjacentBook(-1) != null;
  }

  bool get hasNext {
    final at = _chapters.indexOf(_selectedChapter ?? -1);
    if (at < 0) return false;
    return at < _chapters.length - 1 || _adjacentBook(1) != null;
  }

  /// Loads the books and, when nothing is open yet, opens the last position
  /// (the first chapter of the first book on a first launch).
  Future<void> loadBooks() async {
    _isLoadingBooks = true;
    _booksFailed = false;
    notifyListeners();
    try {
      _books = await _loadBooks();
      try {
        _chaptersByBook = await _loadAllChapters();
      } catch (e, stack) {
        // The books are enough to read; chapters are then asked for one book
        // at a time.
        reportAppError(e, stack, context: 'loadAllChapters');
      }
      if (_selectedBook == null && _books.isNotEmpty) {
        await _openLastPosition();
      }
    } catch (e, stack) {
      _booksFailed = true;
      reportAppError(e, stack, context: 'loadBooks');
    } finally {
      _isLoadingBooks = false;
      notifyListeners();
    }
  }

  Future<void> _openLastPosition() async {
    (int, int)? saved;
    try {
      saved = await _loadPosition();
    } catch (_) {
      saved = null;
    }
    // A reading may have been opened while this was loading.
    if (_selectedBook != null) return;
    var book = _books.first;
    var chapter = 0;
    if (saved != null) {
      final match = _books.where((b) => b.bookNumber == saved!.$1);
      if (match.isNotEmpty) {
        book = match.first;
        chapter = saved.$2;
      }
    }
    var list = chaptersOf(book);
    if (list.isEmpty) list = await _chaptersFromRepository(book);
    if (list.isEmpty) return;
    _selectedBook = book;
    _chapters = list;
    await _openChapter(list.contains(chapter) ? chapter : list.first);
  }

  Future<List<int>> _chaptersFromRepository(Book book) =>
      BibleRepository.getChaptersForBook(book.bookNumber);

  Future<void> _restoreFontSize() async {
    try {
      final saved = await AppPreferences.bibleFontSize();
      if (saved != null && saved >= minFontSize && saved <= maxFontSize) {
        _fontSize = saved;
        notifyListeners();
      }
    } catch (_) {}
  }

  /// Opens the first chapter of [book].
  Future<void> selectBook(Book book) async {
    await stopReading();
    final list = await _chaptersOfOrLoad(book);
    if (list.isEmpty) return;
    await openChapter(book, list.first);
  }

  Future<List<int>> _chaptersOfOrLoad(Book book) async {
    final known = chaptersOf(book);
    if (known.isNotEmpty) return known;
    try {
      return await _chaptersFromRepository(book);
    } catch (e, stack) {
      reportAppError(e, stack, context: 'selectBook');
      return const [];
    }
  }

  /// Opens [chapter] of [book], at [startVerse] when it is given.
  Future<void> openChapter(Book book, int chapter, {int? startVerse}) async {
    await stopReading();
    if (_selectedBook?.bookNumber != book.bookNumber) {
      final list = await _chaptersOfOrLoad(book);
      if (list.isEmpty) return;
      _selectedBook = book;
      _chapters = list;
    }
    await _openChapter(chapter, startVerse: startVerse);
  }

  /// The book, chapter and first verse of a reference such as
  /// "Лука 6:31-36" or "Матеј 10:32-33, 37-38; 19:27-30". The verse is null
  /// when the reference names a whole chapter.
  @visibleForTesting
  static (String, int, int?)? parseReference(String display) {
    final parsed = BibleBookReference.parse(display);
    if (parsed == null) return null;
    return (parsed.book, parsed.chapter, parsed.firstVerse);
  }

  /// The verse a reading opened the chapter at, so the screen can start
  /// there; null when the chapter was opened any other way.
  int? get startVerse => _startVerse;
  int? _startVerse;

  /// Opens the passage a reading names, at its first verse.
  Future<void> selectBookByReference(String display) async {
    final parsed = BibleBookReference.parse(display);
    final bookNumber = parsed?.bookNumber;
    if (parsed == null || bookNumber == null) return;
    final chapter = parsed.chapter;
    final verse = parsed.firstVerse;
    await stopReading();

    try {
      var book = _books.where((b) => b.bookNumber == bookNumber).firstOrNull;
      book ??= await BibleRepository.getBook(bookNumber);
      if (book == null) return;
      final list = await _chaptersOfOrLoad(book);
      if (list.isEmpty) return;
      _selectedBook = book;
      _chapters = list;
      if (list.contains(chapter)) {
        await _openChapter(chapter, startVerse: verse);
      } else {
        await _openChapter(list.first);
      }
    } catch (e, stack) {
      reportAppError(e, stack, context: 'selectBookByReference');
    }
  }

  /// Opens [chapter] of the open book.
  Future<void> selectChapter(int chapter) async {
    await stopReading();
    await _openChapter(chapter);
  }

  /// Opens the chapter after the open one, in the next book from the last
  /// chapter of a book.
  Future<void> nextChapter() async {
    final book = _selectedBook;
    final at = _chapters.indexOf(_selectedChapter ?? -1);
    if (book == null || at < 0) return;
    await stopReading();
    if (at < _chapters.length - 1) return _openChapter(_chapters[at + 1]);
    final next = _adjacentBook(1);
    if (next != null) await openChapter(next, chaptersOf(next).first);
  }

  /// Opens the chapter before the open one, in the previous book from the
  /// first chapter of a book.
  Future<void> previousChapter() async {
    final book = _selectedBook;
    final at = _chapters.indexOf(_selectedChapter ?? -1);
    if (book == null || at < 0) return;
    await stopReading();
    if (at > 0) return _openChapter(_chapters[at - 1]);
    final previous = _adjacentBook(-1);
    if (previous != null) {
      await openChapter(previous, chaptersOf(previous).last);
    }
  }

  Future<void> _openChapter(int chapter, {int? startVerse}) async {
    final book = _selectedBook;
    if (book == null) return;
    final generation = ++_openGeneration;
    _selectedChapter = chapter;
    _startVerse = startVerse;
    _chapterFailed = false;
    _isLoadingChapter = true;
    notifyListeners();
    try {
      final (verses, stories) = await _loadChapterText(
        book.bookNumber,
        chapter,
      );
      // A newer chapter was asked for while this one loaded.
      if (generation != _openGeneration) return;
      _verses = verses;
      _stories = stories;
      unawaited(_remember(book.bookNumber, chapter));
    } catch (e, stack) {
      if (generation != _openGeneration) return;
      _verses = const [];
      _stories = const [];
      _chapterFailed = true;
      reportAppError(e, stack, context: 'selectChapter');
    }
    _isLoadingChapter = false;
    notifyListeners();
  }

  Future<void> _remember(int book, int chapter) async {
    try {
      await _savePosition(book, chapter);
    } catch (_) {}
  }

  /// Tries again what failed: the books, or the open chapter.
  Future<void> retry() async {
    if (_books.isEmpty || _selectedBook == null) {
      await loadBooks();
    } else if (_selectedChapter != null) {
      await _openChapter(_selectedChapter!, startVerse: _startVerse);
    }
  }

  /// Each keystroke would otherwise start a `LIKE '%...%'` scan over every
  /// verse in the Bible, so the query is held for a moment and only the newest
  /// scan is allowed to publish its results.
  void search(String query) {
    _searchQuery = query;
    _searchDebounce?.cancel();
    final generation = ++_searchGeneration;
    if (query.trim().length < 2) {
      _isSearching = false;
      _searchResults = const [];
      notifyListeners();
      return;
    }
    _isSearching = true;
    notifyListeners();
    _searchDebounce = Timer(
      const Duration(milliseconds: 300),
      () => _runSearch(query, generation),
    );
  }

  Future<void> _runSearch(String query, int generation) async {
    try {
      final results = await _search(query);
      if (generation != _searchGeneration) return;
      _searchResults = results;
    } catch (e, stack) {
      reportAppError(e, stack, context: 'searchVerses');
    }
    if (generation != _searchGeneration) return;
    _isSearching = false;
    notifyListeners();
  }

  void clearSearch() {
    _searchDebounce?.cancel();
    _searchGeneration++;
    _searchQuery = '';
    _isSearching = false;
    _searchResults = const [];
    notifyListeners();
  }

  // --- Reading aloud --------------------------------------------------------

  /// Whether the open chapter is being read aloud (or is paused).
  bool get isReading => _reader.isReading(this);

  /// The index in [verses] of the verse being read aloud, or null.
  int? get readingIndex => isReading ? _reader.index : null;

  bool _wasReading = false;
  int? _lastReadingIndex;

  /// Rebuilds the reader's screen when its reading starts, moves on or ends,
  /// and not for other screens' readings.
  void _onReaderChanged() {
    final reading = isReading;
    final index = readingIndex;
    if (reading == _wasReading && index == _lastReadingIndex) return;
    _wasReading = reading;
    _lastReadingIndex = index;
    notifyListeners();
  }

  /// Reads the open chapter aloud from the verse at [index] (the verse the
  /// chapter was opened at, or the first), carrying on into the chapters
  /// after it to the end of the book.
  Future<void> startReading([int? index]) async {
    if (_verses.isEmpty || _isLoadingChapter) return;
    var from = index;
    if (from == null) {
      final start = _startVerse;
      from = start == null ? 0 : _verses.indexWhere((v) => v.verse >= start);
      if (from < 0) from = 0;
    }
    await _reader.speak(
      this,
      spokenChapter(),
      start: from.clamp(0, _verses.length - 1),
      onFinished: _readOn,
    );
  }

  /// A verse tapped while reading: reading goes on from there.
  Future<void> readFromVerse(int index) async {
    if (!isReading || index < 0 || index >= _verses.length) return;
    await _reader.jumpTo(index);
  }

  Future<void> stopReading() => _reader.stopFor(this);

  /// The chapter was read to its end: the next one of the same book is
  /// opened and read, until the book ends.
  Future<void> _readOn() async {
    final at = _chapters.indexOf(_selectedChapter ?? -1);
    if (at < 0 || at + 1 >= _chapters.length) return;
    await _openChapter(_chapters[at + 1]);
    if (_verses.isEmpty || _chapterFailed) return;
    await _reader.speak(this, spokenChapter(), onFinished: _readOn);
  }

  /// What is said for each verse of the open chapter, one utterance a verse:
  /// the book and chapter before the first, then the section titles above a
  /// verse, then the verse. Verse numbers are not read; they break up the
  /// text without helping the listener.
  @visibleForTesting
  List<String> spokenChapter() {
    final book = _selectedBook;
    final titles = <int, List<String>>{};
    for (final story in _stories) {
      titles.putIfAbsent(story.verse, () => []).add(story.title);
    }
    return [
      for (final (i, verse) in _verses.indexed)
        [
          if (i == 0 && book != null)
            spokenHeading('${book.longName}, глава $_selectedChapter'),
          for (final title in titles[verse.verse] ?? const <String>[])
            spokenHeading(title),
          normalizeForSpeech(verse.text).replaceAll('\n\n', ' '),
        ].where((part) => part.isNotEmpty).join(' '),
    ];
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _reader.removeListener(_onReaderChanged);
    if (isReading) _reader.stop();
    super.dispose();
  }

  void increaseFontSize() => _setFontSize(_fontSize + 2);

  void decreaseFontSize() => _setFontSize(_fontSize - 2);

  void _setFontSize(double size) {
    final clamped = size.clamp(minFontSize, maxFontSize).toDouble();
    if (clamped == _fontSize) return;
    _fontSize = clamped;
    notifyListeners();
    unawaited(_saveFontSize(clamped).catchError((_) {}));
  }
}
