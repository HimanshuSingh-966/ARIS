# deploy

systemd + nginx deployment scripts for the ARIS backend on a single Ubuntu/Debian VM.
The frontend is deployed separately on **Vercel**; only the FastAPI backend runs here.

Project-specific values come from arguments, never from hardcoded names, so the same
scripts can host another project on the same VM with a different port and domain.

## Prerequisites

- Ubuntu/Debian VM with: `nginx`, `certbot` (with `python3-certbot-nginx`), `rsync`,
  `git`, `envsubst` (package `gettext-base`), and a Python 3.11 interpreter
  (ARIS is pinned to 3.11 by `.python-version`)
- DNS subdomain (DuckDNS) pointed at the VM public IP, e.g. `aris-backend.duckdns.org`
- Oracle Cloud Security List: ingress TCP 80 and 443 from `0.0.0.0/0`

## Layout on the server

```
/opt/aris/
  backend/
    .env            # secrets, created by hand, never in git
    venv/
    api/ rag/ pipeline/ ...
    requirements.txt
  logs/
```

## One-time setup

1. Create the `.env` by hand first (the script refuses to run without it):

   ```bash
   sudo mkdir -p /opt/aris/backend
   sudo cp .env.example /opt/aris/backend/.env
   sudo nano /opt/aris/backend/.env   # fill real values, set PORT=8002
   sudo chmod 600 /opt/aris/backend/.env
   ```

   Required keys: `PORT`, `ARIS_API_KEY`, `GEMINI_API_KEY`, `GROQ_API_KEY`,
   `B2_KEY_ID`, `B2_APP_KEY`, `B2_ENDPOINT`, `B2_BUCKET_NAME`, `SUPABASE_URL`,
   `SUPABASE_SERVICE_KEY`; optionally `ARIS_ALLOWED_ORIGINS`.

2. Run setup:

   ```bash
   sudo ./setup.sh --project aris --port 8002 --domain aris-backend.duckdns.org \
     --source-dir /home/ubuntu/projects/ARIS \
     --python /home/ubuntu/.pyenv/versions/3.11.9/bin/python3
   ```

   `--python` must be an ABSOLUTE path: the script runs under sudo, where `HOME` is
   `/root`, so `~/.pyenv` would not resolve to the invoking user's pyenv. It only
   matters on the first run; later runs reuse the existing venv.

3. Verify:

   ```bash
   systemctl status aris-api
   curl https://aris-backend.duckdns.org/api/v1/health
   ```

   The first boot may take a while: ARIS's lifespan pre-loads the FastEmbed model
   (~130 MB download on a fresh machine), which is why the health check waits up to
   two minutes.

   The model is cached at `/opt/aris/cache/huggingface` (the unit sets `HF_HOME`),
   owned by the service user. It sits outside `/opt/aris/backend` on purpose:
   `deploy.sh` rsyncs the source with `--delete`, so a cache inside it would be
   wiped on every update.

## Frontend (Vercel)

Set these in the Vercel dashboard, then redeploy:

- `ARIS_API_KEY` — the same value as the VM's `.env`
- `ARIS_API_ORIGIN=https://aris-backend.duckdns.org`

The browser never sees either value; `frontend/api/proxy.js` (Edge function) injects
the key and forwards `/api/*` to this VM.

## Updates

```bash
sudo ./deploy.sh --project aris --source-dir /home/ubuntu/projects/ARIS
```

Add `--git` to have the script run `git pull --ff-only` in the source dir first. Note
that runs as root, so git may complain about "dubious ownership" on a repo owned by
another user; if it does, pull as your own user first and run `deploy.sh` without
`--git`.

## Notes

- The backend binds `127.0.0.1` only; nginx is the sole public entry point.
- `data/master_pdfs/` is not needed on the server: those master PDFs are build-time
  input for the forms extractor only, and the running application never reads them.
- `.env` stays on the server only, mode 600. It is excluded from every rsync.

## Troubleshooting

```bash
systemctl status aris-api
journalctl -u aris-api -n 100 --no-pager
nginx -t
```
