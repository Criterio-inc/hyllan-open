# Hyllan

Appstartare i menyraden. Tryck ⌃Mellanslag så kommer apparna upp mitt på
skärmen, en spalt per mapp i `~/Dockmappar`. Skriv några bokstäver eller gå med
piltangenterna, och tryck Retur. Eller för musen till den gröna droppen vid
skärmens högerkant och klicka på appen, om du har slagit på fliken där.

Det som läggs till eller tas bort i mapparna syns nästa gång panelen öppnas.

## Mönstret på skrivbordet

Hyllan ligger också på skrivbordet, på alla skärmar, som ett mönster av cirklar.
Till vänster finns tio valda appar, från början de första i din Dock. Till höger ligger mapparna i Dockmappar, Gömman
(släpp filer där) och Skrivbordet, som öppnar mappen i Finder. Överst står dagen,
nästa möte och hur mycket som är kvar av Claude, Codex och batteriet.

⌃Mellanslag tar fram samma vy ovanpå fönstren. Skriv för att söka, gå med
piltangenterna, byt mapp med Tabb och öppna med Retur. Högerklicka på en av de tio
apparna för att byta, flytta eller ta bort den.

Klicka på det gröna mellan cirklarna så åker alla fönster åt sidan och hela mönstret
syns, som när man klickar på bakgrundsbilden i macOS. Klicka igen så kommer de
tillbaka. `Hyllan --skrivbordet` gör samma sak från Terminal.

Vyn täcker bakgrundsbilden och ikonerna på skrivbordet men ändrar dem inte. Slå av
den med menyvalet Mönstret på skrivbordet, så visar ⌃Mellanslag spalterna som förut.

Siffrorna för Claude och Codex kommer från tjänsternas egna program, som Hyllan frågar
en gång i kvarten: Claude Code (`claude -p /usage`) och Codex (`codex app-server`, som
också följer med ChatGPT-appen). Programmen sköter inloggningen och hämtar siffran över
nätet, och frågan kostar inget av abonnemanget. Hyllan själv gör inga nätanrop och ser
inga lösenord eller nycklar. Saknas ett program visas ingen ring för den tjänsten. Är
siffran äldre än 45 minuter står det hur gammal den är. `Hyllan --abonnemang` skriver
ut siffrorna i Terminal.

Koden: `Skrivbord.swift` (fönstren), `Monstervy.swift` (vyn), `Cirkelvy.swift`
(cirklarna), `Kallor.swift` (innehållet), `Abonnemang.swift` (Claude och Codex), `Fonstren.swift` (klicket på det gröna), och rutnätet i `Karna/Monster.swift`.
`Hyllan --prov ut.png --monster 1512x982` ritar en provbild.

## Bygga

```bash
scripts/bygg.sh               # bygg och signera med Developer ID
scripts/bygg.sh --installera  # dessutom installera i /Applications och starta
scripts/release.sh            # notariserad skivavbild på skrivbordet
cd Karna && swift test        # logiken: sökning, ordning, piltangenter
```

`Hyllan --prov ut.png` ritar panelen till en bild utan att visa den. Med
`--ljust` eller `--morkt` väljs läget, `--sok text` fyller i sökfältet och
`--tangenter kl,ner,hoger,esc` trycker tangenter samma väg som på riktigt.
`Hyllan --visa` ber den Hyllan som redan är igång att visa panelen.

## Panelen

| Tangent | Gör |
|---|---|
| ⌃Mellanslag | Visa eller stäng |
| Bokstäver | Sök |
| ↑ ↓ | Upp och ned, vidare in i nästa spalt |
| ← → | Byt spalt |
| Tabb, ⇧Tabb | Överst i nästa eller förra spalten |
| Retur eller klick | Öppna |
| ⌘Retur eller ⌘-klick | Visa i Finder |
| Esc | Rensa sökningen, annars stäng |
| ⌘Backsteg | Rensa sökningen |

Sökningen bryr sig inte om prickar eller stora bokstäver. Den träffar början av
namnet först, sedan början av ett ord, sedan mitt i ett ord. Initialer går
också: `pc` ger Photo Converter. Bästa träffen är vald, så det räcker
oftast med två bokstäver och Retur.

