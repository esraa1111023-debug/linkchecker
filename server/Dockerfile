# Build from the repository root:  docker build -f server/Dockerfile -t linkcheck-server .
FROM dart:stable AS build
WORKDIR /src
COPY core core
COPY server server
WORKDIR /src/server
RUN dart pub get && dart compile exe bin/server.dart -o /server

FROM scratch
COPY --from=build /runtime/ /
COPY --from=build /server /server
EXPOSE 8080
CMD ["/server"]
