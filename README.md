# iPod

En digital iPod for iPhone: lokal musikk fra Filer, klassisk berøringshjul og spillelister.

Se [arbeidsplanen](PLAN.md) for prioriterte leveranser, importfunn og prøveplan.

## Prosjektstatus

SwiftUI-grunnstruktur, enkel meny, berøringshjul, Filer-import med valg av lagring og enkel avspilling er opprettet. Mappen har ikke `AGENTS.md`. Utviklingsmiljøet har Swift, men ikke full Xcode eller iOS Simulator. Kilde- og prosjektfiler er kontrollert syntaktisk, men appen er ikke bygget eller kjørt på iOS ennå.

## Produktvalg

- Musikk importeres gjennom Filer.
- Ved import velger brukeren mellom å kopiere filen til appen eller å spille den fra valgt plassering.
- Berøringshjulet er hovedbetjeningen.
- Spillelister kan opprettes i appen og importeres fra andre apper.
- Spillelister skal synkroniseres med iCloud. Synkronisering av lydfiler er ikke avgjort.
- Spotify undersøkes separat og er ikke et krav for første versjon.
- Betalingsmodell er ikke avgjort.
