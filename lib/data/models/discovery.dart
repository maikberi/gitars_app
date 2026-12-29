import 'artist.dart';

enum PopularPeriod {
  today('Сегодня'),
  week('За 7 дней'),
  month('За 30 дней'),
  allTime('Всё время');

  const PopularPeriod(this.label);
  final String label;

  String get catalogKey => 'popular/$name';
}

const artistNames = {
  'kino': 'Кино',
  'viktor_tsoy': 'Кино',
  'korol_i_shut': 'Король и Шут',
  'splin': 'Сплин',
  'ddt': 'ДДТ',
  'bi_2': 'Би-2',
  'zemfira': 'Земфира',
  'ariya': 'Ария',
  'nautilus_pompilius': 'Наутилус Помпилиус',
  'sektor_gaza': 'Сектор Газа',
  'grazhdanskaya_oborona': 'Гражданская Оборона',
  'agata_kristi': 'Агата Кристи',
  'mumiy_troll': 'Мумий Тролль',
  'zveri': 'Звери',
  'basta': 'Баста',
  'noize_mc': 'Noize MC',
  'nervy': 'Нервы',
  'lubeh': 'Любэ',
  'vysotskiy_vladimir': 'Владимир Высоцкий',
  'maksim': 'МакSим',
  'the_beatles': 'The Beatles',
  'nirvana': 'Nirvana',
  'metallica': 'Metallica',
  'radiohead': 'Radiohead',
  'oasis': 'Oasis',
  'ed_sheeran': 'Ed Sheeran',
  'green_day': 'Green Day',
};

const themes = {
  'pesni_u_kostra': ('Песни у костра', 'pcoster'),
  'pesni_iz_kino_i_multfilmov': ('Из кино', 'pfilm'),
  'dvorovye_pesni': ('Во дворе', 'pdvor'),
  'narodnye_i_zastolnye_pesni': ('За столом', 'pstol'),
  'voennye_armeyskie_pesni': ('Военные песни', 'parmia'),
  'turisticheskie_pesni': ('В походе', 'pcoster2'),
};

String artistUrl(String slug) => 'https://amdm.ru/akkordi/$slug/';

final themeCollections = [
  for (final entry in themes.entries)
    SongCollection(
        title: entry.value.$1,
        link: artistUrl(entry.key),
        imageUrl: 'lib/images/${entry.value.$2}.png'),
];

const _featuredThemeSlugs = [
  'pesni_iz_kino_i_multfilmov',
  'avtorskie_pesni',
  'raznye_pesni',
  'dvorovye_pesni',
  'narodnye_i_zastolnye_pesni',
  'peredelannye_pesni_parodii',
  'voennye_armeyskie_pesni',
  'pesni_u_kostra',
];

const _hiddenThemeSlugs = {'hristianskie_pesni', 'pesni_iz_anime'};

String? themeSlug(SongCollection collection) =>
    Uri.parse(collection.link).pathSegments.skip(1).firstOrNull;

List<SongCollection> displayThemeCollections(List<SongCollection> collections) {
  final bySlug = {
    for (final collection in collections) themeSlug(collection): collection,
  };
  for (final slug in ['voennye_armeyskie_pesni', 'pesni_u_kostra']) {
    bySlug[slug] = SongCollection(
      title: themes[slug]!.$1,
      link: bySlug[slug]?.link ?? artistUrl(slug),
    );
  }

  return [
    for (final slug in _featuredThemeSlugs)
      if (bySlug.remove(slug) case final collection?) collection,
    for (final entry in bySlug.entries)
      if (!_hiddenThemeSlugs.contains(entry.key)) entry.value,
  ];
}

const portraits = {
  'Кино': 'coi',
  'Король и Шут': 'king',
  'Ария': 'aria',
  'Би-2': 'bi2',
  'Нервы': 'nervi',
  'Наутилус Помпилиус': 'nautilius',
  'МакSим': 'max',
};
