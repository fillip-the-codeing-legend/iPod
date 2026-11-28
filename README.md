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

Google-innlogging er lagt inn i iOS-appen med Google Sign-In for iOS. OAuth-klienten for bundle-ID-en `no.ipod.music` er satt i `iPod/Info.plist`. Åpne prosjektet i Xcode og la Swift Package Manager hente Google Sign-In-pakken.

Ved første innlogging ber appen om invitasjonskoden `9187`; senere innlogginger med samme Google-konto går rett inn. Koden ligger i appen, så den er bare en enkel invitasjonsport og beskytter ikke kontoer mot misbruk. Kontoinnstillinger gir utlogging og sletting av appens lokale kontoregistrering.

## App Store-status

Prosjektet er ikke klart for innsending ennå. Før innsending må Google-klient-ID og Spotify-klient-ID settes, appen bygges og prøves på iPhone, og App Store-materiell og personvernerklæring legges til. Apple krever også et tilsvarende personvernvennlig alternativ til Google-innlogging i apper som bruker sosial innlogging; vanlig løsning er «Logg inn med Apple». Publisering krever Xcode og en Apple Developer Program-konto.

## Netlify Google-innlogging

Netlify-siden `/login-preview.html` bruker Google Identity Services og sender ID-tokenet til `netlify/functions/google-auth.mjs`, der Google Auth Library validerer signaturen og mottakeren. Den verifiserte Google ID-tokenen lagres i en `Secure`, `HttpOnly`, `SameSite=Lax` cookie fram til tokenet utløper. Netlify-miljøvariabelen `GOOGLE_CLIENT_ID` er satt for webklienten.

Webklienten tillater opphavet `https://ipoddd.netlify.app`. Google-prosjektet står i ekstern testmodus, så Google-kontoer må legges til som testbrukere fram til appen publiseres. Denne Netlify-påloggingen gir Google-identitet og en nettlesersesjon; den lagrer ikke en separat brukerdatabase.

## Produktvalg

- Musikk importeres gjennom Filer.
- Ved import velger brukeren mellom å kopiere filen til appen eller å spille den fra valgt plassering.
- Berøringshjulet er hovedbetjeningen.
- Spillelister kan opprettes i appen og importeres fra andre apper.
- Spillelister skal synkroniseres med iCloud. Synkronisering av lydfiler er ikke avgjort.
- Spotify-lenker støttes via Spotifys iOS App Remote SDK; lyden spilles av gjennom Spotify-appen.
- Betalingsmodell er ikke avgjort.
