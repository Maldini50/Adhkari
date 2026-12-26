# Content sources

## Interface font

Noto Sans Arabic is distributed under the SIL Open Font License 1.1.
The license is included in NotoSansArabic-OFL.txt.

- https://github.com/google/fonts/tree/main/ofl/notosansarabic

## Quran text and font
The Quran text and Hafs_20.ttf are supplied together in Hafs_20.zip by QuranEnc, from the King Fahd Glorious Quran Printing Complex. The text is preserved verbatim in corpus.json. The font is unmodified.

- https://quranenc.com/ar/home/api
- https://quranenc.com/downloads/assets/Hafs_20.zip
- Source archive SHA-256: ECEC1701C36C9DFB488E3E710D3F759C06C7347559C2527E7B6721A2BEBBA387
- Publisher: King Fahd Glorious Quran Printing Complex

## Chapter and page metadata
Tanzil Quran metadata, version 1.0, copyright 2008–2009 Tanzil.info, CC BY.

- https://tanzil.net/res/text/metadata/quran-data.xml
- SHA-256: 8867C1D88191472ADEC9DB694B3CD9F135B1A2EF580574D32CF888DCB22C5C7A

## Tafsir
Tafsir Al-Muyassar, King Fahd Glorious Quran Printing Complex, retrieved from Quran.com resource 16 (ar-tafsir-muyassar). Source HTML is retained. Grouped verses are linked only when the source explicitly lists their references. The source does not provide a verified mapping for 70:29–30 and 81:11–14; these entries are deliberately unavailable.

- https://api.quran.com/api/v4/resources/tafsirs
- https://api.quran.com/api/v4/tafsirs/16/by_chapter/1
- https://quran.tech/resources/cms-144
- License stated by the directory: CC BY-NC-ND. Review the publisher's terms and obtain permission before commercial distribution.
- https://creativecommons.org/licenses/by-nc-nd/4.0/

## Audio
The first-run audio catalog offers 105 complete-surah recordings by Aaqib Azeez (Wikimedia Commons user Atcovi). The app streams recordings on request and offers optional per-surah offline downloads. Licenses vary by individual file: most are CC0 1.0; these surahs use CC BY-SA 4.0: 52, 63, 64, 70, 75, 76, 78, 79, 80, 81, 82, 85, 93, 95, 96, 97, 98, 99, 100, 101, 102, 108 and 112. For those files, the app displays the per-surah license and identifies the reciter; recordings are streamed/downloaded unmodified. Anyone redistributing a CC BY-SA copy must preserve attribution, link the license, state whether changes were made, and share any adapted version under the same license.

Surahs 2–7 and 9 are omitted because the available files are exceptionally large; surahs 71–72 are omitted because the available files are WAV and require a separate compatible download path. This is a single-reciter starter catalog, not a multi-reciter library.

- Reciter category and licensing note: https://commons.wikimedia.org/wiki/Category:Recitations_of_the_Qur%27an_by_Aaqib_Azeez
- Per-file license cross-check and attribution table: https://maqamat.dev/en/credits
- CC BY-SA 4.0 terms: https://creativecommons.org/licenses/by-sa/4.0/

The Quran audio page also provides an online reciter search using the MP3Quran v4 read-only API. Users can search for named reciters (including Al-Minshawi, Al-Hussary, Al-Banna, Yasser Al-Dosari, Hassan Saleh, Maher Al-Muaiqly and Ahmed Al-Ajmi), choose an available recitation, and stream a surah from the provider's CDN. The app does not package or re-host these third-party recordings. The API being free to query does not mean the audio recordings are public domain or freely redistributable; recording rights remain with their respective rights holders and provider terms apply.

- MP3Quran API documentation: https://docs.mp3quran.net/
- Reciter search and recitation endpoints: https://api.mp3quran.net/v4/reciters and https://api.mp3quran.net/v4/recitations
- Surah playback endpoint documentation: https://docs.mp3quran.net/play-audio

Android offers optional adhan recordings, downloaded only after the user selects them in the adhan sound library:

