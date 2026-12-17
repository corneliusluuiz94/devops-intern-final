FROM nginx:1.27-alpine-slim

ARG BUILD_SHA=dev
LABEL org.opencontainers.image.revision="${BUILD_SHA}"

COPY nginx.conf /etc/nginx/nginx.conf
COPY index.html /usr/share/nginx/html/index.html

# Inject the build identifier into the page and the response header.
RUN sed -i "s/__BUILD_SHA__/${BUILD_SHA}/g" \
        /usr/share/nginx/html/index.html /etc/nginx/nginx.conf \
    && rm -f /etc/nginx/conf.d/default.conf

USER nginx
EXPOSE 8080

HEALTHCHECK --interval=10s --timeout=3s --start-period=5s --retries=3 \
    CMD wget -qO- http://127.0.0.1:8080/healthz || exit 1

CMD ["nginx", "-g", "daemon off;"]
