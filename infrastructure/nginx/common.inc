# Shared locations. Client addresses are taken from the connection, never from request headers.
server_tokens off;
client_max_body_size 1m;
client_body_timeout 30s;
proxy_http_version 1.1;
proxy_set_header Host $host;
proxy_set_header X-Forwarded-For $remote_addr;
proxy_set_header X-Forwarded-Proto $scheme;
add_header X-Content-Type-Options nosniff always;
add_header X-Frame-Options DENY always;
add_header Referrer-Policy no-referrer always;

# Resolve at request time so rebuilt containers are found again.
resolver 127.0.0.11 valid=10s;
set $api http://api:8000;
set $admin http://admin:3000;

location ~ ^/api/v1/(scan/file|scan/message/ocr|reports)$ {
    limit_req zone=upload burst=10 nodelay;
    client_max_body_size 45m;
    proxy_read_timeout 90s;
    proxy_pass $api;
}
location /api/v1/ {
    limit_req zone=api burst=60 nodelay;
    proxy_read_timeout 90s;
    proxy_pass $api;
}
location /api/ { proxy_pass $api; }
location = /health { proxy_pass $api/health/live; }
location /.well-known/ { root /var/www; default_type application/json; try_files $uri =404; }
location / { client_max_body_size 1m; proxy_pass $admin; }
