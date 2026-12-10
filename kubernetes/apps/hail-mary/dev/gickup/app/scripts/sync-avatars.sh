#!/bin/sh
# gickup cannot set avatars, so this copies each GitHub avatar to the Forgejo user or org
# with the same name. Orgs that gickup creates get their avatar on the next run.
. /scripts/common.sh

upload() {
  curl -fsSL "https://github.com/$2.png?size=460" | base64 | tr -d '\n' \
    | sed 's/^/{"image":"/; s/$/"}/' \
    | forgejo "$1" -o /dev/null -H 'Content-Type: application/json' -d @-
}

user=$(forgejo user | grep -o '"login":"[^"]*"' | cut -d'"' -f4)
upload user/avatar "$user"

orgs=$(each_page forgejo 'admin/orgs?limit=50' '"name":"[^"]*"' | cut -d'"' -f4)
for org in $orgs; do
  upload "orgs/$org/avatar" "$org" || echo "no GitHub avatar for $org"
done
