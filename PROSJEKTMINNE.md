# Prosjektminne – iPod

Sist gjennomgått 29. november 2026. Lokalt prosjektminne basert på prosjektfilene og Git-historikken. Den tidligere samtalen og eventuelle vedlegg som bare fantes der, var ikke tilgjengelige. Opplysninger om kode er statisk gjennomgang, ikke bevis for at alt virker på enhet eller i produksjon. Kontroller status på nytt ved videre arbeid.

## Formål og produktvalg

- En digital iPod for iPhone med klassisk berøringshjul, norsk grensesnitt, lokal musikk fra Filer og spillelister.
- Ved import velges det mellom kopi i appen og avspilling fra opprinnelig plassering.
- Spillelister skal kunne opprettes i appen og importeres fra andre apper. Planen er iCloud-synk av spillelister; synk av lydfiler og betalingsmodell er ikke avgjort.
- Spotify-lenker skal kunne brukes med Spotify-appen som leverandør av lyd. Prosjektet har også en separat nettversjon med retrodesign og en iPod-modus.
- Gjestemodus viser eksempelspor; Google-innlogging gir i utgangspunktet tilgang til øvrige funksjoner.

## Prosjektkart

- `iPod/iPodApp.swift`: SwiftUI-startpunkt. `ContentView.swift`: skjerm, navigasjon, innloggingstilstand, musikk, spillelister, tema og kobling mellom kontrollere. `ClickWheel.swift`: hjul med rotasjonsbevegelse, meny, midtknapp og avspillingsknapper.
- `iPod/MusicLibrary.swift`: import og lagring av bibliotek. `MusicPlaybackController.swift`: lokal avspilling og kø. `PlaylistLibrary.swift`: lokale spillelister. `SpotifyLinkLibrary.swift` og `SpotifyPlaybackController.swift`: lenker og Spotify App Remote. `GoogleAccount.swift`: Google-innlogging og gjest.
- `iPod/Info.plist` og `iPod.xcodeproj/project.pbxproj`: iOS-oppsett. Prosjektet er satt opp for iOS 16+, Swift 5-modus, Spotify iOS SDK fra 5.0.1 og Google Sign-In fra 9.0.0. URL-skjemaer er konfigurert for Google og Spotify. Spotify-klient-ID er fortsatt en plassholder; Google-klient-ID finnes i plist, men faktisk oppsett og innlogging er ikke verifisert her.
- `web/index.html`: hovedside for Netlify, med retro musikkside, Google/gjest, lokal lydavspilling og iPod-modus. `netlify/functions/google-auth.mjs`: backend for Google-verifisering og nettleserøkt. `netlify.toml`, `web/_redirects`, `package.json` og `package-lock.json`: publisering, videresending og Node-avhengigheter.
- `web/walkthrough.html`: separat klikkbar gjennomgang med ekte Google-endepunkt, men simulert musikk og handlinger. `web/login-preview.html`: separat Google-innloggingsprøve. `web/spotify-demo.html`: innebygd, sandboxet visualiseringsdemo av Spotify-flyt, ikke reell avspilling. `local-preview.html`: separat lokal prototype med hjul, lydfiler og spillelister; importvalgene er simulert i nettleseren.
- `.github/workflows/ios-build.yml`: GitHub Actions på `main` og manuell kjøring, løser Swift-pakker og bygger iOS-simulator uten signering. Resultatet fra siste kjøring er ikke kontrollert. `README.md` inneholder oppsett; `PLAN.md` inneholder opprinnelig arbeidsplan og eldre testnotater.
- `.netlify/state.json` knytter lokal mappe til et Netlify-nettsted. `.netlify/netlify.toml` inneholder en maskinspesifikk, eldre macOS-sti og bør ikke brukes som bevis på gjeldende deployoppsett. `.DS_Store`-filene er macOS-metadata. `.gitignore` ignorerer `node_modules/` og `.netlify/`, men allerede sporede filer forblir sporet.

## iOS: implementasjon og begrensninger

- Biblioteket importerer én lydfil om gangen via Filer. Kopier lagres under appens Documents/Music med UUID-filnavn; alternativet lagrer et bokmerke til originalen. Bibliotekreferansene lagres i `UserDefaults`. Filnavnet brukes som tittel; full musikkmetadata hentes ikke. Tilgang til eksterne filer, foreldede bokmerker og flyttede filer trenger faktisk enhetstest.
- Lokal avspilling bruker `AVAudioPlayer` med start, pause, søking og manuell forrige/neste i køen. Når et spor er ferdig, stopper spilleren; den starter ikke neste spor automatisk. Bakgrunnslyd, lydsesjon, låseskjermstyring og iCloud/CloudKit er ikke implementert i kildekoden som er gjennomgått.
- Spillelister lagres lokalt i `UserDefaults`. Opprettelse og valg av spor for å legge til/fjerne finnes. Kode for sletting av liste finnes i bibliotekklassen, men noen brukerknapp for den er ikke funnet. Valg av liste åpner sporvelger; det er ikke funnet en full avspillingsflyt for selve listen. M3U/M3U8-import er ikke funnet.
- Hjulet støtter menyvalg, søking i spor og avspillingsknapper. Tema lagres lokalt; åtte farger finnes. Hvordan hjulet føles, tilgjengelighet og håndtering av små skjermflater må prøves på enhet.
- Spotify støtter lagrede lenker til sanger og spillelister, innlogging via Spotify-appen, avspillingskommandoer, posisjon, omslag og metadata. Integrasjonen er ufullstendig konfigurert og må testes på iPhone med korrekt klient-ID, registrert redirect og Spotify installert. Kontrolleren setter `statusMessage`, men denne teksten vises ikke tydelig i skjermkoden; feilsituasjoner bør undersøkes i praksis.
- Google-innlogging bruker Google Sign-In SDK og forsøker å gjenopprette forrige innlogging. «Slett konto» kaller Google `disconnect`; lokal musikk og spillelister slettes ikke av denne metoden. Ingen separat backend-kontodatabase er funnet for iOS.
- Gjestebegrensningen tegnes i skjerminnholdet, men hjulhandlingene `selectCurrentItem` og enkelte avspillingsknapper har ikke tilsvarende eksplisitt gjestesjekk. Koden tyder på at enkelte funksjoner kan nås via hjulet selv om skjermen viser lås; dette må reproduseres og eventuelt rettes.