Panelen stängs när man klickar utanför den eller byter app.

## Mapparna

Varje mapp i `~/Dockmappar` blir en spalt. I mapparna ligger alias till apparna.
Lägg till en app med Lägg till app … i menyn: välj en eller flera appar och
vilken mapp de ska till. Det går också att dra en app till mappen med ⌥⌘
nedtryckt. Släng aliaset för att ta bort den. Appen själv rörs inte.

Spalterna står i den ordning som inställningen `gruppordning` anger. Saknas den
följer de mapparna i dockan, om de ligger där. Mappar som inte nämns kommer
sist, i bokstavsordning. Mapparna behöver inte ligga i dockan.

Två saker går att ställa in från Terminal:

```bash
defaults write se.critero.hyllan mapp ~/EnAnnanMapp
defaults write se.critero.hyllan gruppordning -array "Arbete" "Spel"
```

## Fliken vid skärmkanten

Fliken är av från början och slås på i menyn under Flik vid skärmkanten.

En halv droppe i grönt glas på högerkanten, strax under Gömmans orange. När
musen kommer dit glider droppen ut ur kanten och blir en hel kula, ljuset
sveper över glaset, och efter en halv sekund glider panelen fram vid kanten.
Går musen vidare innan dess glider kulan bara tillbaka. Ett klick på droppen
öppnar direkt. Panelen går undan igen när musen lämnar den. Den tar inte
tangentbordet när den kommer den vägen, så det man skriver hamnar kvar i appen
man jobbar i. Klicka i panelen för att söka.

Fliken sitter på skärmen med menyraden. Under Flik vid skärmkanten i menyn går
den att flytta till vänsterkanten (då mitt på) eller ta bort.

Droppen finns i `App/Droppe.swift`: genomskinlig i mitten, färgen samlad mot
kanten, ett vitt blänk upptill och ljus som samlas nedtill. Under den ligger
systemets klara glas (macOS 26 och senare), som bryter det som finns bakom.
Rörelsen sköts av `Droppflik` i samma fil. Kulan flyttas bild för bild efter en
fjäderkurva, och tiderna står som konstanter överst i klassen. Gömman har samma
fil och samma mått, så att de två ser ut och rör sig som ett par.

## Menyraden

Visa Hyllan, Öppna Dockmappar, Lägg till app …, Byt kortkommando …, Flik vid
skärmkanten, Starta vid inloggning (Hyllan frågar vid första starten), Om Hyllan och
Avsluta Hyllan.

Från Terminal gör `Hyllan --lagg-till <app> --grupp <mapp>` samma sak utan
ruta, och `Hyllan --lagg-till` öppnar rutan.

Kortkommandot måste ha ⌘, ⌃ eller ⌥. ⌥Mellanslag är upptaget av ChatGPT och
⌘Mellanslag av Spotlight, därför ⌃Mellanslag.

## Uppbyggnad

- `Karna/` är logiken utan gränssnitt: namn, sökning, uppställning i spalter och
  piltangenternas väg. Den har egna tester.
- `App/` är AppKit: menyraden, kortkommandot (Carbon, kräver ingen behörighet),
  panelen och det som läser mapparna.
- `grafik/rita-appikon.py` ritar ikonen (Tegel-familjen). `App/Hyllan.icns` görs
  ur den med ikonfamiljens skript.

## Öppen källkod

Det här är den öppna kopian av [Hyllan](https://appar.critero.se/hyllan/). Koden får du använda, ändra och dela enligt MIT-licensen i `LICENSE`. Typsnittet Space Grotesk har en egen licens, som ligger i `App/Typsnitt/OFL-SpaceGrotesk.txt`. Gör du en egen version, ge den ett eget namn och en egen ikon så att ingen blandar ihop den med originalet.

För att bygga själv behöver du Xcode och [XcodeGen](https://github.com/yonaskolb/XcodeGen), och för en signerad app ett eget Developer ID. Signeringen och notariseringen i `scripts/` är skrivna för vårt eget certifikat och behöver bytas mot ditt.

Repot uppdateras när en ny version släpps. Hittar du ett fel kan du öppna ett ärende här eller mejla kontakt@criteroconsulting.se.
