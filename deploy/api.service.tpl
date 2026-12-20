[Unit]
Description=${PROJECT} API backend
After=network-online.target
Wants=network-online.target

[Service]
User=${SERVICE_USER}
Group=${SERVICE_USER}
WorkingDirectory=${APP_DIR}
EnvironmentFile=${APP_DIR}/.env
# FastEmbed caches the ~130 MB embedding model under $HF_HOME (or
# $HOME/.cache/huggingface). This service runs as ${SERVICE_USER}, whose home
# (/var/www for www-data) is not writable, so the download would fail at
# startup - logged as a warning while /health stays green - and every chat or
# form-search request would then 502. Point the cache at a directory the
# service user owns instead.
#
# Deliberately NOT under ${APP_DIR}: deploy.sh rsyncs the source there with
# --delete, which would wipe the cached model on every update.
Environment=HF_HOME=/opt/${PROJECT}/cache/huggingface
ExecStart=${APP_DIR}/venv/bin/uvicorn api.main:app \
  --host 127.0.0.1 --port ${PORT} \
  --proxy-headers --forwarded-allow-ips=127.0.0.1
Restart=always
RestartSec=3
NoNewPrivileges=true
PrivateTmp=true

[Install]
WantedBy=multi-user.target
