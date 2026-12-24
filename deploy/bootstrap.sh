#!/usr/bin/env bash
# Run from a trusted Debian/Ubuntu console. Argument is the deployment PUBLIC key body.
set -euo pipefail
umask 022
[[ $EUID == 0 && ${1:-} =~ ^AAAAC3NzaC1lZDI1NTE5AAAAI[A-Za-z0-9+/]{43}$ ]] || { echo 'Run as root with the Ed25519 public key body'; exit 1; }
user=bridge-deploy
domain=bridge.hamzamemon.me
home=/home/$user
site=/var/www/bridge
conf=/etc/nginx/sites-available/bridge
link=/etc/nginx/sites-enabled/bridge
bin=/usr/local/sbin/bridge-deploy
lib=/usr/local/lib/bridge-web
for tool in git nginx curl flock runuser ssh-keygen systemctl; do command -v "$tool" >/dev/null; done
systemctl is-active --quiet nginx
test -r /etc/ssh/ssh_host_ed25519_key.pub
if id "$user" &>/dev/null || getent group "$user" >/dev/null; then echo 'Account already exists'; exit 1; fi
for path in "$home" "$conf" "$link" "$site" "$bin" "$lib"; do
  if [[ -e $path || -L $path ]]; then echo "Already exists: $path"; exit 1; fi
done
config=$(nginx -T)
grep -Fq 'sites-enabled/*' <<<"$config" || { echo 'Nginx layout differs'; exit 1; }
if grep -Fq "$domain" <<<"$config"; then echo 'Hostname in use'; exit 1; fi
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
printf 'ssh-ed25519 %s\n' "$1" > "$tmp/public"
ssh-keygen -lf "$tmp/public"
base=https://raw.githubusercontent.com/HamzaMemon-G/bridge-web/085696945c02f69820fc8b5f9ec056cbe971732d/deploy
for file in bridge-deploy.sh publish.sh bridge.conf; do
  curl -fsS "$base/$file" -o "$tmp/$file"
done
sed -i 's|^bash .*publish.sh"$|bash /usr/local/lib/bridge-web/publish.sh|' "$tmp/bridge-deploy.sh"
grep -Fxq 'bash /usr/local/lib/bridge-web/publish.sh' "$tmp/bridge-deploy.sh"
bash -n "$tmp/bridge-deploy.sh"
bash -n "$tmp/publish.sh"
useradd -m -U -d "$home" -s /bin/bash "$user"
install -d -m 0755 -o "$user" -g "$user" "$site"
install -d -m 0700 -o "$user" -g "$user" "$home/.ssh"
install -d -m 0755 "$lib"
install -m 0755 "$tmp/bridge-deploy.sh" "$bin"
install -m 0644 "$tmp/publish.sh" "$lib/publish.sh"
as_bridge() { runuser -u "$user" -- env HOME="$home" "$@"; }
cd /
as_bridge git init --quiet --bare "$home/bridge-web.git"
as_bridge git --git-dir="$home/bridge-web.git" remote add origin https://github.com/HamzaMemon-G/bridge-web.git
printf 'restrict,command="%s" ssh-ed25519 %s bridge-web-actions\n' "$bin" "$1" > "$tmp/key"
install -o "$user" -g "$user" -m 0600 "$tmp/key" "$home/.ssh/authorized_keys"
awk '{print "VPS host key:",$1,$2}' /etc/ssh/ssh_host_ed25519_key.pub
as_bridge git --git-dir="$home/bridge-web.git" ls-remote origin refs/heads/main | cut -f1 | as_bridge "$bin"
install -m 0644 "$tmp/bridge.conf" "$conf"
ln -s "$conf" "$link"
verify_bridge() {
  for attempt in {1..10}; do
    if curl --max-time 3 -fsS -H "Host: $domain" http://127.0.0.1/ -o "$tmp/response" &&
       cmp -s "$tmp/response" "$site/current/index.html"; then
      return 0
    fi
    sleep 1
  done
  return 1
}
if ! nginx -t || ! systemctl reload nginx || ! verify_bridge; then
  unlink "$link"
  nginx -t && systemctl reload nginx
  echo 'Bridge virtual host disabled after failed check'
  exit 1
fi
echo 'Bridge HTTP verified. DNS and TLS still pending.'

