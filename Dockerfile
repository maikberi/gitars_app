FROM dart:stable AS build
WORKDIR /app/server
COPY server/pubspec.yaml .
RUN dart pub get
COPY server/song_api.dart server/licensed_catalog.dart ./
COPY lib /app/lib
RUN dart compile exe song_api.dart -o /app/song-api

FROM dart:stable AS runtime
WORKDIR /app
COPY --from=build /app/song-api .
ENV PORT=8080
EXPOSE 8080
USER 65534
ENTRYPOINT ["/app/song-api"]

