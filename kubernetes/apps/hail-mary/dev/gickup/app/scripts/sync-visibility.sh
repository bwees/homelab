#!/bin/sh
# gickup sets a mirror's visibility only when it creates the mirror. This makes each
# Forgejo mirror match its GitHub repo. A repo that GitHub does not list keeps its setting.
. /scripts/common.sh

github_repos() {
  each_page github "user/repos?per_page=100&visibility=$1" '"full_name": *"[^"]*"' \
    | cut -d'"' -f4 | tr 'A-Z' 'a-z'
}

mirrors() {
  each_page forgejo "repos/search?limit=50&mode=mirror&is_private=$1" \
    '"original_url":"https://github.com/[^"]*"' \
    | sed 's#.*github.com/##; s#"$##; s#\.git$##'
}

# $1: the "private" value to look for on Forgejo, $2: the GitHub repos that have
# the other value, $3: the new "private" value
change() {
  for repo in $(mirrors "$1"); do
    if echo "$2" | grep -qxF "$(echo "$repo" | tr 'A-Z' 'a-z')"; then
      echo "$repo: private=$1 -> private=$3"
      forgejo "repos/$repo" -o /dev/null -X PATCH \
        -H 'Content-Type: application/json' -d "{\"private\":$3}"
    fi
  done
}

private=$(github_repos private)
public=$(github_repos public)
test -n "$private$public"

change false "$private" true
change true "$public" false
