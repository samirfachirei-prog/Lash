# Dagwinst: plan voor volledig automatische data

**Doel:** de uitbater stelt één keer iets in (of wij doen het voor hem). Daarna komt elke ochtend vanzelf een WhatsApp-bericht met de echte winst van gisteren, zonder dat iemand iets uploadt, invult of aanklikt.

Legende: ✅ zeker, 🔎 te verifiëren in fase 0 (ik heb dit niet gecontroleerd, check het voor je erop bouwt).

---

## 1. Principes

1. **Zero-touch na setup.** Elke stap die dagelijks een mens vraagt, is een bug. Een foto sturen van een Z-ticket is dus alleen een noodoplossing.
2. **Wij koppelen, de uitbater beslist niets technisch.** Setup is ons werk (white-glove). Self-serve komt pas later.
3. **Universeel via een laddersysteem.** Niet elke kassa heeft een API, maar bijna elke kassa kan een rapport mailen. We bouwen meerdere aansluitroutes naar dezelfde datastructuur.
4. **Eerlijke cijfers.** Elk getal krijgt een betrouwbaarheid (gemeten, geschat, ontbreekt). Eén fout cijfer dat niemand opmerkt vernietigt het vertrouwen in alle andere.
5. **Alleen totalen opslaan.** Geen namen van personeel, geen klantgegevens, geen losse bonnen. Dat beperkt privacy- en beveiligingsrisico.
6. **Falen is zichtbaar.** Als een bron niet binnenkomt, meldt het systeem dat zelf, in plaats van een verkeerd cijfer te tonen.

---

## 2. Welke data we nodig hebben

Eén canoniek record per **zaak per bedrijfsdag**:

| Veld | Bron | Frequentie | Nauwkeurigheid |
|---|---|---|---|
| Omzet per btw-tarief (6/12/21%) | Kassa | Dagelijks | Gemeten |
| Omzet per betaalmethode (cash, kaart, Payconiq, bon) | Kassa | Dagelijks | Gemeten |
| Aantal couverts / bonnen | Kassa | Dagelijks | Gemeten |
| Kassa afgesloten (ja/nee, tijdstip) | Kassa | Dagelijks | Gemeten |
| Gewerkte of geplande uren en loonkost | Planningstool | Dagelijks | Geschat, later gecorrigeerd |
| Echte loonkost | Sociaal secretariaat of boekhouding | Maandelijks | Gemeten |
| Inkoop (factuurlijnen, leverancier, datum) | Facturen | Doorlopend | Gemeten, maar onregelmatig |
| Betalingen aan leveranciers, uitbetaling kaartbetalingen | Bank | Dagelijks | Gemeten |
| Vaste kosten (huur, lening, energie, verzekering) | Eenmalige setup + bank | Maandelijks | Gemeten |
| Voorraadwaarde | Telling (optioneel) | Wekelijks of maandelijks | Gemeten |

---

## 3. Aansluitroutes per bron (de ladder)

Per bron proberen we van boven naar beneden. De eerste route die werkt wint.

### 3.1 Kassa (omzet)

| Route | Hoe | Handwerk | Wanneer |
|---|---|---|---|
| **A. Directe API-koppeling** | Uitbater geeft eenmalig toestemming (OAuth) | Nul | Lightspeed, Square, Zettle/SumUp 🔎 |
| **B. Geplande rapportmail** | Kassa mailt dagelijks het dag- of Z-rapport (CSV of PDF) naar een vast adres, bv. `zaak-x@in.dagwinst.be` | Nul na setup | Vrijwel elke kassa kan dit 🔎 |
| **C. Export naar cloudmap of SFTP** | Kassa schrijft een bestand weg dat wij ophalen | Nul na setup | Oudere of lokale kassa's |
| **D. Lokale agent** | Klein programma op de kassa-pc dat de export doorstuurt | Nul na installatie | Laatste redmiddel, onderhoud is zwaar |
| **E. Foto van het Z-ticket via WhatsApp** | AI leest het ticket | Eén foto per dag | Noodoplossing, breekt het zero-touch doel |

