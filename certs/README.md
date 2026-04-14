# certs/ — TLS certificate placement

This directory is mounted read-only into the container at `/certs`.

**Certificate files are gitignored and must never be committed to version control.**

---

## Enabling TLS

1. Place your certificate and private key here:
   - `certs/server.crt` — PEM-encoded certificate (or full chain file)
   - `certs/server.key` — PEM-encoded private key (unencrypted)

2. Uncomment the TLS lines in your env file.

   For single-model mode — edit `env/gemma4-e2b.cuda.env`:
   ```
   LLAMA_ARG_SSL_CERT_FILE=/certs/server.crt
   LLAMA_ARG_SSL_KEY_FILE=/certs/server.key
   ```

   For router mode — edit `env/router.env`:
   ```
   LLAMA_ARG_SSL_CERT_FILE=/certs/server.crt
   LLAMA_ARG_SSL_KEY_FILE=/certs/server.key
   ```

3. Restart the stack:
   ```bash
   docker compose --profile server down && docker compose --profile server up -d
   ```

4. Update client URLs and smoke test commands to use `https://`:
   ```bash
   export BASE=https://localhost:8080
   ```

---

## Self-signed certificate for local testing

```bash
openssl req -x509 -newkey rsa:4096 -sha256 -days 365 -nodes \
  -keyout certs/server.key \
  -out certs/server.crt \
  -subj "/CN=localhost" \
  -addext "subjectAltName=DNS:localhost,IP:127.0.0.1"
```

For self-signed certs, add `-k` (insecure) or `--cacert certs/server.crt` to curl:

```bash
curl -k -fs https://localhost:8080/health
```

---

## Production certificates

For production deployments, use certificates from a trusted CA.

**Option A — Let's Encrypt (direct)**
Use `certbot` or `acme.sh` to issue a certificate and place the resulting files here.
Certificates expire after 90 days; automate renewal and restart.

**Option B — Reverse proxy (recommended for internet-facing use)**
Handle TLS at a reverse proxy (nginx, Caddy, Traefik) and keep llama.cpp on HTTP
internally. This is lower risk and easier to manage:

```
Internet → HTTPS:443 (reverse proxy) → HTTP:8080 (llama-server container)
```

Expose only the reverse proxy port externally; bind `LLAMA_HOST_PORT` to `127.0.0.1`
or a private network interface:

```
LLAMA_HOST_PORT=127.0.0.1:8080    # not exposed to external interfaces
```
