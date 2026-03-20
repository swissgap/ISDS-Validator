FROM nginx:1.27-alpine

# Remove defaults
RUN rm /etc/nginx/conf.d/default.conf && rm -rf /usr/share/nginx/html/*

COPY nginx.conf  /etc/nginx/conf.d/default.conf
COPY index.html  /usr/share/nginx/html/index.html

# OpenShift runs containers as arbitrary UID in root group.
# nginx directories must be group-writable.
RUN chown -R nginx:0 /usr/share/nginx/html \
    && chown -R nginx:0 /var/cache/nginx \
    && chown -R nginx:0 /var/log/nginx \
    && chown -R nginx:0 /etc/nginx/conf.d \
    && touch /var/run/nginx.pid \
    && chown nginx:0 /var/run/nginx.pid \
    && chmod -R g+rwX /var/cache/nginx /var/log/nginx /etc/nginx/conf.d /var/run/nginx.pid

USER nginx

# 8080 (not 80) to avoid needing root on OpenShift
EXPOSE 8080

CMD ["nginx", "-g", "daemon off;"]
