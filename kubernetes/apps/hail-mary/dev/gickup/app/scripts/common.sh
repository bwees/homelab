#!/bin/sh
# Shared helpers for the sync scripts. They need FORGEJO_URL, FORGEJO_TOKEN and GITHUB_TOKEN.
set -eu

forgejo() {
  path=$1
  shift
  curl -fsS --retry 5 --retry-all-errors --retry-delay 10 \
    -H "Authorization: token $FORGEJO_TOKEN" "$@" "$FORGEJO_URL/api/v1/$path"
}

github() {
  curl -fsS -H "Authorization: token $GITHUB_TOKEN" "https://api.github.com/$1"
}

# Prints the pattern's matches from each page of a list, until a page has none.
# $1: forgejo or github, $2: path with its query, $3: grep pattern
each_page() {
  page=1
  while matches=$("$1" "$2&page=$page" | grep -o "$3") && [ -n "$matches" ]; do
    echo "$matches"
    page=$((page + 1))
  done
}
