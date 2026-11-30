#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"

build_only=false
archive=''
expected_digest=''
expected_build=''
case "${1:-}" in
  '') ;;
  --build-only) build_only=true ;;
  --archive) archive=${2:?Archivio dell’app compilata mancante.} ;;
  --verified-update)
    archive=${2:?Archivio mancante.}
    expected_digest=${3:?SHA-256 mancante.}
    expected_build=${4:?Build mancante.}
    [[ "$expected_digest" =~ '^[a-f0-9]{64}$' && "$expected_build" =~ '^[1-9][0-9]{0,8}$' ]] || exit 2
    [[ $(/usr/bin/shasum -a 256 "$archive" | cut -d ' ' -f1) == "$expected_digest" ]] || { print -u2 'Il pacchetto è cambiato dopo la verifica.'; exit 1; }
    ;;
  *) print -u2 'Modalità di installazione sconosciuta.'; exit 2 ;;
esac

name='SuperSnippetto Personal Code Signing'
bundle_id=it.local.SuperSnippetto
keychain="$HOME/Library/Keychains/login.keychain-db"
destination=/Applications/SuperSnippetto.app
plist_buddy=/usr/libexec/PlistBuddy
previous_requirement=''
previous_version=''

umask 077
work_dir=$(mktemp -d)
stage=''
cleanup() {
  if [[ -n "$stage" ]]; then
    if [[ -d "$stage/Previous.app" && ! -e "$destination" ]]; then
      mv "$stage/Previous.app" "$destination" || { print -u2 "Copia precedente: $stage/Previous.app"; stage=''; }
    fi
    if [[ -n "$stage" ]]; then rm -rf "$stage"; fi
  fi
  rm -rf "$work_dir"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

if ! $build_only; then
  install_lock="${destination:h}/.SuperSnippetto-install"
  if ! mkdir "$install_lock"; then
    print -u2 'Applicazioni non è scrivibile o c’è già un’installazione in corso.'
    exit 1
  fi
  stage=$install_lock
  if [[ -e "$destination" || -L "$destination" ]]; then
    if [[ -L "$destination" ]] || [[ "$("$plist_buddy" -c 'Print CFBundleIdentifier' "$destination/Contents/Info.plist")" != "$bundle_id" ]]; then
      print -u2 'La destinazione non è un bundle SuperSnippetto esistente.'
      exit 1
    fi
    previous_version=$("$plist_buddy" -c 'Print CFBundleVersion' "$destination/Contents/Info.plist")
    if [[ "$("$plist_buddy" -c 'Print SuperSnippettoPersonalInstall' "$destination/Contents/Info.plist" 2>/dev/null || true)" == true ]]; then
      codesign --verify --deep --strict "$destination"
      previous_requirement=$(codesign -d -r- "$destination" 2>&1 | sed -n 's/^designated => //p')
      if [[ -z "$previous_requirement" ]]; then
        print -u2 'La firma della versione personale installata non è riconoscibile.'
        exit 1
      fi
    fi
  fi
fi
if [[ -n "$expected_build" && -z "$previous_requirement" ]]; then
  print -u2 'L’app installata non ha una firma personale da conservare.'
  exit 1
fi

personal_app="$work_dir/SuperSnippetto.app"
if [[ -n "$archive" ]]; then
  ditto -x -k "$archive" "$work_dir"
else
  ./build.sh
  ditto SuperSnippetto.app "$personal_app"
fi
codesign --verify --deep --strict -R="identifier \"$bundle_id\"" "$personal_app"
incoming_version=$("$plist_buddy" -c 'Print CFBundleVersion' "$personal_app/Contents/Info.plist")
autoload -Uz is-at-least
if [[ -n "$previous_version" ]] && ! is-at-least "$previous_version" "$incoming_version"; then
  print -u2 'È già installata una versione più recente di SuperSnippetto.'
  exit 1
fi
if [[ -n "$expected_build" && ( "$incoming_version" != "$expected_build" || "$incoming_version" == "$previous_version" ) ]]; then
  print -u2 'La build scaricata non corrisponde al nuovo aggiornamento.'
  exit 1
fi

find_identifiers() {
  security find-identity -p codesigning "$keychain" |
    awk -F '"' -v name="$name" '$2 == name { split($1, fields, " "); print fields[2] }' | sort -u
}

if [[ ! -f "$keychain" ]]; then
  print -u2 'Portachiavi login non disponibile. Accedi al tuo utente macOS e riprova.'
  exit 1
fi
identity=$(find_identifiers)
replaced_identity=false
if [[ -z "$identity" ]]; then
  if [[ -n "$expected_build" ]]; then
    print -u2 'La chiave personale non è disponibile nel Portachiavi. L’aggiornamento è stato annullato per mantenere i permessi.'
    exit 1
  fi
  if security find-certificate -c "$name" "$keychain" >/dev/null 2>&1; then
    print -u2 'La chiave di firma personale non è accessibile. Sblocca il Portachiavi login e riprova con la chiave originale.'
    exit 1
  fi
  if [[ -n "$previous_requirement" ]]; then replaced_identity=true; fi
  print 'Creo il certificato personale e conservo la chiave nel Portachiavi login.'
  password=$(/usr/bin/openssl rand -hex 24)
  /usr/bin/openssl req -new -x509 -newkey rsa:2048 -nodes -sha256 -days 3650 \
    -subj "/CN=$name/" -addext 'basicConstraints=critical,CA:FALSE' \
    -addext 'keyUsage=critical,digitalSignature' -addext 'extendedKeyUsage=codeSigning' \
    -out "$work_dir/certificate.pem" -keyout "$work_dir/key.pem"
  /usr/bin/openssl pkcs12 -export -in "$work_dir/certificate.pem" -inkey "$work_dir/key.pem" \
    -out "$work_dir/identity.p12" -passout "pass:$password"
  security import "$work_dir/identity.p12" -f pkcs12 -k "$keychain" -P "$password" -x -T /usr/bin/codesign
  unset password
  rm -f "$work_dir/key.pem" "$work_dir/identity.p12"
  identity=$(find_identifiers)
fi
if [[ ! "$identity" =~ '^[[:xdigit:]]{40}$' ]]; then
  print -u2 'Il Portachiavi deve contenere una sola identità SuperSnippetto Personal Code Signing.'
  exit 1
fi

"$plist_buddy" -c 'Set SuperSnippettoPersonalInstall true' "$personal_app/Contents/Info.plist" 2>/dev/null ||
  "$plist_buddy" -c 'Add SuperSnippettoPersonalInstall bool true' "$personal_app/Contents/Info.plist"
codesign --force --timestamp=none --keychain "$keychain" --sign "$identity" --identifier "$bundle_id" "$personal_app"
codesign --verify --deep --strict "$personal_app"
requirement="identifier \"$bundle_id\" and certificate leaf = H\"${identity:l}\""
codesign --verify --strict -R="$requirement" "$personal_app"
if [[ -n "$previous_requirement" ]] && ! $replaced_identity; then
  codesign --verify --strict -R="$previous_requirement" "$personal_app"
fi

if $build_only; then
  mkdir -p .build/personal
  personal_output=$(mktemp -d "$PWD/.build/personal/build.XXXXXX")
  ditto "$personal_app" "$personal_output/SuperSnippetto.app"
  print "Build personale verificata: $personal_output/SuperSnippetto.app"
  exit 0
fi

if pgrep -x SuperSnippetto >/dev/null; then
  print -u2 'Scegli Esci dal menu di SuperSnippetto e rilancia il comando per installare.'
  exit 1
elif [[ $? -ne 1 ]]; then
  print -u2 'Non è stato possibile verificare se SuperSnippetto è in esecuzione.'
  exit 1
fi

ditto "$personal_app" "$stage/SuperSnippetto.app"
codesign --verify --deep --strict "$stage/SuperSnippetto.app"
if [[ -e "$destination" ]]; then mv "$destination" "$stage/Previous.app"; fi
mv "$stage/SuperSnippetto.app" "$destination"
if [[ -n "$previous_requirement" ]] && ! $replaced_identity; then
  print 'Aggiornamento completato. È stato riusato il certificato dell’installazione personale.'
elif $replaced_identity; then
  print 'SuperSnippetto è installata con un nuovo certificato. Concedi di nuovo Accessibilità e Monitoraggio input.'
else
  print 'SuperSnippetto è installata. Se macOS lo richiede, concedi Accessibilità e Monitoraggio input.'
fi
