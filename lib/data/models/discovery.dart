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
  'pesni_u_kostra': ('У костра', 'pcoster'),
  'pesni_iz_kino_i_multfilmov': ('Из кино', 'pfilm'),
  'dvorovye_pesni': ('Во дворе', 'pdvor'),
  'narodnye_i_zastolnye_pesni': ('За столом', 'pstol'),
  'voennye_armeyskie_pesni': ('Армейские', 'parmia'),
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

const portraits = {
  'Кино': 'coi',
  'Король и Шут': 'king',
  'Ария': 'aria',
  'Би-2': 'bi2',
  'Нервы': 'nervi',
  'Наутилус Помпилиус': 'nautilius',
  'МакSим': 'max',
};
