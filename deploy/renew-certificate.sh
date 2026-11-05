#!/bin/sh
set -eu
if [ "${RENEWED_LINEAGE:-}" = "/etc/letsencrypt/live/eita.bizsp.net" ]; then
    /usr/sbin/nginx -t
    /usr/bin/systemctl reload nginx
fi
