# iPod

En digital iPod for iPhone: lokal musikk fra Filer, klassisk berøringshjul og spillelister.

Se [arbeidsplanen](PLAN.md) for prioriterte leveranser, importfunn og prøveplan.

## Prosjektstatus

SwiftUI-grunnstruktur, berøringshjul, lokal Filer-import, lokal avspilling og Spotify App Remote-integrasjon er opprettet. Spotify-lenker kan lagres i Innstillinger og startes fra iPod-appen. Spotify leverer fortsatt lyden; lenkene lagres ikke som lydfiler. Prosjektet er syntakskontrollert, men er ikke bygget eller prøvd på iOS fordi full Xcode ikke er tilgjengelig i det aktive utviklermiljøet.

## Spotify-oppsett

1. Opprett en app i [Spotify Developer Dashboard](https://developer.spotify.com/dashboard) og registrer redirect-adressen `no.ipod.music://spotify-callback`.
2. Sett appens klient-ID i `SpotifyClientID` i `iPod/Info.plist` i stedet for `SET_SPOTIFY_CLIENT_ID`.
3. Installer Spotify-appen på iPhone, åpne iPod-appen, lim inn en Spotify-lenke til en sang eller spilleliste under Innstillinger, og trykk på lenken for å starte avspilling.

Appen bruker Spotifys iOS-SDK til fjernstyring. Avspilling kan være begrenset av Spotify-kontoen; on-demand avspilling av sanger krever Premium.

## Google-innlogging

Google-innlogging er lagt inn i iOS-appen med Google Sign-In for iOS. OAuth-klienten for bundle-ID-en `no.ipod.music` er satt i `iPod/Info.plist`. Nye brukere kan opprette konto eller logge inn med Google og får tilgang til appfunksjonene. Gjestemodus viser en fast demospilleliste og krever Google-innlogging for resten av funksjonene. Kontoinnstillinger gir utlogging og sletting av appens lokale kontoregistrering.

## App Store-status

Prosjektet er ikke klart for innsending ennå. Før innsending må Google-klient-ID og Spotify-klient-ID settes, appen bygges og prøves på iPhone, og App Store-materiell og personvernerklæring legges til. Apple krever også et tilsvarende personvernvennlig alternativ til Google-innlogging i apper som bruker sosial innlogging; vanlig løsning er «Logg inn med Apple». Publisering krever Xcode og en Apple Developer Program-konto.

## Netlify Google-innlogging

Netlify-siden bruker Google Identity Services og sender ID-tokenet til `netlify/functions/google-auth.mjs`, der Google Auth Library validerer signaturen og mottakeren. Etter verifisering opprettes en egen signert `Secure`, `HttpOnly`, `SameSite=Lax` økt. «Husk meg» varer i 30 dager; uten valget brukes en nettleserøkt. Netlify må ha både `GOOGLE_CLIENT_ID` og en tilfeldig `SESSION_SECRET` satt. Opprett en hemmelighet med `openssl rand -hex 32`, og legg den inn som Netlify-miljøvariabel uten å dele den i kode eller chat.

Webklienten tillater opphavet `https://ipoddd.netlify.app`. Google-prosjektet står i ekstern testmodus, så Google-kontoer må legges til som testbrukere fram til appen publiseres. Første Google-innlogging fungerer som registrering; det finnes ikke en separat passordkonto eller brukerdatabase. Kontoøkta lagrer bare den signerte Google-profilen i nettleserkaka.

## Produktvalg

- Musikk importeres gjennom Filer.
- Ved import velger brukeren mellom å kopiere filen til appen eller å spille den fra valgt plassering.
- Berøringshjulet er hovedbetjeningen.
- Spillelister kan opprettes i appen og importeres fra andre apper.
- Spillelister skal synkroniseres med iCloud. Synkronisering av lydfiler er ikke avgjort.
- Spotify-lenker støttes via Spotifys iOS App Remote SDK; lyden spilles av gjennom Spotify-appen.
- Betalingsmodell er ikke avgjort.