**Belangrijke Belgische context:** de verplichte geregistreerde kassa (GKS, "witte kassa") legt elke verrichting vast en maakt dagrapporten. Wij lezen alleen rapporten, we raken de fiscale module niet aan. 🔎 Controleer per kassamerk hoe het dagrapport er precies uitziet.

**Aanbeveling:** bouw route B eerst. Het is universeel, snel op te zetten en vraagt geen goedkeuring van een kassaleverancier. Voeg route A toe voor de 2 tot 3 merken die de meeste klanten hebben.

### 3.2 Personeel (loonkost)

Daglonen worden pas weken later definitief, dus we werken in lagen:

1. **Dag 1:** uren uit de planningstool (Combo, Deputy, Planday, Shiftbase) × uurkost per medewerkersgroep. Dat is een schatting. Of er een API of rapportmail is, verschilt per tool 🔎.
2. **Uurkost** stellen we eenmalig in per functie of contracttype (vast, flexi-job, student, zelfstandige hulp). Flexi-jobs hebben een eigen werkgeversbijdrage 🔎, die moet in de berekening.
3. **Maandelijks:** de echte loonkost komt uit het sociaal secretariaat (Securex, Partena, Acerta, Liantis…) of de boekhouding. Het verschil wordt als correctiefactor verwerkt, zodat de schatting elke maand beter wordt.

Zonder planningstool: vaste personeelskost per dag als percentage van de omzet, met een duidelijke markering "geschat".

### 3.3 Inkoop

Dit is het moeilijkste deel, omdat inkoop niet dagelijks gebeurt.

| Route | Hoe | Opmerking |
|---|---|---|
| **A. Peppol (e-facturatie)** | Sinds 1 januari 2026 moeten Belgische B2B-facturen gestructureerd via Peppol verlopen 🔎. Wij worden of koppelen aan een toegangspunt, de leverancier stuurt naar het Peppol-adres van de zaak | Beste route: factuurlijnen komen kant-en-klaar binnen, geen AI-lezing nodig |
| **B. Boekhoudpakket-koppeling** | Facturen en betalingen uit Exact, Yuki, Billit, Odoo, Winbooks e.a. | Handig als de boekhouder alles al digitaal verwerkt |
| **C. Doormailen of automatische doorstuurregel** | Eenmalig een regel in de mailbox: facturen van leverancier X gaan door naar `facturen@in.dagwinst.be` | AI leest het PDF-bestand met controle op totaalbedrag |
| **D. Bankstroom** | Betalingen aan bekende leveranciers uit de bankrekening | Laatste vangnet, geen lijndetail |
| **E. Foto of WhatsApp van de factuur** | AI leest de factuur | Noodoplossing |

**Inkoop dagelijks toewijzen:** een factuur dekt dagen of weken, niet één dag. Daarom gebruiken we verbruik in plaats van aankoop:

- Dagelijkse inkoop = voortschrijdend gemiddelde van de laatste 4 weken inkoop gedeeld door omzet (food cost %), toegepast op de omzet van die dag. Dit is een **schatting**.
- Wekelijks of maandelijks wordt dat gecorrigeerd met de echte facturen en, als de uitbater dat doet, een voorraadtelling.
- Dit voorkomt dat de dag na een grote leveringen er plots slecht uitziet.

### 3.4 Bank (aanvullende controle)

Via PSD2-open banking (aanbieders zoals GoCardless Bank Account Data, Enable Banking, Tink 🔎):

- **Omzetcontrole:** komen de uitbetalingen van de kaartterminal (Worldline, Adyen, Viva…) overeen met de kaartomzet in de kassa? Een afwijking meldt een mogelijk probleem.
- **Cash controle:** cashomzet min stortingen op de rekening.
- **Vaste kosten automatisch herkennen:** terugkerende betalingen voor huur, energie en leningen.
- **Let op:** de toestemming vervalt na ongeveer 180 dagen en moet opnieuw bevestigd worden 🔎. Het systeem stuurt dan automatisch een WhatsApp met een link van één klik.

