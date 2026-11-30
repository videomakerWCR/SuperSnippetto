#!/bin/zsh
set -euo pipefail
umask 077
cd "${0:A:h}"

parent=${1:?}
digest=${2:?}
build=${3:?}
relaunch=${4:?}
result=${5:?}
[[ "$parent" =~ '^[1-9][0-9]*$' ]] || exit 2

cleanup() {
  local stage="$PWD"
  rm -f "$stage/update.zip" "$stage/install-personal.sh" "$stage/install-update.sh" "$stage/output.txt"
  cd /
  rmdir "$stage" 2>/dev/null || true
}
trap cleanup EXIT

for attempt in {1..150}; do
  if ! kill -0 "$parent" 2>/dev/null; then break; fi
  /bin/sleep 0.2
done
if kill -0 "$parent" 2>/dev/null; then
  print 'SuperSnippetto non è uscita in tempo. L’aggiornamento non è stato installato.' > "$result"
  exit 1
fi

if /bin/zsh ./install-personal.sh --verified-update "$PWD/update.zip" "$digest" "$build" > output.txt 2>&1; then
  print 'Aggiornamento personale installato con il certificato esistente.' > "$result"
else
  message=$(/usr/bin/tail -n 3 output.txt)
  print -r -- "Aggiornamento personale non installato. $message" > "$result"
fi

if [[ "$relaunch" == yes ]]; then /usr/bin/open /Applications/SuperSnippetto.app; fi