- Adhan.ogg, 42 seconds, author Aishatu98, CC0 1.0: https://commons.wikimedia.org/wiki/File:Adhan.ogg
- Beautiful_adhan.ogg, 2 minutes 34 seconds, author Adam-synagda, CC0 1.0: https://commons.wikimedia.org/wiki/File:Beautiful_adhan.ogg
- The_Adhan_-_Muslim_Call_to_Prayer_-_Aaqib_Azeez.mp3, 1 minute 27 seconds, author Atcovi / Aaqib Azeez, CC0 1.0: https://commons.wikimedia.org/wiki/File:The_Adhan_-_Muslim_Call_to_Prayer_-_Aaqib_Azeez.mp3
- Azan.ogg, 3 minutes 3 seconds, author Andrewler, CC BY-SA 4.0: https://commons.wikimedia.org/wiki/File:Azan.ogg

The CC BY-SA 4.0 recording is distributed unmodified with attribution and a license link. The recordings are not embedded in the APK; Android downloads them from Wikimedia Commons when requested. Each imported or downloaded adhan sound can be previewed and selected independently for each prayer in prayer settings. On iOS, users may import a compatible PCM WAV notification sound shorter than 30 seconds.

## Adhkar and hadith
Selected Arabic texts, grades and references are from HadeethEnc.com, accessed through its public API. Each entry preserves the original narration and links to its source. Where a short phrase is shown, it is a verbatim excerpt of the narration. The selection is not a complete edition of Hisn al-Muslim.

- https://hadeethenc.com/ar/api-docs
- https://hadeethenc.com/api/v1/hadeeths/one/?id=5490&language=ar
- The source's Arabic text is shown even when the interface is in English.

## Classical hadith collections

The 42 texts of al-Nawawi's Forty Hadith and selections of 25 texts each from
Sahih al-Bukhari and Sahih Muslim are from the Arabic editions published by
the Hadith API project. The original numbering and text are retained. The
collection title identifies the source, and the Nawawi texts retain their
original attributions and grading comments. Review individual grading comments
in the text where the compiler and later scholars differ.

- https://github.com/fawazahmed0/hadith-api
- https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@1/editions/ara-nawawi.json
- https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@1/editions/ara-bukhari.json
- https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@1/editions/ara-muslim.json

## Names

The enumeration follows the list published by the Egyptian Ministry of Awqaf.
Scholarly enumerations differ. The enumeration is not presented as a separately
authenticated prophetic narration.

- https://awkafonline.gov.eg/content-sections/99/3171/

## Maps

Map roads and mosque locations are fixed, limited-area snapshots from
OpenStreetMap. © OpenStreetMap contributors, available under the Open Database
License (ODbL). The extracted database is distributed under ODbL 1.0. Coverage
is limited to approximately 0.01° squares around the ten built-in cities.
The map is not a live or complete mosque directory. The source snapshots were
obtained from the OSM map API with fixed bounding boxes, without sending a
user's location.

- https://www.openstreetmap.org/copyright
- https://opendatacommons.org/licenses/odbl/1-0/
- https://api.openstreetmap.org/api/0.6/map

## Zakat calculation

The optional cash-wealth estimate uses the 85 g gold threshold and 2.5% lunar
year rate described by Egypt's Dar al-Ifta. Users enter their own gold price
and eligible wealth. Consult a qualified scholar for individual circumstances.

- https://www.dar-alifta.org/en/fatwa/details/4585/paying-zakat-on-wealth-in-monthly-installments
\n\n## Mosque photography\n\nThe home prayer card uses two photographs of the Muhammad Ali Mosque in Cairo from Wikimedia Commons. They are loaded on demand from Commons and are not bundled in the APK. Both files are marked as CC0 / public-domain dedication on their file pages.\n\n- Muhamed_Ali_Mosque.jpg, author Hesham Ebaid, CC0 1.0: https://commons.wikimedia.org/wiki/File:Muhamed_Ali_Mosque.jpg\n- Muhamedali.jpg, public-domain dedication: https://commons.wikimedia.org/wiki/File:Muhamedali.jpg\n- CC0 1.0: https://creativecommons.org/publicdomain/zero/1.0/\n