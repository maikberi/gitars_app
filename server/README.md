# Загрузка песен с AmDm

Сервер получает страницу одной песни при открытии, разбирает текст и аккорды
штатным парсером приложения и возвращает строки в исходном порядке. Запросы
одной песни объединяются. Успешный ответ хранится в памяти до двух часов.

## Запуск

Для Docker используйте корень репозитория как контекст и `server/Dockerfile`
как путь к Dockerfile. Например, в Render выберите тип **Web Service**, среду
**Docker** и путь проверки работоспособности `/health`.

Для запуска без Docker из корня репозитория с установленным Flutter SDK:

```sh
flutter pub get
dart compile exe server/song_api.dart -o build/song-api
PORT=8080 WEB_ORIGIN=https://maikberi.github.io ./build/song-api
```

На хостинге опубликуйте процесс за HTTPS. `GET /health` подходит для проверки
работоспособности. Проверьте, что хостинг может получить страницу AmDm:

```sh
curl --get 'https://your-host.example/song' \
  --data-urlencode 'path=/akkordi/korol_i_shut/23540/kukla_kolduna/'
```

Укажите полный HTTPS-адрес маршрута `/song` в переменной репозитория GitHub
`SONG_API_URL` и запустите **Deploy web app to GitHub Pages**. Адрес приложения
и каталог остаются прежними. При отсутствии переменной приложение использует
существующие источники.
