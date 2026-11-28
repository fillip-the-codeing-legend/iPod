# iPod

En digital iPod for iPhone: lokal musikk fra Filer, klassisk berøringshjul og spillelister.

Se [arbeidsplanen](PLAN.md) for prioriterte leveranser, importfunn og prøveplan.

## Prosjektstatus

SwiftUI-grunnstruktur, berøringshjul, lokal Filer-import, lokal avspilling og Spotify App Remote-integrasjon er opprettet. Spotify-lenker kan lagres i Innstillinger og startes fra iPod-appen. Spotify leverer fortsatt lyden; lenkene lagres ikke som lydfiler. Prosjektet er syntakskontrollert, men er ikke bygget eller prøvd på iOS fordi full Xcode ikke er tilgjengelig i det aktive utviklermiljøet.

## Spotify-oppsett

1. Opprett en app i [Spotify Developer Dashboard](https://developer.spotify.com/dashboard) og registrer redirect-adressen `no.karlip.ipod://spotify-callback`.
2. Sett appens klient-ID i `SpotifyClientID` i `iPod/Info.plist` i stedet for `SET_SPOTIFY_CLIENT_ID`.
3. Installer Spotify-appen på iPhone, åpne iPod-appen, lim inn en Spotify-lenke til en sang eller spilleliste under Innstillinger, og trykk på lenken for å starte avspilling.

Appen bruker Spotifys iOS-SDK til fjernstyring. Avspilling kan være begrenset av Spotify-kontoen; on-demand avspilling av sanger krever Premium.

## Produktvalg

- Musikk importeres gjennom Filer.
- Ved import velger brukeren mellom å kopiere filen til appen eller å spille den fra valgt plassering.
- Berøringshjulet er hovedbetjeningen.
- Spillelister kan opprettes i appen og importeres fra andre apper.
- Spillelister skal synkroniseres med iCloud. Synkronisering av lydfiler er ikke avgjort.
- Spotify-lenker støttes via Spotifys iOS App Remote SDK; lyden spilles av gjennom Spotify-appen.
- Betalingsmodell er ikke avgjort.