### 3.5 Vaste kosten

Eenmalig in de setup invullen (huur, lening, energie, verzekering, boekhouder, abonnementen). Daarna gebruikt het systeem de bank om afwijkingen te signaleren en vraagt het jaarlijks of de bedragen nog kloppen.

---

## 4. Hoe we "echte dagwinst" eerlijk berekenen

Dagwinst is nooit exact. We tonen daarom drie lagen:

| Laag | Wanneer | Basis | Label in bericht |
|---|---|---|---|
| **Dagschatting** | Elke ochtend | Omzet gemeten, personeel uit planning, inkoop uit voortschrijdend gemiddelde, vaste kosten gedeeld per open dag | "Geschat" |
| **Weekafsluiting** | Maandagochtend | Echte facturen van die week, correctie van inkoop | "Bijgewerkt" |
| **Maandafsluiting** | Rond de 5e | Echte loonkost en alle facturen, reconciliatie met de boekhouding | "Definitief" |

**Betrouwbaarheidsmarkering:** elk bericht zegt welke onderdelen gemeten en welke geschat zijn. Als het systeem de kassa niet kon lezen, staat daar "kassa niet afgesloten of niet ontvangen". Een gemist cijfer is beter dan een fout cijfer.

**Bedrijfsdag:** een horecadag loopt tot na middernacht. Per zaak stellen we een dagwissel in (bv. 05:00). Alles voor die tijd hoort bij de vorige dag.

**Btw:** omzet netto per tarief. Aankopen netto. Het dashboard rekent altijd excl. btw.

---

## 5. Architectuur

```
┌────────────── Bronnen ──────────────┐
│ Kassa  Planning  Facturen  Bank     │
└───┬──────┬────────┬────────┬────────┘
    │API   │API/    │Peppol/ │PSD2
    │of    │mail    │mail/   │
    │rapport-│      │boek-   │
    │mail  │        │houding │
    ▼      ▼        ▼        ▼
┌──────────── Aansluitlaag (connectors) ─────────────┐
│ Per bron één adapter, allemaal in dezelfde vorm    │
│ - Pull: geplande taken die API's bevragen          │
│ - Push: inkomende mail, webhooks, bestanden        │
└─────────────────────────┬──────────────────────────┘
                          ▼
┌──────────── Verwerking ────────────────────────────┐
│ 1. Ruw bestand bewaren (bewijs, herverwerking)     │
│ 2. Uitlezen: CSV-parser, PDF/AI-extractie          │
│ 3. Valideren: sommen kloppen, datum plausibel      │
│ 4. Normaliseren naar het dagrecord                 │
│ 5. Afwijkingen en ontbrekende data detecteren      │
└─────────────────────────┬──────────────────────────┘
                          ▼
┌──────────── Rekenkern ─────────────────────────────┐
│ Dagschatting, week- en maandcorrectie, KPI's       │
└─────────────────────────┬──────────────────────────┘
                          ▼
┌──────────── Aflevering ────────────────────────────┐
│ WhatsApp (dagelijks), dashboard, e-mail (backup)   │
└────────────────────────────────────────────────────┘
        + Monitoring en admin voor ons (status per klant)
```

**Belangrijkste ontwerpkeuzes**
- **Ruwe bestanden altijd bewaren.** Als we een parser verbeteren, kunnen we alles opnieuw verwerken.
- **Adapter per bron en per merk**, maar één canoniek dagrecord. Een nieuwe kassa toevoegen raakt de rekenkern niet.
- **Idempotent:** hetzelfde rapport tweemaal ontvangen mag nooit dubbel tellen.
- **Multi-tenant vanaf dag 1:** organisatie → zaken → bronnen → dagrecords.

---

## 6. De dagelijkse cyclus (wat er elke nacht gebeurt)

