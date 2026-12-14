# Installazione con Apache

Guida rapida per un server Debian o Ubuntu che ha già **Apache** e **Docker** con il plugin Compose. llmbot-hub gira in Docker; Apache serve il suo dominio in HTTPS e gli inoltra le richieste. I comandi vanno eseguiti come root.

Serve:

- un dominio per l'hub, per esempio `hub.esempio.it`, che punta al server;
- le porte 80 e 443 aperte. Le porte 8080 e 8081 restano chiuse: l'hub le usa solo all'interno del server.

## 1. Avvia l'hub

```sh
curl -L https://github.com/LanetteRC/llmbot-hub-docker/archive/refs/heads/main.tar.gz | tar xz
cd llmbot-hub-docker-main
./load-image.sh
cp env.example .env
```

Nel file `.env` imposta `HUB_DOMAIN`, il dominio dell'hub, e `ADMIN_PASSWORD`, la password del pannello (almeno 12 caratteri). Se le porte 8080 o 8081 del server sono già occupate, imposta qui anche quelle da usare: vedi [Porte diverse](#porte-diverse). Poi:

```sh
docker compose -f docker-compose.no-caddy.yml up -d
```

## 2. Configura Apache

Nella prima riga metti il dominio dell'hub:

```sh
DOMINIO=hub.esempio.it
a2enmod proxy proxy_http
cat > /etc/apache2/sites-available/llmbot-hub.conf <<EOF
<VirtualHost *:80>
    ServerName $DOMINIO
    ProxyPass /.well-known/acme-challenge/ !
    ProxyPass / http://127.0.0.1:8080/ timeout=300
    ProxyPassReverse / http://127.0.0.1:8080/
</VirtualHost>
EOF
a2ensite llmbot-hub
systemctl restart apache2
apt install -y certbot python3-certbot-apache
certbot --apache -d $DOMINIO --redirect
```

Apache inoltra il dominio all'hub e aspetta una risposta fino a 5 minuti (`timeout=300`): una risposta del modello può richiedere tanto. Certbot chiede un'email, ottiene il certificato HTTPS, lo rinnova da solo e manda le visite in HTTP su HTTPS. La riga `acme-challenge` lascia ad Apache le verifiche del certificato.

Per controllare, `curl https://$DOMINIO/health` risponde `{"status":"ok"}`.

## 3. Apri il pannello

Il pannello non è sul dominio: si apre dal proprio computer, con un tunnel SSH verso il server.

```sh
ssh -L 8081:127.0.0.1:8081 utente@server
```

Con la connessione aperta, vai su `http://localhost:8081/admin/` e accedi con la password di `.env`. Aggiungi una chiave del modello (OpenAI o Anthropic), poi un sito: il pannello mostra l'indirizzo dell'hub e il token da inserire nel plugin del sito.

## Porte diverse

L'hub usa sul server la porta 8080 per i siti e la 8081 per il pannello, solo in locale. Se sono già occupate, scegline altre in `.env`, per esempio:

```sh
HUB_PORT=9080
PANEL_PORT=9081
```

poi riavvia con `docker compose -f docker-compose.no-caddy.yml up -d`. Le impostazioni in `.env` restano anche dopo gli aggiornamenti.

- Con `HUB_PORT`, metti la stessa porta nelle righe `ProxyPass` e `ProxyPassReverse` di Apache, al posto di 8080: nel file `/etc/apache2/sites-available/llmbot-hub.conf` e, dopo certbot, anche in `llmbot-hub-le-ssl.conf`. Poi `systemctl reload apache2`.
- Con `PANEL_PORT`, cambia il secondo numero del tunnel: `ssh -L 8081:127.0.0.1:9081 utente@server`. Il pannello resta su `http://localhost:8081/admin/`.
- Se è la porta 8081 del tuo computer a essere occupata, cambia il primo numero del tunnel: `ssh -L 9081:127.0.0.1:8081 utente@server`, e apri `http://localhost:9081/admin/`.

## Dati e aggiornamenti

I dati sono nel volume Docker `llmbot_data`: va incluso nei backup del server.

Per aggiornare, dalla cartella che contiene `llmbot-hub-docker-main` (il file `.env` resta com'è):

```sh
curl -L https://github.com/LanetteRC/llmbot-hub-docker/archive/refs/heads/main.tar.gz | tar xz
cd llmbot-hub-docker-main
./load-image.sh
docker compose -f docker-compose.no-caddy.yml up -d
```

Prima di un aggiornamento che cambia versione, fai un backup del volume con l'hub fermo, come spiega il [README](README.md#updating).
