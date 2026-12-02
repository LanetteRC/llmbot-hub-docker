# llmbot-hub, ready to run

The Docker image of **llmbot-hub**, and the files to run it on a server.

llmbot-hub is one server, with its panel, that gives a chatbot to many websites. A site sends the visitor's message to the hub. The hub answers with a model from OpenAI or Anthropic (Claude), and the model can use the tools of that site.

Version **0.1.0**, for `amd64` (Intel and AMD) and `arm64` servers.

The hub runs with Docker, behind [Caddy](https://caddyserver.com), which serves it over HTTPS and gets the certificate by itself.

## What you need

- A Linux server with Docker and the Compose plugin.
- A domain for the hub, such as `hub.example.com`, whose DNS points to the server.
- Ports 80 and 443 open: Caddy needs both to get the certificate.

## Steps

1. Get these files:

   ```sh
   git clone https://github.com/LanetteRC/llmbot-hub-docker.git
   cd llmbot-hub-docker
   ```

   Without git:

   ```sh
   curl -L https://github.com/LanetteRC/llmbot-hub-docker/archive/refs/heads/main.tar.gz | tar xz
   cd llmbot-hub-docker-main
   ```

2. Get the image. The script downloads the one made for the server, checks it, and loads it into Docker:

   ```sh
   ./load-image.sh
   ```

3. Copy `env.example` to `.env` and fill it:

   ```sh
   cp env.example .env
   ```

   | Variable | What it is |
   | --- | --- |
   | `HUB_DOMAIN` | The domain of the hub |
   | `ADMIN_PASSWORD` | The password of the panel |

4. Start:

   ```sh
   docker compose up -d
   ```

5. Open `https://<domain>/admin/` and log in with the password.

6. Add a **model key** (an OpenAI or Anthropic API key), then a **site**. When the site is saved, the panel shows two values: the address of the hub and the token of the site. Put them in the site's plugin.

## Where things are

- The database is the file `hub.db` in the volume `llmbot_data`, mounted at `/data` in the container.
- The certificates are in the volume `llmbot_caddy_data`.
- The logs: `docker compose logs -f hub`.

## Updating

```sh
git pull
./load-image.sh
docker compose up -d
```

The database is migrated when the hub starts.

## The image by hand

The images are the files of each [release](https://github.com/LanetteRC/llmbot-hub-docker/releases), one for each kind of server, with their SHA-256 sums in `SHA256SUMS`. To load one without the script:

```sh
curl -fL https://github.com/LanetteRC/llmbot-hub-docker/releases/download/v0.1.0/llmbot-hub-0.1.0-linux-amd64.tar.gz | docker load
```