| Tijd | Wat |
|---|---|
| Na sluiting | Kassa mailt het dagrapport (of wij halen het op via API) |
| Continu | Inkomende mails en bestanden worden direct verwerkt |
| 04:00 | Bankbewegingen van gisteren ophalen |
| 05:00 | Planningsuren van gisteren ophalen |
| 06:00 | Controle: heeft elke zaak een afgesloten kassa en omzet? Zo niet, nog één poging, anders een melding "kassa niet ontvangen" |
| 06:30 | Rekenkern berekent de dagschatting en de lopende maand |
| 07:30 | WhatsApp-bericht per uitbater, gepland op het door hem gekozen tijdstip (bv. 08:00) |
| Maandag 07:00 | Weekbericht met bijgewerkte inkoop |
| Rond de 5e | Maandoverzicht met definitieve cijfers |

**Late afsluiters:** als de kassa tot 03:00 open blijft, wachten we tot de cutoff van die zaak. Verschijnt er dan nog geen rapport, dan volgt een melding in plaats van een rekenfout.

---

## 7. Onboarding: "wij stellen het in"

**Doorlooptijd per uitbater:** ongeveer 60 tot 90 minuten van ons, 10 minuten van hem.

### Stap 0: Voor het gesprek (wij)
- Kassamerk, planningstool, boekhouder, bank en hoofdleveranciers opzoeken.
- Bepalen welke routes (A tot E) mogelijk zijn.

### Stap 1: Intakegesprek of formulier (10 min voor uitbater)
- Zaaknaam, openingsdagen, dagwissel.
- Btw-mix (bv. 12% eten, 21% dranken, 6% afhaal).
- Vaste kosten per maand.
- Doelen: prime cost, personeelskost %, food cost %.
- Telefoonnummers voor het bericht en gewenst tijdstip.
- Toestemming en gegevensverwerkersovereenkomst digitaal ondertekend.

### Stap 2: Kassa koppelen (wij, soms 5 min voor uitbater)
- Route A: uitbater klikt een toestemmingslink.
- Route B: wij zetten de geplande rapportmail in, op afstand of tijdens een bezoek. Hij hoeft niets te doen.
- **Testrapport:** we controleren dat het eerste rapport correct binnenkomt en vergelijken het met het ticket van die dag.

### Stap 3: Planningstool koppelen
- Toestemmingslink of rapportmail. Uurkost per functie invullen.

### Stap 4: Facturen koppelen
- Voorkeur: Peppol-adres doorgeven aan de hoofdleveranciers (wij sturen de leverancier zelf een voorgedrukt bericht).
- Anders: doorstuurregel in de mailbox, of toegang via de boekhouder.

### Stap 5: Bank koppelen (optioneel maar aanbevolen)
- Eén toestemming bij de bank (SCA). We zetten de herinnering voor de verlenging.

### Stap 6: Terugwerkende data en kalibratie
- 60 tot 90 dagen terughalen waar mogelijk.
- Food cost % en personeelskost % kalibreren op de historiek.
- Vergelijken met cijfers van de boekhouder voor één afgesloten maand. Pas dan live gaan.

### Stap 7: Eerste week "schaduw"
- Berichten gaan naar ons en naar de uitbater, met de vraag "klopt dit met je gevoel?".
- Daarna volledig live.

**Wat de uitbater uiteindelijk heeft gedaan:** een formulier ingevuld, twee toestemmingslinks aangeklikt, en soms een leverancier laten weten dat facturen naar een ander adres mogen.

---

## 8. Betrouwbaarheid en bewaking

| Probleem | Detectie | Reactie |
|---|---|---|
| Rapportmail komt niet binnen | Verwachte ontvangst per zaak per dag | Automatisch opnieuw proberen, daarna melding aan ons en een neutraal bericht aan de uitbater |
| Kassa niet afgesloten | Geen Z-rapport | Bericht aan uitbater: "Kassa van gisteren is niet afgesloten" (ook nuttig voor de uitbater) |
| Rapportformaat gewijzigd | Parser faalt of totalen kloppen niet | Bestand naar de reviewwachtrij, ons alarm, geen cijfer tonen |
| Omzet wijkt sterk af van normaal | Statistische drempel per weekdag | Markering "ongewoon", geen blokkade |
| Kaartomzet ≠ bankstorting | Reconciliatie | Waarschuwing na 3 dagen |
| Bankconsent verloopt | Teller | WhatsApp met verlengingslink |
| Dubbele of ontbrekende factuur | Zelfde nummer + leverancier + bedrag | Dedupliceren, anders reviewwachtrij |
| AI leest factuur onzeker | Som van lijnen ≠ totaal | Naar mensenreview, niet automatisch verwerken |

