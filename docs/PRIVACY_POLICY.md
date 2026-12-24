# Политика за приватност — Кандило

**Последна измена:** 13 ноември 2026 г.
**Апликација:** Кандило (iOS: `com.todorx.orthx`, Android: `com.pravoslaven_kalendar`)

## Накратко

Оваа апликација **не собира никакви лични податоци**. Нема кориснички сметки,
нема аналитика и нема реклами. Единствениот мрежен повик е за сликите на мапата
на манастири и цркви, и тоа само кога мапата е отворена. Сѐ што апликацијата
чува останува на вашиот уред.

## Кои податоци се чуваат

Апликацијата чува само поставки и омилени молитви, локално на уредот:

| Што | Каде | Зошто |
| --- | --- | --- |
| Омилени молитви (идентификатор и време на зачувување) | Локална SQLite база `pravoslaven_database.db` | За да ги најдете вашите омилени молитви |
| Темна тема, вклучено/исклучено | Поставки на апликацијата на уредот | Ваша поставка за изгледот |
| Големина на текстот во апликацијата | Поставки на апликацијата на уредот | Ваша поставка за пристапност |
| Висок контраст, вклучено/исклучено | Поставки на апликацијата на уредот | Ваша поставка за пристапност |
| Фонт за дислексија, вклучено/исклучено | Поставки на апликацијата на уредот | Ваша поставка за пристапност |
| Дополнителни читања, вклучено/исклучено | Поставки на апликацијата на уредот | Ваша поставка за приказот |
| Монашки пост (според Типикот), вклучено/исклучено | Поставки на апликацијата на уредот | Ваша поставка за приказот на постот |
| Последно отворена книга и глава од Библијата | Поставки на апликацијата на уредот | За да продолжите таму каде што сте застанале |
| Големина на текстот во Библијата | Поставки на апликацијата на уредот | Ваша поставка за читањето |
| Дека почетниот поздрав е виден | Поставки на апликацијата на уредот | За да не се прикажува повторно |
| Дневно известување: вклучено, час и минута | Поставки на апликацијата на уредот | За да го закаже дневното потсетување |
| Читање на глас: вклучено/исклучено и брзина | Поставки на апликацијата на уредот | Ваша поставка за пристапност |
| Закажано дневно известување | Систем за известувања на уредот | Потсетувањето се закажува локално на уредот и не се испраќа од сервер |
| Привремена копија на вградениот текст на Библијата | Привремената папка на апликацијата (не се вклучува во резервни копии) | За да се чита брзо; тоа е текст од апликацијата, а не ваши податоци |

Тоа е сѐ. Не се чуваат имиња, адреси на е-пошта, локација, контакти,
идентификатори на уредот ниту историја на користење. Известувањата се
закажуваат локално на уредот: нема сервер што ги испраќа и нема токени за
известување.

## Пренос на податоци

Апликацијата не испраќа ваши податоци никаде. Целиот православен календар,
споменувањата на светителите и текстот на Светото Писмо се вградени во самата
апликација, а литургискиот ден се пресметува на уредот. Читањето на глас
(гласот „Suze“) исто така работи на самиот уред: текстот не се праќа никаде,
а говорот не се снима.

