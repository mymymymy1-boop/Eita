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

## Verification (2026-11-05)

- HTTPS certificate issued for eita.bizsp.net; nginx configuration validation passed.
- HTML, hero video and six JPG assets return HTTP 200 and match their Git blobs by SHA-256.
- Video byte-range request returns HTTP 206.
- Portal client cards increased from 4 to 5; Eita link occurs exactly once.
- Production portal and local mirror SHA-256: b9fd3ee44c25524190c35044988dd4dcec34fd3ccdb9785759b24f486cc10bf3.
- Browser visual inspection was unavailable because local browser use was disabled in Work settings. Content and media are unchanged from the existing GitHub Pages site.
- Compare deployed HTML against Git blob bytes, not the Windows checkout bytes, because checkout line endings may be CRLF.
