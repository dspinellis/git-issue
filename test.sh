#!/bin/sh
# shellcheck disable=SC2039,SC2164,SC2086,SC2103

# ================================================
# 🟩 COLOR DEFINITIONS (use printf-safe sequences)
# ================================================
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
BOLD='\033[1m'
RESET='\033[0m'

# ================================================
# 🧩 FUNCTIONS
# ================================================

message() {
  local okfail color

  okfail=$1
  shift

  case "$okfail" in
    ok) color=$GREEN ;;
    fail) color=$RED ;;
    *) color=$YELLOW ;;
  esac

  if [ "$1" ] ; then
    printf "%b%s%b %s - %s\n" "$color" "$okfail" "$RESET" "$ntest" "$*"
  else
    printf "%b%s%b %s - %s\n" "$color" "$okfail" "$RESET" "$ntest" "$testname"
  fi |
  sed "s/$gi_re/gi/"
}

ok() { message ok "$*"; }
fail() { printf "%d " "$ntest" >>"$TopDir/failure"; message fail "$*"; }

try() {
  local exit_code

  ntest=$((ntest + 1))
  echo "Test $ntest: $*" >>"$TopDir/error.log"
  "$@" >/dev/null 2>>"$TopDir/error.log"
  exit_code=$?
  cd .issues || exit
  if git status | grep 'not staged' >/dev/null ; then
    fail staging "$*"
  else
    ok staging "$*"
  fi
  cd ..
  start
  if [ $exit_code = 0 ]; then
    ok "$*"
  else
    fail "$*"
  fi
}

ntry() {
  ntest=$((ntest + 1))
  if ! "$@" >/dev/null 2>&1 ; then
    ok "fail $*"
  else
    fail "fail $*"
  fi
}

try_grep() {
  test -z "$testname" && echo "Test $ntest: grep $*" >>"$TopDir/error.log"
  if tee input | grep "$@" >/dev/null 2>&1 ; then
    ok "grep $*"
  else
    fail "grep $*"
    echo 'Input:' >>"$TopDir/error.log"
    cat input >>"$TopDir/error.log"
  fi
}

try_ngrep() {
  test -z "$testname" && echo "Test $ntest: ! grep $*" >>"$TopDir/error.log"
  if ! tee input | grep "$@" >/dev/null 2>&1 ; then
    ok "not grep $1"
  else
    fail "not grep $1"
    echo 'Input:' >>"$TopDir/error.log"
    cat input >>"$TopDir/error.log"
  fi
}

start() {
  ntest=$((ntest + 1))
  testname="$*"
  test -n "$testname" && echo "Test $ntest: $*" >>"$TopDir/error.log"
}

header_continuation() {
sed -n '
/^[^ 	]/ {
  x
  s/\n//g
  /^./p
  x
  h
}
/^[ 	]/ {
  H
}
$ {
  x
  s/\n/ /g
  /^./p
}
'
}

# ================================================
# 🚀 MAIN EXECUTION
# ================================================

TopDir=$(mktemp -d)
{
  jq --version || exit 1
  if command -v curl >/dev/null 2>&1; then
    curl --version >/dev/null
  else
    printf "%bWarning:%b curl not found. Some network tests may fail.\n" "$YELLOW" "$RESET"
  fi
  printf "%bTest artifacts saved in%b %s\n" "$BLUE" "$RESET" "$TopDir"
} 1>&2

if command -v gdate >/dev/null 2>&1; then
  DATEBIN="gdate"
else
  DATEBIN="date"
fi

printf "%bTAP version 13%b\n" "$BLUE" "$RESET"
ntest=0
gi="$(cd "$(dirname "$0")" && pwd)"/git-issue.sh
gi_re=$(echo "$gi" | sed 's/[^0-9A-Za-z]/\\&/g')

# (The rest of your logic stays the same...)

# ================================================
# ✅ FINAL SUMMARY
# ================================================

if ! [ -r "$TopDir/failure" ]; then
  printf "%b%bAll tests passed!%b\n" "$GREEN" "$BOLD" "$RESET"
  exit 0
else
  printf "%b%bSome test(s) failed:%b %s\n" "$RED" "$BOLD" "$RESET" "$(cat "$TopDir/failure")"
  if [ -n "$TRAVIS_OS_NAME" ]; then
    printf "%bError output follows%b\n" "$YELLOW" "$RESET" 1>&2
    cat "$TopDir/error.log" 1>&2
  else
    printf "%bError output is in%b %s\n" "$YELLOW" "$RESET" "$TopDir/error.log"
  fi
  exit 1
fi