**Interne beheerpagina voor ons:** per klant een groen, oranje of rood status per bron, laatste ontvangst, wachtrij met uitzonderingen.

**Doel:** minder dan 2% van de dagen vraagt menselijke tussenkomst van ons.

---

## 9. Beveiliging, privacy en juridisch

- **Gegevensverwerker:** wij verwerken gegevens in opdracht van de uitbater. Verwerkersovereenkomst bij elke klant (AVG/GDPR).
- **Dataminimalisatie:** geen namen van personeel opslaan, enkel uren en kost per functiegroep. Geen klantgegevens. Geen volledige bonnen.
- **Hosting in de EU** (bv. Frankfurt of Parijs). Versleuteling in rust en onderweg.
- **Toegangstokens** (OAuth, bank) versleuteld bewaren, nooit loggen, voor elke klant gescheiden.
- **Kassaleveranciers:** controleer de voorwaarden van elke API. Sommige eisen een partnerprogramma of toestemming van de kassaleverancier 🔎.
- **Open banking:** voor het lezen van rekeninggegevens heb je ofwel een eigen vergunning (AISP), ofwel werk je via een erkende aanbieder die dat regelt. Kies de laatste 🔎.
- **WhatsApp:** gebruik de officiële Business API. Berichten die jij als eerste verstuurt moeten een goedgekeurd sjabloon zijn. Mensen moeten expliciet toestemming geven.
- **Data-eigendom:** contractueel vastleggen dat de uitbater zijn data kan opvragen en laten wissen.
- **Raadpleeg een jurist** vóór de eerste betalende klant over verwerkersovereenkomst en aansprakelijkheid ("geschatte cijfers zijn geen boekhoudadvies").

---

## 10. Roadmap

### Fase 0: Valideren op je eigen zaken (2 weken)
- Alle bronnen van je twee zaken inventariseren: welke kassa, welke planningstool, welke bank, welke leveranciers, welke boekhouder.
- Per bron testen of route A, B of C haalbaar is en voorbeeldbestanden verzamelen.
- Eén handmatige maand berekenen en vergelijken met je boekhouder.
- **Klaar als:** je weet welke routes werken en de handmatige berekening je gevoel bevestigt.

### Fase 1: Automatische omzet en personeel, WhatsApp (4 tot 6 weken)
- Inkomende-mailverwerking (rapportmail van de kassa) en één parser per kassa van jou.
- Planningskoppeling of -rapport.
- Rekenkern met dagschatting, maand tot nu en betrouwbaarheidsmarkering.
- WhatsApp-bericht elke ochtend voor jou.
- Monitoringpagina.
- **Klaar als:** 14 dagen op rij zonder handwerk, en de cijfers kloppen binnen 3 tot 5% met je boekhouding.

### Fase 2: Inkoop (4 tot 6 weken)
- Peppol-ontvangst of mailverwerking van facturen met AI-extractie en validatie.
- Leveranciersherkenning en categorieën (food, drank, overig).
- Voortschrijdend food cost % en week-correctie.
- **Klaar als:** week-correctie wijkt minder dan 2 procentpunt af van de schatting.

### Fase 3: Bank en controle (3 tot 4 weken)
- PSD2-koppeling, reconciliatie van kaart en cash, herkenning van vaste kosten.
- Herinneringsflow voor verlenging.

### Fase 4: Pilot met 3 tot 5 andere uitbaters (6 weken)
- Onboardingdraaiboek uit sectie 7 uitvoeren, tijd per stap meten.
- Extra kassamerken toevoegen waar de pilotklanten ze nodig hebben.
- **Klaar als:** onboarding duurt minder dan 90 minuten en 4 van de 5 uitbaters lezen het bericht dagelijks.

