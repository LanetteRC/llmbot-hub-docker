# llmbot-hub, ready to run

The Docker image of **llmbot-hub**, and the files to run it on a server.

llmbot-hub is one server, with its panel, that gives a chatbot to many websites. A site sends the visitor's message to the hub. The hub answers with a model from OpenAI or Anthropic (Claude), and the model can use the tools of that site.

Version **1.0.0**, for `amd64` (Intel and AMD) and `arm64` servers.

In italiano: [INSTALLAZIONE.md](INSTALLAZIONE.md), l'installazione su un server con Apache.

The hub runs with Docker, behind [Caddy](https://caddyserver.com), which serves it over HTTPS and gets the certificate by itself.

The hub has two ports:

| Port | What it serves | Who reaches it |
| --- | --- | --- |
| 8080 | What the sites call (`/v1/…`) | The internet, through Caddy and the domain |
| 8081 | The panel | The server only: you open it through an SSH tunnel |

The panel's login is therefore not open to the internet.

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
   | `ADMIN_PASSWORD` | The password of the panel. The hub does not start while it is still `change-me` |

4. Start:

   ```sh
   docker compose up -d
   ```

5. Open the panel through an SSH tunnel. On your own computer:

   ```sh
   ssh -L 8081:127.0.0.1:8081 <you>@<the server>
   ```

   While that connection is open, open `http://localhost:8081/admin/` on your computer and log in with the password. The tunnel carries port 8081 of your computer to port 8081 of the server, inside the SSH connection: only who can log in to the server with SSH can open the panel.

6. Add a **model key** (an OpenAI or Anthropic API key), then a **site**. When the site is saved, the panel shows two values: the address of the hub (`https://<domain>`) and the token of the site. Put them in the site's plugin.

7. In the site's **Impostazioni**, check its **limits**: how many messages its visitors can send, how many tokens it may use in a month, how long its conversations are kept. A new site gets defaults; the monthly tokens have no limit until you set one.

## With a reverse proxy already on the server

When the server already has a web server that serves HTTPS, such as nginx or Apache, leave Caddy out: `docker-compose.no-caddy.yml` starts the hub alone, with the port of the sites on the server's loopback, `127.0.0.1:8080`. The steps above stay the same, with two differences:

- Start with `docker compose -f docker-compose.no-caddy.yml up -d`, and use the same `-f` in every `docker compose` command, as in [Updating](#updating).
- When the ports 8080 or 8081 of the server are taken, set others in `.env` with `HUB_PORT` and `PANEL_PORT`, and use them in the proxy and in the tunnel.
- Configure the web server to forward the hub's domain (the `HUB_DOMAIN` of `.env`) to `http://127.0.0.1:8080`, over HTTPS. The domain is the hub's alone: the sites call its `/v1/…` addresses.

Let the web server wait **at least 5 minutes** for an answer: one answer of the model can take that long, and nginx and Apache stop waiting after 60 seconds unless told otherwise.

nginx, in the `server` block of the domain:

```nginx
location / {
    proxy_pass http://127.0.0.1:8080;
    proxy_set_header Host $host;
    proxy_read_timeout 300s;
    proxy_send_timeout 300s;
}
```

Apache, in the `VirtualHost` of the domain, with `mod_proxy` and `mod_proxy_http` enabled:

```apache
ProxyPass / http://127.0.0.1:8080/ timeout=300
ProxyPassReverse / http://127.0.0.1:8080/
```

The two files use the same project and the same volume: going from one to the other keeps the data. Add `--remove-orphans` to the first `up` after leaving `docker-compose.yml`, to remove the Caddy container.

## Where things are

- The data is in the volume `llmbot_data`, mounted at `/data` in the container: the database `hub.db`, and in `sites/` one file for each WordPress site, `<site id>.db`, with its rules and the copy of its content. A backup takes the whole folder. Deleting a site in the panel deletes its file.
- The certificates are in the volume `llmbot_caddy_data`.
- The logs: `docker compose logs -f hub`.

## Updating

```sh
git pull
./load-image.sh
docker compose up -d
```

The database is migrated when the hub starts.

### From 0.1.0 to 1.0.0

Two things change, and starting the old version again does not undo them:

- The panel is no longer at `https://<domain>/admin/`: open it through the tunnel of step 5. `git pull` brings the `docker-compose.yml` that publishes its port.
- The copies of the WordPress sites move out of `hub.db`, each into the file of its site in `sites/`. At its first start, before it answers the sites, the hub moves each copy with its rules, language and synonyms, and logs one line for each site: `wordpress: the copy of s_… moved out of hub.db: 120 documents`. Nothing has to be rebuilt: the search finds the same documents. A move cut short, by a crash or a full disk, is made again whole at the next start.

Before updating, take a backup of the volume, with the hub stopped: while it runs, part of the database can be in `hub.db-wal`, and a copy of the files would miss it.

```sh
docker compose stop hub
docker run --rm -v llmbot_data:/data -v "$PWD":/backup alpine \
  tar czf /backup/llmbot-data-0.1.0.tar.gz -C /data .
```

During the move the copies are there twice, and `hub.db` is then written again whole to give back its space: leave free on the disk twice the size of `hub.db`.

After the update, in each WordPress site's **Contenuti**, press **Ricostruisci ora** once. The copies made by 0.1.0 do not know which records each document was made from, so a change to a record does not refresh them until they are rebuilt.

To go back to 0.1.0, restore the backup. Started on the moved data, 0.1.0 runs and its health check passes, but it finds no copy, and every WordPress chat fails.

```sh
docker compose stop hub
docker run --rm -v llmbot_data:/data -v "$PWD":/backup alpine \
  sh -c 'find /data -mindepth 1 -delete && tar xzf /backup/llmbot-data-0.1.0.tar.gz -C /data'
```

Then load and start 0.1.0 (`VERSION=0.1.0` in `load-image.sh`, `llmbot-hub:0.1.0` in `docker-compose.yml`). What was written after the backup, such as conversations and usage, is lost.

## The image by hand

The images are the files of each [release](https://github.com/LanetteRC/llmbot-hub-docker/releases), one for each kind of server, with their SHA-256 sums in `SHA256SUMS`. To load one without the script:

```sh
curl -fL https://github.com/LanetteRC/llmbot-hub-docker/releases/download/v1.0.0/llmbot-hub-1.0.0-linux-amd64.tar.gz | docker load
```
