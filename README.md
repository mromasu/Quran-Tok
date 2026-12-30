# Quran playlist

A listening player for the whole Quran: one verse per slide, in revelation order, with English, Kazakh and Russian translations. It is a plain website with no build step: serve the folder with any web server. Only the recitation comes from another site, alquran.cloud.

For personal, non-commercial use.

## TikTok mode and Memorize

Two switches, one at the top and one at the lower right. With both off, the playlist is in revelation order.

- **Memorize** shows the whole section with every word hidden. Tap the microphone and recite: words appear as they are heard, and each verse is marked. A mark can be corrected by tapping the verse's number, and without a microphone the text can be shown and marked by hand.
- A verse you knew counts as known by heart. It fades with time and comes back to be checked after 1 day, 6 days, then longer and longer (the SM-2 method). A forgotten verse is learned again.
- **TikTok mode** chooses the next passage. While listening these are passages that fit the listener's level, topics, and what they already know or have heard. With Memorize on, checks that are due come first, then passages being learned, then new ones. About one in six comes from a topic they have not taken up. `feed.js` holds these rules, `feed.json` the passages. Everything it learns stays on the device.

## Sources

- **Order:** the traditional order published by [Tanzil](https://tanzil.net/docs/revelation_order), with surahs 96, 74 and 73 each read in two parts.
- **Arabic text:** [quran.ws](https://text.quran.ws), CC BY 4.0. **Font:** KFGQPC HAFS Uthmanic Script, King Fahd Glorious Quran Printing Complex, unmodified.
- **English:** Saheeh International.
- **Russian:** Elmir Kuliev, text from [Tanzil](https://tanzil.net/trans/).
- **Kazakh:** Khalifa Altai Charity Foundation edition, with scanning errors mended; 2:228 and 2:281 are from Khalifa Altai's 1991 translation ([QuranEnc](https://quranenc.com/en/browse/kazakh_altai/1), V1.0.0).
- **Recitation:** Mishary Rashid Alafasy ([official app](https://www.alafasy.co)), streamed from [alquran.cloud](https://alquran.cloud/terms-and-conditions), which allows personal and educational use. 37:152 and 78:40 come from [EveryAyah](https://everyayah.com), which has corrected versions of them. No recordings are stored here.
- **Passages in TikTok mode:** the divisions of al-Tafsir al-Munir by Wahba al-Zuhayli (verse ranges only).
- **Topics:** two printed topic indexes of the Quran, data by the University of Leeds (Qurany) and Tarteel's Quranic Universal Library, CC BY 4.0; al-Ghazali's Jawahir al-Quran. Grouping them into 16 topics is this site's own.
- **Which passages belong together:** [QurSim](https://aclanthology.org/L12-1051/) by Abdul-Baquee Sharaf and Eric Atwell, University of Leeds, from the commentary of Ibn Kathir. The direction, earlier to later, follows the order of revelation.
- **Levels:** Meccan before Medinan, law last (after Bukhari 4993); the exact rule is this site's own.
- **Interface fonts:** Onest and Readex Pro, SIL Open Font License 1.1.

The recitation and the translations belong to their owners.

## Voice check

The recitation is checked on the device itself. `voice.html` is the first trial page. `voice.js` is [Tilawa](https://github.com/yazinsai/tilawa) (`@tilawa/core` 3.1.0) with onnxruntime-web 1.30.0, both MIT, bundled unchanged; its models load from tilawa.dev, and its usage reports are turned off.

The voice model is fetched as soon as the page has opened, so the microphone answers at once. Browsers that ask to save data load it on the first use instead.

## Home screen

The page offers to be added to the home screen, at most once in 30 days, and from a button at the end of the surah list. Chrome, Edge and Samsung Internet show their own install question; Safari and Firefox do not let a page do that, so the steps are shown. `sw.js` keeps a copy of the page's own files for when there is no connection.

## Settings

The gear holds the text sizes and what Memorize checks: the words only, or the words and tajweed (Tilawa's Pronunciation Mode). Tajweed hints are shown in blue and never change how a verse is marked.
