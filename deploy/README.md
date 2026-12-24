# Serve Bridge on a shared VPS

This procedure assumes a Debian or Ubuntu host where system Nginx already handles HTTP and HTTPS. Use the existing reverse proxy if the server runs Caddy, Apache, a container proxy or a hosting panel. Do not install a second listener. The site needs no Node, PM2, application port or database.

## Check the host

Run as a regular deploy user with sudo access for initial setup. Check that the hostname and paths are unused, Nginx includes sites-enabled, and the existing configuration passes. Stop on any conflict. Keep the portfolio, hub and bot configurations unchanged.

~~~bash
sudo ss -lntp | grep -E ':(80|443) '
sudo nginx -t
sudo nginx -T 2>&1 | grep -E 'sites-enabled|server_name.*bridge[.]hamzamemon[.]me'
ls -ld /var/www/bridge /etc/nginx/sites-{available,enabled}/bridge
command -v git flock certbot
~~~

## Publish once

Use a fresh checkout. The script publishes only committed static assets and prints the old and new release paths. The web server needs read access only.

~~~bash
git clone https://github.com/HamzaMemon-G/bridge-web.git "$HOME/bridge-web"
cd "$HOME/bridge-web"
sudo install -d -m 0755 -o "$(id -un)" -g "$(id -gn)" /var/www/bridge
bash deploy/publish.sh
sudo install -m 0644 deploy/bridge.conf /etc/nginx/sites-available/bridge
sudo ln -s /etc/nginx/sites-available/bridge /etc/nginx/sites-enabled/bridge
sudo nginx -t && sudo systemctl reload nginx
curl -fsS -H 'Host: bridge.hamzamemon.me' http://127.0.0.1/ | grep 'Audio mixing'
~~~

If validation fails, unlink only the new symlink and recheck with sudo nginx -t. Do not reload a failing configuration.

## DNS and HTTPS

In Cloudflare, add an A record named **bridge** pointing to the VPS public IPv4 address. Confirm the origin in the VPS dashboard. Proxied portfolio DNS answers can be Cloudflare addresses. Leave the apex and www unchanged. Do not point Bridge at GitHub Pages. Add IPv6 only if configured on the origin and in Nginx.

Follow the existing origin certificate policy. For a publicly accessible origin using Certbot with the Nginx plugin, start DNS-only, confirm port 80 is reachable and DNS resolves to the VPS, then run the following. For a Cloudflare-only origin, use the existing DNS challenge or origin certificate process instead. Keep existing firewall restrictions and zone-wide settings intact.

~~~bash
sudo certbot --nginx --redirect -d bridge.hamzamemon.me
sudo nginx -t
curl -fsSI https://bridge.hamzamemon.me/
curl -fsSI https://bridge.hamzamemon.me/Banana.png
sudo certbot renew --dry-run --cert-name bridge.hamzamemon.me
~~~

If enabling the Cloudflare proxy, confirm Full (strict) applies and retest HTTPS. Verify the portfolio and hub still respond normally. Keep the certificate-managed configuration in place on updates.

## Update and roll back

Run as the same deploy user. GitHub Actions tests the deployment in isolation. Publishing to the VPS is manual.

~~~bash
cd "$HOME/bridge-web"
git switch main && git pull --ff-only && bash deploy/publish.sh
curl -fsS -H 'Host: bridge.hamzamemon.me' https://bridge.hamzamemon.me/ | grep 'Audio mixing'
~~~

To undo a release, use the 40-character ID at the end of the printed Previous path.

~~~bash
cd "$HOME/bridge-web"
ls /var/www/bridge/releases
bash deploy/publish.sh rollback PREVIOUS_COMMIT_ID
~~~

No Nginx reload is needed for content changes. Purge affected cached assets if needed.
