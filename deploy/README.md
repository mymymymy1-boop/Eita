# VPS deployment

- URL: https://eita.bizsp.net/
- Repository: mymymymy1-boop/Eita
- Checkout: /opt/apps/eita
- Public files: /opt/apps/eita/site (only HTML, JPG and MP4 assets)
- nginx site: /etc/nginx/sites-available/eita
- Dedicated read-only GitHub deploy key: /root/.ssh/gh_eita
- Certificate renewal hook: /etc/letsencrypt/renewal-hooks/deploy/eita-nginx
- Portal: https://apps.bizsp.net/ client materials category
- Local checkout: C:\dev\extentison\presentations\eita-site

The existing page and media are reused without content changes. No application process or AI API is needed. GitHub Pages remains available.

To update after a reviewed GitHub push, pull with `git -C /opt/apps/eita pull --ff-only`, then copy the tracked index.html and root JPG/MP4 assets into the site directory. Do not serve the Git checkout root. Follow C:\dev\_shared\VPS_DEPLOY_PLAYBOOK.md for production authorization.

The portal update script inserts one card into g-clients, updates the count, saves a backup outside the web root, and aborts on conflicting edits.
