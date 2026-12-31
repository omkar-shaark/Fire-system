# Build context: the project root.
FROM ghcr.io/cirruslabs/flutter:stable AS build
WORKDIR /app
COPY frontend/pubspec.* ./
RUN flutter pub get
COPY frontend/ ./
# Everything is served from our own origin; nothing is fetched from a CDN.
RUN flutter build web --release --no-web-resources-cdn

FROM nginx:1.28-alpine
COPY infrastructure/nginx/site.conf.template /etc/nginx/templates/default.conf.template
COPY infrastructure/nginx/security-headers.conf /etc/nginx/snippets/security-headers.conf
COPY --from=build /app/build/web /usr/share/nginx/html
