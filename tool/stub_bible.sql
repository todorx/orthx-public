-- Placeholder Bible for the public source tree: the schema of the real
-- database, two books, five verses each, from the King James Version (public
-- domain). tool/make_public_source.sh ships it as assets/db/mk_bible.dat,
-- scrambled with tool/bible_cipher.dart. Rebuild it with:
--   sqlite3 stub.db < tool/stub_bible.sql
--   dart run tool/bible_cipher.dart stub.db assets/db/mk_bible.dat
CREATE TABLE info (name TEXT NOT NULL, value TEXT NOT NULL, PRIMARY KEY (name));
CREATE TABLE books_all (book_number NUMERIC NOT NULL, short_name TEXT NOT NULL, long_name TEXT NOT NULL, book_color TEXT NOT NULL, is_present BOOLEAN NOT NULL, sorting_order NUMERIC NOT NULL DEFAULT 0, PRIMARY KEY (book_number));
CREATE TABLE books (book_number NUMERIC NOT NULL, short_name TEXT NOT NULL, long_name TEXT NOT NULL, book_color TEXT NOT NULL, sorting_order NUMERIC NOT NULL DEFAULT 0, PRIMARY KEY (book_number));
CREATE TABLE verses (book_number NUMERIC NOT NULL, chapter NUMERIC NOT NULL, verse NUMERIC NOT NULL, text TEXT NOT NULL DEFAULT '', PRIMARY KEY (book_number, chapter, verse));
CREATE TABLE introductions (book_number NUMERIC NOT NULL DEFAULT 0, introduction TEXT NOT NULL DEFAULT '', PRIMARY KEY (book_number));
CREATE TABLE stories (book_number NUMERIC NOT NULL, chapter NUMERIC NOT NULL, verse NUMERIC NOT NULL, order_if_several NUMERIC NOT NULL DEFAULT 0, title TEXT NOT NULL DEFAULT '', PRIMARY KEY (book_number, chapter, verse, order_if_several));
INSERT INTO info VALUES ('description', 'Placeholder text (King James Version, public domain), not the Macedonian Bible');
INSERT INTO info VALUES ('language', 'en');
INSERT INTO books_all VALUES (10, 'Gen', 'Genesis', '#ccccff', 1, 100);
INSERT INTO books_all VALUES (500, 'John', 'John', '#ff9966', 1, 5000);
INSERT INTO books VALUES (10, 'Gen', 'Genesis', '#ccccff', 100);
INSERT INTO books VALUES (500, 'John', 'John', '#ff9966', 5000);
INSERT INTO verses VALUES (10, 1, 1, 'In the beginning God created the heaven and the earth.');
INSERT INTO verses VALUES (10, 1, 2, 'And the earth was without form, and void; and darkness was upon the face of the deep. And the Spirit of God moved upon the face of the waters.');
INSERT INTO verses VALUES (10, 1, 3, 'And God said, Let there be light: and there was light.');
INSERT INTO verses VALUES (10, 1, 4, 'And God saw the light, that it was good: and God divided the light from the darkness.');
INSERT INTO verses VALUES (10, 1, 5, 'And God called the light Day, and the darkness he called Night. And the evening and the morning were the first day.');
INSERT INTO verses VALUES (500, 1, 1, 'In the beginning was the Word, and the Word was with God, and the Word was God.');
INSERT INTO verses VALUES (500, 1, 2, 'The same was in the beginning with God.');
INSERT INTO verses VALUES (500, 1, 3, 'All things were made by him; and without him was not any thing made that was made.');
INSERT INTO verses VALUES (500, 1, 4, 'In him was life; and the life was the light of men.');
INSERT INTO verses VALUES (500, 1, 5, 'And the light shineth in darkness; and the darkness comprehended it not.');