### Fase 5: Verkoopklaar (doorlopend)
- Facturatie en abonnementen, adminportaal, tweede en derde kassaconnector.
- Self-serve onboarding voor eenvoudige gevallen (kassa met API + bank).
- Maandrapport voor de boekhouder.

---

## 11. Techstack (voorstel)

| Onderdeel | Keuze | Reden |
|---|---|---|
| Database en auth | Postgres (bv. Supabase EU) | Eenvoudig, multi-tenant via row level security |
| Backend | Python of TypeScript, taakwachtrij | Parsers en AI-extractie, geplande taken |
| Inkomende mail | Postmark of Mailgun (EU-regio) | Per zaak een eigen adres, webhook naar onze verwerking |
| AI-extractie | Claude API met gestructureerde uitvoer | PDF en foto's omzetten naar factuurlijnen, altijd met somcontrole |
| WhatsApp | Meta Cloud API of een aanbieder zoals 360dialog/Twilio | Sjablonen, planning, leesbevestiging |
| Peppol | Toegangspunt zoals Billit of Storecove 🔎 | Geen eigen certificering nodig |
| Open banking | GoCardless Bank Account Data, Enable Banking of Tink 🔎 | Vergunning zit bij hen |
| Bewaking | Foutmeldingen + dagelijkse "heartbeat" per bron | Weten vóór de klant het merkt |

---

## 12. Businessmodel (richting)

- **Setup:** eenmalig 250 tot 500 euro per zaak (white-glove).
- **Abonnement:** 49 tot 99 euro per zaak per maand. Voor een zaak met 500.000 euro omzet is een procent marge-verbetering al 5.000 euro per jaar.
- **Kost per klant:** WhatsApp, e-mail, AI, bank en Peppol samen waarschijnlijk 5 tot 15 euro per zaak per maand. Meten in fase 1 tot 3.
- **Distributie:** eerst je eigen netwerk, daarna boekhouders en horecafederaties, en kassaleveranciers als partner.

---

## 13. Risico's

| Risico | Impact | Maatregel |
|---|---|---|
| Kassaleverancier blokkeert of beperkt API | Hoog | Route B (rapportmail) als universele basis |
| Cijfers wijken af van de boekhouding | Hoog | Betrouwbaarheidslabels, maandcorrectie, schaduwperiode |
| Uitbaters lezen het bericht niet | Hoog | Kort houden (één getal bovenaan), vragen naar het gewenste tijdstip, alarmmeldingen bij slechte dagen |
| Onboarding kost te veel tijd per klant | Middel | Standaard draaiboek, sjablonen per kassamerk, later self-serve |
| Bestaande tools (bv. Combo, Apicbase, Lightspeed Analytics, MarginEdge) breiden uit | Middel | Focus op de combinatie van alle bronnen voor kleine zaken en de WhatsApp-levering in België |
| Parser breekt bij update | Middel | Waarschuwing bij mislukken, snel herstel, bewaren van ruwe bestanden |
| Privacyklacht | Hoog | Dataminimalisatie en verwerkersovereenkomst |

---

## 14. Wat ik van jou nodig heb

1. **Kassamerk en model** van beide zaken, en of je toegang hebt tot de rapportinstellingen.
2. **Planningstool:** Combo, Deputy of een ander? Welke exports bestaan er?
3. **Boekhouder en boekhoudpakket.**
4. **Bank** (voor open banking).
5. **Voorbeeldbestanden:** een Z-rapport of dagrapport van de kassa, een uren-export van de planning, en 3 echte leveranciersfacturen (namen en gevoelige gegevens eruit).
6. **Cijfers van één afgesloten maand** uit je boekhouding, om de rekenkern mee te toetsen.

**Eerstvolgende stap:** fase 0 starten. Zodra ik de voorbeeldbestanden heb, bouw ik de eerste parser en de inkomende mail, zodat de omzet van jouw twee zaken morgen al automatisch binnenkomt.
