# iPod

En digital iPod for iPhone: lokal musikk fra Filer, klassisk berøringshjul og spillelister.

Se [arbeidsplanen](PLAN.md) for prioriterte leveranser, importfunn og prøveplan.

## Prosjektstatus

SwiftUI-grunnstruktur, berøringshjul, lokal Filer-import, lokal avspilling og Spotify App Remote-integrasjon er opprettet. En egen Spotify-importerside med PKCE/Web API og spilleliste-/sangvisning er lagt inn på `codex/spotify-importer`. Spotify-klient-ID er fortsatt en plassholder; prosjektet er ikke bygget eller prøvd på iOS fordi full Xcode ikke er tilgjengelig i det aktive utviklermiljøet.

## Spotify-importer

Spotify har en egen inngang i iPod-menyen. Brukeren kan logge inn, bla i spillelistene sine, åpne en spilleliste, velge en sang eller lime inn en Spotify-lenke. Importeren henter bare spilleliste- og sanginformasjon fra Web API; Spotify-appen står for all Spotify-lyd. Spotify-lyd lastes ikke ned eller lagres som MP3.

For oppsett opprettes en app i [Spotify Developer Dashboard](https://developer.spotify.com/dashboard). Registrer redirect-adressen `no.ipod.music://spotify-callback`, og sett klient-ID-en i `SpotifyClientID` i `iPod/Info.plist` i stedet for `SET_SPOTIFY_CLIENT_ID`. Appen bruker Authorization Code med PKCE for Web API-innlogging og ber bare om de nødvendige lesetillatelsene `playlist-read-private` og `playlist-read-collaborative`; klienthemmelighet skal ikke legges i appen. Innlogging åpnes i et sikkert autentiseringsvindu og returnerer til iPod. Første avspilling kan åpne Spotify-appen for godkjenning.

Spotify Development Mode krever at eieren av utviklerappen har aktiv Premium, og tillater opptil fem brukere som må legges til i appens tillatelsesliste. On-demand avspilling gjennom App Remote krever Premium. Spotify-appen må være installert på iPhone.

Spotify og lokal musikk er separate kilder i appen. Ved bytte mellom dem stoppes den andre spillerens avspilling. Spotify krever korrekt merking og lenke tilbake til Spotify-innhold. Før distribusjon må Spotify skriftlig avklare om det er tillatt at samme iPod-app har en separat lokal musikkspiller og Spotify App Remote-integrasjon; utviklerpolicyen begrenser integrasjon med andre tjenesters innhold og blanding av lyd. Privat familiebruk opphever ikke vilkårene.

## Google-innlogging

Google-innlogging er lagt inn i iOS-appen med Google Sign-In for iOS. OAuth-klienten for bundle-ID-en `no.ipod.music` er satt i `iPod/Info.plist`. Nye brukere kan opprette konto eller logge inn med Google og får tilgang til appfunksjonene. Gjestemodus viser en fast demospilleliste og krever Google-innlogging for resten av funksjonene. Kontoinnstillinger gir utlogging og sletting av appens lokale kontoregistrering.

## App Store-status

Prosjektet er ikke klart for innsending ennå. Før innsending må Google-klient-ID og Spotify-klient-ID settes, appen bygges og prøves på iPhone, og App Store-materiell og personvernerklæring legges til. Apple krever også et tilsvarende personvernvennlig alternativ til Google-innlogging i apper som bruker sosial innlogging; vanlig løsning er «Logg inn med Apple». Publisering krever Xcode og en Apple Developer Program-konto.

## Netlify Google-innlogging

Netlify-siden bruker Google Identity Services og sender ID-tokenet til `netlify/functions/google-auth.mjs`, der Google Auth Library validerer signaturen og mottakeren. Etter verifisering opprettes en egen signert `Secure`, `HttpOnly`, `SameSite=Lax` økt. «Husk meg» varer i 30 dager; uten valget brukes en nettleserøkt. Netlify må ha både `GOOGLE_CLIENT_ID` og en tilfeldig `SESSION_SECRET` satt. Opprett en hemmelighet med `openssl rand -hex 32`, og legg den inn som Netlify-miljøvariabel uten å dele den i kode eller chat.

Webklienten tillater hovedopphavet `https://fillip.site`; sett Netlify-miljøvariabelen `APP_ORIGIN` til denne adressen. Konfigurer `www.fillip.site` som et domenealias som videresendes til hoveddomenet. I Google Cloud Console må den samme OAuth-klienten av typen Web ha både `https://fillip.site` og `https://www.fillip.site` som autoriserte JavaScript-opphav. Google-prosjektet står i ekstern testmodus, så Google-kontoer må legges til som testbrukere fram til appen publiseres. Første Google-innlogging fungerer som registrering; det finnes ikke en separat passordkonto eller brukerdatabase. Kontoøkta lagrer bare den signerte Google-profilen i nettleserkaka.

## Produktvalg

- Musikk importeres gjennom Filer.
- Ved import velger brukeren mellom å kopiere filen til appen eller å spille den fra valgt plassering.
- Berøringshjulet er hovedbetjeningen.
- Spillelister kan opprettes i appen og importeres fra andre apper.
- Spillelister skal synkroniseres med iCloud. Synkronisering av lydfiler er ikke avgjort.
- Spotify-lenker støttes via Spotifys iOS App Remote SDK; lyden spilles av gjennom Spotify-appen.
- Betalingsmodell er ikke avgjort.
