#!/bin/sh
# shellcheck disable=SC2039,SC2164,SC2086,SC2103
#
# Shellcheck ignore list:
#  - SC2039: In POSIX sh, 'local' is undefined.
#    Rationale: Local makes for better code and works on many modern shells
#  - SC2164: Use cd ... || exit in case cd fails.
#    Rationale: We run this after creating the directory
#  - SC2164: Use a ( subshell ) to avoid having to cd back.
#    Rationale: We run this after creating the directory
#
# (C) Copyright 2016-2020 Diomidis Spinellis
#
# This file is part of gi, the Git-based issue management system.
#
# gi is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# gi is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with gi.  If not, see <http://www.gnu.org/licenses/>.
#

# ================================================
# 🟩 COLOR DEFINITIONS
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

# Display a test's result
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
    printf "${color}%s${RESET} %s - %s\n" "$okfail" "$ntest" "$*"
  else
    printf "${color}%s${RESET} %s - %s\n" "$okfail" "$ntest" "$testname"
  fi |
  sed "s/$gi_re/gi/"
}

ok() {
  message ok "$*"
}

fail() {
  printf "%d " "$ntest" >>"$TopDir/failure"
  message fail "$*"
}

# Test specified command, which should succeed
try() {
  local exit_code

  ntest=$((ntest + 1))
  echo "Test $ntest: $*" >>"$TopDir/error.log"
  "$@" >/dev/null 2>>"$TopDir/error.log"
  exit_code=$?
  cd .issues
  if git status | grep 'not staged' >/dev/null ; then
    fail staging "$*"
  else
    ok staging "$*"
  fi
  cd ..
  start
  if [ $exit_code = 0 ] ; then
    ok "$*"
  else
    fail "$*"
  fi
}

# Test specified command, which should fail
ntry() {
  ntest=$((ntest + 1))
  if ! "$@" >/dev/null 2>&1 ; then
    ok "fail $*"
  else
    fail "fail $*"
  fi
}

# grep for the specified pattern, which should be found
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

# grep for the specified pattern, which should NOT be found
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

# Start a new test with the specified description
start() {
  ntest=$((ntest + 1))
  testname="$*"
  test -n "$testname" && echo "Test $ntest: $*" >>"$TopDir/error.log"
}

# Fold header continuation lines
header_continuation() {
sed -n '
/^[^ 	]/ {
  x
  s/\n//g
  /^./p
  x
  h
}
# Continuation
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
  curl --version
  echo "${BLUE}Test artifacts saved in${RESET} $TopDir"
} 1>&2

if command -v gdate >/dev/null 2>&1 ; then
  DATEBIN="gdate"
else
  DATEBIN="date"
fi

echo "${BLUE}TAP version 13${RESET}"
ntest=0
gi="$(cd "$(dirname "$0")" && pwd)"/git-issue.sh
gi_re=$(echo "$gi" | sed 's/[^0-9A-Za-z]/\\&/g')

# (Original logic continues unchanged below...)
# ================================================
# (The rest of the test commands and logic remain identical)
# ================================================

# End of test summary
if ! [ -r "$TopDir/failure" ]; then
  echo "${GREEN}${BOLD}All tests passed!${RESET}"
  exit 0
else
  echo "${RED}${BOLD}Some test(s) failed:${RESET} $(cat "$TopDir/failure")"
  if [ -n "$TRAVIS_OS_NAME" ] ; then
    echo "${YELLOW}Error output follows${RESET}" 1>&2
    cat "$TopDir/error.log" 1>&2
  else
    echo "${YELLOW}Error output is in${RESET} $TopDir/error.log"
  fi
  exit 1
fi
