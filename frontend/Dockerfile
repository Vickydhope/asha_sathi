# Serves the prebuilt Flutter web app (build/web) on :3000 and proxies /api to the token server.
# Rebuild it with `flutter build web --release` after Dart changes. Dockerfile.source builds from source instead.
FROM nginx:1.27-alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY build/web /usr/share/nginx/html
EXPOSE 3000
