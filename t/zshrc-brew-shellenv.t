#!/usr/bin/env bash

# Load the Homebrew block of .zshrc in a shell that has Homebrew first on
# PATH, as .zshenv sets it in a non-login shell, then check that the block
# still caches and loads the Homebrew environment.

set -eEuo pipefail
if ((BASH_VERSINFO[0] >= 4)); then
  shopt -s inherit_errexit
fi

Zshrc=$(cd "$(dirname "$0")/.." && pwd)/.zshrc
Work=$(mktemp -d)
trap 'rm -rf "$Work"' EXIT

Zsh=$(command -v zsh)
Prefix=
for dir in /opt/homebrew /usr/local /home/linuxbrew/.linuxbrew; do
  if [[ -e $dir/bin/brew ]]; then
    Prefix=$dir
    break
  fi
done
Fails=0

if [[ -z $Prefix ]]; then
  echo "ok - skipped, Homebrew is not installed"
  exit 0
fi

fail() {
  echo "not ok - $1" >&2
  ((Fails++)) || true
}

check() {
  local name=$1
  shift
  if "$@"; then echo "ok - $name"; else fail "$name"; fi
}

is() {
  local got=$1 want=$2 name=$3
  if [[ $got == "$want" ]]; then
    echo "ok - $name"
  else
    fail "$name (got '$got', want '$want')"
  fi
}

setup() {
  {
    awk '/^zshrc_load_status "plugins"/ { exit }
      p { print }
      /^zshrc_load_status "brew"/ { p = 1 }' "$Zshrc"
    cat <<'EOT'
print -r -- "$HOMEBREW_PREFIX"
EOT
  } >"$Work/brew.zsh"
}

# Load the block with the work directory as HOME and return the prefix it set.
run() {
  env -i HOME="$Work" \
    PATH="$Prefix/bin:$Prefix/sbin:/usr/bin:/bin:/usr/sbin:/sbin" \
    "$Zsh" -f "$Work/brew.zsh"
}

test_brew_shellenv() {
  setup
  is "$(run)" "$Prefix" "HOMEBREW_PREFIX is set with Homebrew first on PATH"
  check "the cache contains the Homebrew environment" \
    grep -q HOMEBREW_PREFIX "$Work/.cache/zsh/brew_shellenv"
}

test_brew_shellenv

if ((Fails > 0)); then
  echo "$Fails failure(s)" >&2
  exit 1
fi
