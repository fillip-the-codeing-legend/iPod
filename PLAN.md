# iPod – arbeidsplan

## Status

Prosjektet hadde opprinnelig ingen appkode eller `AGENTS.md`. Nå finnes et SwiftUI-utkast og `iPod.xcodeproj`. Produktretningen er en iPhone-musikkspiller med berøringshjul, lokal musikkimport og spillelister.

## Prioritert oppgaveliste

Hver leveranse skal være liten nok til å gjennomgås og prøves separat. Oppdater status her når en leveranse er ferdig.

1. **Kartlegg import og tekniske rammer** — gjort. Dokumentasjon, utviklingsmiljø og prøveplan er beskrevet nedenfor.
2. **Opprett iOS-grunnstruktur** — første utkast implementert: SwiftUI-app, iOS-prosjekt, enkel meny og skjerm for tomt bibliotek. Venter på Xcode for å bekrefte faktisk iOS-bygg og simulator.
3. **Bygg berøringshjulet** — første versjon implementert med vinkelbasert sveipvalg, senterknapp, MENU, forrige/neste og spill/pause. Sveip flytter markering i meny eller sporlisten. Trenger praktisk prøve på iPhone for å justere bevegelsesfølelse og tilgjengelighet.
4. **Importer én lydfil** — første versjon implementert: Filer-velger for lyd, valgt lagringsmåte per fil, bibliotekliste og feilmelding ved importfeil. iOS-prøving gjenstår.
5. **Lagre importvalg** — første versjon implementert: kopier til Documents/Music eller lagre bokmerke til ekstern fil. Robust test av bokmerke og varig tilgang gjenstår på iOS.
6. **Bygg bibliotek og avspillingskø** — første avspillingsleveranse implementert: velg spor, spill/pause, framdrift og «Spilles nå». Kø, forrige/neste, metadata og iOS-prøving gjenstår.
7. **Lag og importer spillelister** — lokal opprettelse og lagring implementert. Legg til visning/redigering, M3U/M3U8-import og prøv begrensningene ved eksterne filbaner.
8. **Bakgrunnslyd og låseskjerm** — lydsesjon, bakgrunnsavspilling og Now Playing-/fjernkontroller.
9. **iCloud-synk for spillelister** — velg CloudKit-oppsett og synkroniser spillelistedata; hold synk av selve lydfilene utenfor til behovet er avklart.
10. **Spotify-importer og fjernstyring** — første kodeversjon på egen branch. Egen Spotify-inngang, PKCE/Web API, spilleliste-/sangvisning, lenkeimport, App Remote-avspilling og Spilles nå-kontroller er implementert. Bygg og iPhone-prøve gjenstår.
11. **Klargjør distribusjon** — enhetstesting, TestFlight-oppsett og senere App Store-materiell. Betalingsmodell avgjøres før eventuell betalingsimplementering.

## Funn fra oppgave 1: import og utviklingsmiljø

- SwiftUI `fileImporter` åpner systemets filvelger og returnerer URL-er. Apple krever at appen bruker `startAccessingSecurityScopedResource()` under arbeid med en valgt ekstern fil og avslutter tilgangen med `stopAccessingSecurityScopedResource()`.
- `UniformTypeIdentifiers` har typer for MP3, AIFF, WAV, MPEG-4-lyd og M3U/M3U8. M3U8 er en tekstbasert spilleliste; filtypen er ikke i seg selv bevis på at alle oppførte spor er tilgjengelige.
- AudioToolbox lister støtte for blant annet MP3, M4A, AAC, AIFF, WAV og FLAC på filtypenivå. Reell avspilling må likevel prøves med aktuelle iOS-API-er og representativt innhold; kodek, beskyttelse og leverandør kan påvirke resultatet.
- Kopieringsvalget kan materialiseres som en kopi i appens Documents-område mens security-scoped tilgang er aktiv. For «spill fra valgt plassering» må appen beholde en varig tilgangsmekanisme og håndtere at filen senere flyttes eller fjernes; en midlertidig URL alene er ikke nok.
- Ingen Spotify-integrasjon er nødvendig for første MVP-leveranser.
- Lokalt miljø: Swift 6.3.1 er tilgjengelig, men `xcodebuild` og `simctl` er ikke tilgjengelige fordi full Xcode ikke er installert. iOS-kompilering, simulator og fysisk enhet kan derfor ikke verifiseres her nå.

### Praktisk prøveplan

1. Når full Xcode er tilgjengelig, opprett et minimalt SwiftUI-prosjekt og prøv en enkelt MP3-, M4A-, WAV- og FLAC-fil fra Filer.
2. Prøv begge importvalg, start avspilling, omstart av appen og tilgang etter at kilden er flyttet/slettet.
3. Importer en enkel M3U8-fil med relative stier, manglende spor og UTF-8-titler; rapporter hvilke oppføringer som kan kobles til biblioteket.

## Nåværende leveranse og neste steg

Første SwiftUI-skjelett finnes i `iPod/` og `iPod.xcodeproj/`. Swift-kildefilene er kontrollert med `swiftc -parse`, og Info.plist/prosjektfilen med `plutil -lint`. Dette verifiserer syntaks og plist-format, ikke at Xcode kan bygge eller starte appen.

Importleveransen legger lydfiler i biblioteket og lagrer valget mellom kopi og ekstern bokmerketilgang. AVAudioPlayer-kontrolleren kan starte, pause, søke og bla mellom spor i bibliotekskøen; hjulet styrer disse handlingene. Lokale spillelister kan opprettes og lagres. Neste steg: legge til spor i spillelister, importere M3U/M3U8, bakgrunnslyd og låseskjermkontroller. Når Xcode er tilgjengelig, bygg og prøv appen i simulator/enhet.

Spotify App Remote er lagt til gjennom Swift Package Manager. Innstillinger godtar Spotify-sang- og spillelistenker, lagrer dem lokalt og starter avspilling i Spotify-appen. Nå-spilles-visningen speiler spor, artist, albumgrafikk, posisjon og pause-/sporbyttekommandoer. Før iOS-prøving må en Spotify-klient-ID legges inn i `iPod/Info.plist`, redirect-adressen registreres i Spotify Developer Dashboard, og appen bygges på en iPhone med Spotify installert.

### Underoppgaver Spotify-importer

- [x] Opprett `codex/spotify-importer` uten å endre brukerens Netlify-endring.
- [x] Implementer PKCE-innlogging med nødvendige lesetillatelser `playlist-read-private` og `playlist-read-collaborative`, tokenfornyelse og Keychain-lagring av refresh token.
- [x] Hent brukerens spillelister og innhold med paginering; vis tomme/utilgjengelige elementer, tilgangsfeil, ratebegrensning og egen melding for brukt opp utviklerkvote.
- [x] Lag egen Spotify-inngang med lenkeimport, spillelistevisning, sangvalg og Spotify-kildeattribusjon.
- [x] Send valg til Spotify App Remote og stopp den andre lydkilden ved kildeskifte.
- [ ] Sett Spotify-klient-ID og Development Mode-tilgangsliste; kontroller appens Premium-/testkonto-oppsett.
- [ ] Bygg og prøv på fysisk iPhone med Spotify installert: OAuth, spillelister, direkte lenke, sangvalg, avspilling og kontroller.
- [ ] Prøv avslag/utløpt innlogging, manglende tilgang, tom/utilgjengelig liste, manglende Spotify-app/nett, og API 429.
- [ ] Få skriftlig avklaring fra Spotify om separat lokal avspilling i samme app før distribusjon.