Единствен исклучок е мапата на манастирите и црквите: кога ќе ја отворите, уредот
бара слики (плочки) на мапата од серверот на OpenFreeMap
(`tiles.openfreemap.org`). Така тој сервер ги гледа IP-адресата на уредот,
делот од мапата што се прегледува и ознаката на апликацијата (User-Agent).
Нема сметка, нема колачиња и апликацијата не му праќа ништо друго. Податоците
на мапата се © соработниците на OpenStreetMap. Важи [политиката за приватност на
OpenFreeMap](https://openfreemap.org/privacy/). Апликацијата не ја користи
вашата локација.

Ако допрете „Насоки“, координатите на тоа место се отвораат во Google Maps (или
во прелистувачот ако Google Maps не е инсталиран); ако допрете „Отвори во
Мапи“, се предаваат на апликацијата за мапи на вашиот уред. Понатаму важат
условите на таа апликација.

## Дозволи што ги бара апликацијата

- `POST_NOTIFICATIONS` — само ако вклучите дневно известување.
- `RECEIVE_BOOT_COMPLETED` — за да го врати закажаното известување по рестарт
  на уредот.
- `SCHEDULE_EXACT_ALARM` — за известувањето да стигне точно во поставеното
  време.
- `VIBRATE` — за вибрација при известување.
- `INTERNET` — само за сликите на мапата на манастири и цркви (OpenFreeMap).

Апликацијата не бара дозвола за локација, камера, микрофон, контакти ниту
датотеки.

## Бришење на податоците

Бришењето на апликацијата ги брише сите зачувани поставки и омилени молитви.
Нема копија на сервер, бидејќи не постои сервер.

## Деца

Апликацијата е погодна за сите возрасти и не собира податоци од никого,
вклучувајќи деца под 13 години.

## Промени

Секоја измена на оваа политика ќе биде објавена на оваа адреса со нов датум
на последна измена.

## Контакт

За прашања за приватноста: **todorovski@todorx.dev**

---

# Privacy Policy — Orthodox Calendar (English)

**Last updated:** 13 November 2026
**Application:** Кандило (iOS: `com.todorx.orthx`, Android: `com.pravoslaven_kalendar`)

## Summary

This application **collects no personal data**. There are no user accounts, no
analytics and no advertising. The only network request is for the images of the
monasteries and churches map, and only while the map is open. Everything the app stores stays on your device.

## What is stored

Only settings and saved prayers, held locally:

| What | Where | Why |
| --- | --- | --- |
| Favourite prayers (id and saved time) | Local SQLite database `pravoslaven_database.db` | So you can find your saved prayers |
| Dark theme on/off | App preferences on the device | Your display choice |
| App text size | App preferences on the device | Your accessibility choice |
| High contrast on/off | App preferences on the device | Your accessibility choice |
| Dyslexia-friendly font on/off | App preferences on the device | Your accessibility choice |
| Additional readings on/off | App preferences on the device | Your display choice |
| Monastic fasting rule (Typikon) on/off | App preferences on the device | Your choice of fasting display |
| Bible: last book and chapter opened | App preferences on the device | To resume where you left off |
| Bible text size | App preferences on the device | Your reading choice |
| Whether the first-run welcome has been seen | App preferences on the device | So it is not shown again |
| Daily notification: enabled, hour, minute | App preferences on the device | To schedule the daily reminder |
| Read-aloud: on/off and speed | App preferences on the device | Your accessibility choice |
| The scheduled daily notification | The device's notification system | The reminder is scheduled locally on the device; no server sends it |
| A temporary working copy of the bundled Bible text | The app's temporary folder (not included in backups) | So the text opens quickly; this is the app's own text, not your data |

No names, email addresses, location, contacts, device identifiers or usage
history are stored. Notifications are scheduled locally on the device: no server
sends them and there are no push tokens.

## Data transmission

The app sends none of your data anywhere. The calendar, the saints' commemorations
and the scripture text are all bundled with the app, and the liturgical day is
computed on-device. Reading aloud (the "Suze" voice) also runs on the device:
the text is sent nowhere and the speech is not recorded.

The one exception is the map of monasteries and churches: when you open it, the
device requests map images (tiles) from the OpenFreeMap server
(`tiles.openfreemap.org`). That server therefore sees the device's IP address,
the part of the map being viewed and the app's User-Agent. There is no account,
no cookies, and the app sends nothing else. The map data is © OpenStreetMap
contributors. The [OpenFreeMap privacy policy](https://openfreemap.org/privacy/)
applies. The app does not use your location.

Tapping "Насоки" (Directions) opens that place's coordinates in Google Maps (or
in the browser when Google Maps is not installed); tapping "Отвори во Мапи"
(Open in Maps) hands them to the maps app on your device. From there, that
app's own terms apply.

## Permissions requested

- `POST_NOTIFICATIONS` — only if you enable the daily notification.
- `RECEIVE_BOOT_COMPLETED` — to restore a scheduled notification after a restart.
- `SCHEDULE_EXACT_ALARM` — so the notification arrives at the exact time set.
- `VIBRATE` — to vibrate on notification.
- `INTERNET` — only for the images of the monasteries and churches map (OpenFreeMap).

No location, camera, microphone, contacts or file permissions are requested.

## Deleting your data

Uninstalling the app removes all stored settings and saved prayers. There is no
server-side copy, because there is no server.

## Children

The app is suitable for all ages and collects no data from anyone, including
children under 13.

## Changes

Any change to this policy will be published at this address with a new
last-updated date.

## Contact

Privacy questions: **todorovski@todorx.dev**
