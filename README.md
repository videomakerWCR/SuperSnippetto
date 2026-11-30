# SuperSnippetto

<img src="Resources/AppIcon.png" width="160" alt="Icona SuperSnippetto: frammento di testo con fulmine">

Espansore di testo nativo per macOS, scritto in Swift con SwiftUI e AppKit. Implementazione indipendente in sviluppo: la parità completa con l'app di riferimento non è ancora raggiunta.

## Compilazione

Richiede un Mac Apple Silicon con macOS 13 o successivo e i Command Line Tools Apple.

Repository e release: [videomakerWCR/SuperSnippetto](https://github.com/videomakerWCR/SuperSnippetto).

```sh
./build.sh
open SuperSnippetto.app
```

La build scarica Sparkle 2.10.0 dalla distribuzione ufficiale e ne verifica lo SHA-256. La licenza del framework è inclusa. `build.sh` usa una firma ad hoc per lo sviluppo locale. L'icona macOS è già inclusa; per rigenerarla dal PNG originale:

```sh
./make-icon.sh
```

La prima volta concedi personalmente Accessibilità e Monitoraggio input dalle Impostazioni di Sistema. Questi permessi servono per l'espansione nelle altre app. L'anteprima locale dei campi non li richiede.

### Installazione personale senza account Apple Developer

Scarica dalla release lo ZIP `SuperSnippetto-VERSIONE-installer-macOS-arm64.zip`. Estrai il file, esci da SuperSnippetto dal menu nella barra di macOS e apri **Installa SuperSnippetto.app**. Premi **Installa o aggiorna**. L’installer contiene già la build per Apple Silicon e richiede macOS 13 o successivo.

Su ogni Mac l’installer usa il certificato personale presente nel Portachiavi login. Se manca, lo crea durante l’installazione. Se il Portachiavi chiede a `codesign` di accedere alla chiave, puoi autorizzarlo dalla finestra di macOS. Il passaggio da una firma diversa o la perdita della chiave originale richiedono di concedere di nuovo Accessibilità e Monitoraggio input. Con la stessa chiave, l’installer verifica che la nuova build soddisfi il requisito di firma della precedente.

Per passare dalla 0.4.2 personale alla 0.4.3 usa l’installer una volta. Dalla 0.4.3 l’app controlla il feed firmato, prepara lo ZIP in background e lo installa all’uscita o con **Installa e riavvia**. Durante l’aggiornamento la nuova app è firmata con la chiave già nel Portachiavi e deve soddisfare il requisito di firma della versione installata. Se la chiave non è accessibile, l’aggiornamento si ferma. L’installer pubblico è firmato ad hoc e macOS potrebbe richiedere un’approvazione prima dell’apertura.

Per produrre l’installer dai sorgenti sul Mac di sviluppo esegui `./make-personal-installer.sh`. Resta disponibile anche l’installazione diretta dai sorgenti:

```sh
./install-personal.sh
```

Questa variante compila l’app e richiede i Command Line Tools. I due installer installano in `/Applications/SuperSnippetto.app` e richiedono accesso in scrittura ad Applicazioni.

## Funzioni disponibili

- Libreria di frammenti e raccolte, ricerca, alias, menu e scorciatoie.
- Ricerca rapida con scorciatoia modificabile, anteprime, navigazione ↑/↓, Invio per inserire nel campo originale, chiusura con clic esterno o Esc.
- Testo, rich text, HTML, immagini locali e script con abilitazione esplicita.
- Campi, menu di scelta, checkbox, date, condizioni e trasformazioni.
- Backup, cestino recuperabile e sincronizzazione tramite cartella, con scelta diretta di iCloud Drive.
- Predefiniti di espansione, parole e maiuscole per i nuovi frammenti; quelli esistenti, duplicati o importati mantengono le proprie regole.
- Import/export JSON e CSV, import TextExpander testuale e import `.atext` parziale (LZ4 e vecchi archivi Apple NSKeyedArchiver).
- Dizionario AppleScript; esempio di sola lettura in `Automazione.applescript`.
- Aggiornamenti firmati, scaricati in background e installati all’uscita o dal comando di riavvio.
- Chiusura dell’ultima finestra: l’app resta nella barra dei menu e scompare dal Dock; Apri libreria la mostra nuovamente.

Le esportazioni `aTextData.json` con gruppi a chiavi numeriche sono riconosciute automaticamente. Le variabili data legacy `【date:full locale:it】` e gli stili full/long/medium/short vengono convertiti. Gli archivi Apple sono letti come dati, senza istanziare le classi archiviate.

Gli elementi `.atext` importati usano l'attivazione manuale. Script, regole o macro non convertibili restano disattivati con avvisi e metadati originali conservati. Nessuna gestione di archivi protetti o rimozione di licenze/protezioni. Nessun codice, asset o archivio dell'app analizzata è incluso nella repository.

## iCloud Drive e nuovi frammenti

In Impostazioni > Sincronizzazione tramite cartella scegli **Usa iCloud Drive**. L’app crea `iCloud Drive/SuperSnippetto` e vi salva il database condiviso della raccolta; conserva una copia locale. L’attivazione mantiene e unisce gli eventuali dati già presenti nella cartella. Per usare la raccolta su altri Mac, scegli la stessa opzione con lo stesso account iCloud. Il trasferimento fra Mac è gestito da iCloud Drive; disattivare la sincronizzazione conserva entrambe le copie. La possibilità è disponibile se iCloud Drive è attivo sul Mac.

In Impostazioni > **Predefiniti dei nuovi frammenti** scegli Appena digitata, Dopo separatore conservandolo/rimuovendolo oppure Solo menu o scorciatoia. Puoi impostare anche confine di parola, distinzione e adattamento delle maiuscole. I predefiniti vengono applicati solo quando premi **Nuovo**: non modificano i frammenti esistenti, duplicati o importati e restano locali al Mac.

## Dati esistenti

Il nome visualizzato e il bundle sono **SuperSnippetto** (`it.local.SuperSnippetto`). Per conservare la libreria già creata prima della rinomina, la cartella dati resta:

```text
~/Library/Application Support/EspansoLocale/library.json
```

Restano compatibili anche gli identificatori interni dei documenti e il file di sincronizzazione `EspansoLocale.sync.json`. Non occorre spostare manualmente i dati. Prima di modificare la libreria, esportane una copia JSON. Tutti i Mac sincronizzati devono usare una versione che conservi alias e metadati (0.3 o successiva).

## Verifiche

```sh
./test.sh
```

661 controlli locali su libreria, modelli, script, automazione, sincronizzazione, decoder LZ4, importazione/conversione aText e policy degli aggiornamenti. I test usano dati sintetici e temporanei. `NSFileCoordinator` richiede l'accesso al servizio macOS e può non funzionare dentro sandbox di esecuzione esterni.

La scorciatoia predefinita della ricerca è ⌃⌥Spazio: cambiala da Impostazioni > Ricerca rapida > Modifica, oppure usa Ripristina. Le combinazioni già assegnate ai frammenti o occupate nel sistema vengono segnalate; la preferenza resta locale al Mac. La ricerca mostra titolo, abbreviazioni e anteprima del testo. Il campo riceve il focus all’apertura: digita, seleziona con ↑/↓ e premi Invio oppure Inserisci. Prima dell’apertura viene conservata la destinazione; l’app riattiva la finestra originale e ripristina campo e selezione prima dell’inserimento. La ricerca usa la registrazione nativa delle scorciatoie e non richiede i permessi per l’espansione.

Build, firma e interfaccia sono verificate sul Mac locale. Dopo aver riabilitato personalmente i permessi, l’utente ha confermato l’inserimento dalla ricerca nel campo originale in TextEdit nella 0.3.4; il relativo percorso resta invariato nella 0.4.0. Il pulsante Inserisci e Invio condividono lo stesso callback. La sincronizzazione non è ancora collaudata fra due Mac fisici con un provider cloud reale.

## Aggiornamenti e release

Dalla 0.4.0 Sparkle controlla il feed della repository ogni 6 ore mentre l’app è aperta, anche con tutte le finestre chiuse. Controlli e download automatici si configurano in Impostazioni > Aggiornamenti. Il menu contiene anche Controlla aggiornamenti e, quando il pacchetto è pronto, Installa aggiornamento e riavvia. Chiudere una finestra non equivale a uscire: per installare all’uscita usa Esci dal menu.

Feed e pacchetti sono firmati Ed25519. L’app richiede il feed firmato e verifica l’archivio prima dell’estrazione. Sono accettati solo pacchetti ZIP delle release di questa repository. La chiave privata di Sparkle resta nel Portachiavi, account `it.local.SuperSnippetto.updates`.

Le release fino alla 0.4.1 usano una firma ad hoc. macOS può richiedere di concedere di nuovo Accessibilità e Monitoraggio input perché la firma cambia a ogni build. Per pubblicare una release con notarizzazione Apple, lo script usa Developer ID Application e mantiene l’identificatore `it.local.SuperSnippetto`. Dopo il passaggio alla prima versione Developer ID bisogna confermare di nuovo i permessi su ogni Mac. Le versioni successive devono usare lo stesso team Apple perché macOS continui a riconoscere l’app.

Per preparare una release, incrementa versione e build in Info.plist ed esegui `./test.sh`. Sul Mac di pubblicazione servono la chiave Sparkle, il certificato Developer ID Application con la sua chiave privata e un profilo di autenticazione per `notarytool` nel Portachiavi. Passa i nomi del certificato e del profilo allo script.

```sh
SUPERSNIPPETTO_SIGN_IDENTITY='Developer ID Application: Nome (TEAMID)' \
SUPERSNIPPETTO_NOTARY_PROFILE='SuperSnippetto' ./make-release.sh
```

Lo script firma app e componenti Sparkle, attende la notarizzazione Apple e allega il ticket all’app prima di creare lo ZIP finale, il checksum e il feed firmato. Dopo aver verificato la build, pubblica ZIP e checksum su GitHub e aggiorna il feed in `main` quando gli allegati sono scaricabili. Conserva una copia sicura della chiave Sparkle per le release future.

L'icona è originale, generata con il tool image_gen integrato; prompt e procedura sono in `Resources/AppIcon.prompt.txt`. La repository contiene sorgenti, test, icona ed esempi originali. Build compilate, dati personali e intermedi di analisi restano esclusi da Git.

Vedi `LEGGIMI.txt` per sintassi e uso, e `Collaudo.txt` per il dettaglio delle verifiche.
