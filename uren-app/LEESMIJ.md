# Urenregistratie

Personeel logt in met voornaam + code en verstuurt elke avond de uren. Jij ziet alles,
met totalen per persoon en een download voor Excel.

## Installeren (eenmalig)

1. Maak een gratis project op https://supabase.com. Kies een regio in de EU.
2. **SQL Editor** > plak `supabase.sql` > **Run**.
3. Open `beheerder.sql`, vul je naam en een eigen code (8 tot 12 cijfers) in, plak in de
   SQL Editor en klik **Run**. Bewaar die code niet in dit bestand op GitHub.
4. **Project Settings > API**: kopieer de Project URL en de *publishable* (of *anon public*)
   sleutel naar `config.js`. Gebruik nooit de *secret* / *service_role* sleutel.
5. Zet de map online, bv. door ze op https://app.netlify.com/drop te slepen.
   Je hebt `index.html` en `config.js` nodig.
6. Open de link, log in als beheerder en voeg je personeel toe.

Op de gsm: open de link en kies "Zet op beginscherm".

## Beveiliging

- Codes staan versleuteld (bcrypt) in de database.
- De tabellen zijn niet rechtstreeks leesbaar; alles loopt via functies die eerst de login controleren.
- 5 foute codes = 15 minuten geblokkeerd.
- Na 2 uur of na herladen van de pagina moet je opnieuw inloggen.

## Goed om te weten

- 1 registratie per persoon per dag. Opnieuw versturen overschrijft die dag.
- Personeel kan tot 7 dagen terug invullen, een beheerder altijd.
- Een gratis Supabase-project wordt gepauzeerd als het een week niet gebruikt wordt.
- Download af en toe het CSV-bestand als reservekopie.