## Nettversjon og innlogging

- Hovedsiden har Google-innlogging og gjest, to visningsmoduser, import av flere lokale lydfiler, avspilling, søking, manuelle sporbytter, automatisk neste spor, shuffle, gjenta og enkel spillelistehåndtering. Gjestespor er bare titler, ikke medfølgende lyd.
- Spor, filobjekter, spillelister, shuffle og gjenta ligger i sidens minne og forsvinner ved omlasting. Tema og Spotify-lenker lagres i `localStorage`. Spotify-lenker åpnes i Spotify; nettsiden har ikke iOS-appens Spotify App Remote-integrasjon. Tilstand er ikke en synkronisert brukerkonto eller et skybibliotek.
- Innloggingsfanene «opprett konto» og «logg inn» bruker samme Google-innlogging. Backend validerer Googles ID-token med `google-auth-library`, sjekker mottaker og verifisert e-post og utsteder en HMAC-signert informasjonskapsel med `HttpOnly`, `Secure` og `SameSite=Lax`. «Husk meg» gir 30 dager; ellers er kapselen en nettleserøkt med 12 timers intern utløpstid. Ingen separat passordkonto eller brukerdatabase er funnet.
- Netlify trenger `GOOGLE_CLIENT_ID` og `SESSION_SECRET`; `APP_ORIGIN` kan overstyre standardopphavet `https://ipoddd.netlify.app`. POST krever samsvarende Origin. Ikke legg hemmeligheter i kode, chat eller dette minnet. README beskriver Google-prosjektet som ekstern testmodus, men gjeldende innstillinger er ikke kontrollert.
- `web/_redirects` sender både `/walkthrough` og `/walkthrough.html` til `/`; selve walkthrough-filen finnes likevel i repoet. Sjekk ønsket ruting før lenker til den endres.
- Hovedsiden bruker et eksternt Pexels-bilde og eksterne skrifter. Demonstrasjonsfiler og hovedside har separat kode og er ikke automatisk synkronisert.

## Dokumentasjon og videre arbeid

`PLAN.md` er delvis foreldet: den sier at spor i spillelister og manuell køstyring gjenstår, men koden har nå grunnleggende tillegg/fjerning og manuelle sporbytter. README sier både at Google-klient-ID er satt og at den må settes før innsending; plist inneholder en ID, men dens gyldighet er ikke kontrollert. Ikke anta at et oppgitt App Store- eller leverandørkrav fortsatt gjelder uten ny verifisering.

Mulige neste oppgaver avhenger av brukerens prioritering: bekrefte faktisk bygg i Actions/Xcode, teste på iPhone, kontrollere gjestebegrensning og Spotify-feilmeldinger, fullføre spillelisteavspilling og import, vurdere automatisk neste spor, bakgrunnslyd og låseskjerm, og implementere iCloud-synk. Før eventuell distribusjon trengs separat gjennomgang av appoppsett, personvern og gjeldende publiseringskrav.

## Gjennomgang og verifisering

- Gjennomgått prosjektets kildekode, HTML-prototyper, oppsett, dokumentasjon, avhengighetsmanifest og filliste. Store genererte visualiseringsdeler og låsefil er vurdert som henholdsvis demo/støttekode og avhengighetslås, ikke manuelt kontrollert linje for linje.
- `node --check netlify/functions/google-auth.mjs` passerte 29. november 2026. Dette er kun en syntakksjekk; autentisering og brukerflyt er ikke funksjonstestet i denne gjennomgangen.
- Denne Windows-maskinen hadde `node`, men verken `xcodebuild` eller `swift` tilgjengelig ved sjekk. Ingen iOS-bygg, simulator, enhetstest, nettlesertest eller kontroll av live deploy ble utført.
- Siste commit ved gjennomgangen var `134fb9c` («Polish iPod mode controls»), etter `8fafccc` («Add retro music homepage with iPod mode»). Prosjektminnet er en ny, usporet lokal fil. Ingen appkode ble endret i denne gjennomgangen.
