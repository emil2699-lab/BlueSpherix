# Parità Myfxbook dell'app macOS

Questa è la fonte di verità per lo stato funzionale dell'app BlueSpherix per macOS. La release 3 integra la dashboard originale in un contenitore macOS nativo: WebKit rende l'interfaccia locale, mentre accesso, API Myfxbook, Portachiavi e cache cifrata restano nel livello Swift. Prima di pianificare altro lavoro non è necessario riesaminare tutto il progetto: si controllano soltanto le righe non completate e quelle coinvolte dalla modifica corrente.

Ultima verifica completa: 9 dicembre 2026<br>
Versione verificata: `macos-3.0.0`<br>
Commit verificato: `6ed48a5`<br>
Verifica macOS universale: Apple Silicon e Intel, firma ad hoc e smoke test WebKit superati

## Legenda

- [x] Completata e collegata a dati reali.
- [~] Parziale: esiste, ma non raggiunge ancora la parità desiderata.
- [ ] Da implementare; disponibile tramite API ufficiale Myfxbook o calcolo locale affidabile.
- [!] Non disponibile nell'API ufficiale scelta per l'app; richiede una fonte o un servizio aggiuntivo.
- [-] Sostituita da una funzione nativa equivalente o non pertinente all'app.

## Autonomia, accesso e aggiornamento

- [x] Contenitore macOS nativo con la dashboard BlueSpherix originale incorporata e servita solo da loopback.
- [x] Content Security Policy, navigazione esterna bloccata e bridge disponibile soltanto al frame principale locale.
- [x] Accesso diretto all'API ufficiale Myfxbook.
- [x] Credenziali e sessione conservate nel Portachiavi macOS.
- [x] Cache del portafoglio cifrata con AES-GCM.
- [x] Email, password, token, numero conto, ticket e URL privati esclusi dal livello web e dai suoi archivi.
- [x] Sincronizzazione automatica ogni 15 minuti mentre l'app è aperta.
- [x] Sincronizzazione quando l'app torna in primo piano.
- [x] Aggiornamento manuale immediato con `Aggiorna ora`.
- [x] Nuovo accesso automatico quando scade la sessione.
- [x] Utilizzo offline dell'ultima istantanea valida.
- [ ] Notifiche macOS per nuove operazioni chiuse.
- [x] Aggiornamenti dei dati indipendenti da Codex e GitHub Pages, direttamente tramite Myfxbook.
- [x] Aggiornamenti dell'eseguibile manuali tramite GitHub Releases.
- [ ] Gestione configurabile della frequenza di sincronizzazione.
- [ ] Sincronizzazione in background quando l'app è chiusa.

## Conti

- [x] Elenco di tutti i conti restituiti da `get-my-accounts`.
- [x] Selezione di un singolo conto o vista aggregata.
- [~] Nome pubblico generico e valuta; broker, server, numero e nome Myfxbook sono intenzionalmente esclusi dal livello web.
- [~] Balance ed equity disponibili; profitto, depositi, prelievi e interesse del conto non sono ancora trasferiti alla dashboard.
- [ ] Gain, gain assoluto, rendimento giornaliero e mensile nella dashboard collegata.
- [~] Commissioni e pips sono conservati per trade; drawdown e profit factor dichiarati non sono ancora trasferiti.
- [~] Ultimo aggiornamento esposto; data di creazione e primo trade non sono ancora trasferiti.
- [~] Dettaglio conto limitato ai campi de-identificati del contratto snapshot.
- [ ] Conti osservati tramite `get-watched-accounts`.
- [!] Aggiunta, verifica e modifica di un conto Myfxbook: non esposte dall'API ufficiale.
- [!] Permessi di condivisione e link privati revocabili: non esposti dall'API ufficiale.

## Operazioni e ordini

- [x] Posizioni aperte tramite `get-open-trades`.
- [x] Storico chiuso tramite `get-history`.
- [x] Fusione locale cifrata delle operazioni già viste.
- [x] Ricerca per strumento e direzione.
- [~] Apertura, chiusura, direzione, volume, prezzi, pips, profitto, swap/interesse e commissione trasferiti; SL e TP non sono ancora nel contratto web.
- [x] Separazione tra operazioni aperte e chiuse.
- [~] Storico completo: l'API restituisce soltanto le ultime 50 transazioni; l'app accumula quelle osservate dopo il primo accesso, ma non può recuperare automaticamente quelle precedenti.
- [~] Dettaglio dell'operazione: i campi sono acquisiti, ma la tabella non li espone ancora tutti.
- [ ] Ordini pendenti tramite `get-open-orders`.
- [ ] Filtri per conto, periodo, simbolo, direzione, esito e dimensione.
- [ ] Ordinamento interattivo delle colonne.
- [ ] Scheda completa della singola operazione.
- [!] Modifica o chiusura di ordini e posizioni: l'API Myfxbook è di sola lettura.

## Grafici e rendimento

- [~] Serie giornaliera acquisita dal client nativo, ma non ancora trasferita alla dashboard incorporata.
- [ ] Grafico live di balance ed equity per il conto Myfxbook collegato.
- [x] Aggregazione multi-conto.
- [x] Drawdown ricostruito dai punti giornalieri.
- [ ] Guadagno giornaliero tramite `get-daily-gain`.
- [ ] Guadagno fra due date tramite `get-gain`.
- [ ] Selettori 1S, 1M, 3M, 6M, YTD, 1A e storico completo.
- [ ] Grafici separati per crescita, profitto, pips, lotti e floating P/L.
- [ ] Zoom, selezione dell'intervallo e tooltip comparativi avanzati.
- [ ] Confronto grafico fra più conti selezionati.
- [ ] Immagine `get-custom-widget` o generatore di widget esportabili.

## Statistiche e analisi

- [x] Numero di trade, vittorie, perdite e win rate.
- [x] Profitto lordo, perdita lorda, netto e profit factor.
- [x] Vincita media, perdita media ed expectancy.
- [x] Migliore e peggiore operazione.
- [x] Volume totale.
- [x] Risultato, numero di trade e win rate per strumento.
- [x] Distribuzione delle operazioni vincenti e perdenti.
- [ ] Analisi long rispetto a short.
- [ ] Analisi per giorno della settimana e ora del giorno.
- [ ] Analisi per durata dell'operazione.
- [ ] Serie di vittorie e perdite consecutive.
- [ ] Medie di pips, durata, volume e risultato per trade.
- [ ] Rischio/rendimento, payoff ratio, recovery factor e Sharpe/Sortino.
- [ ] MAE/MFE: richiedono dati intratrade non forniti dagli endpoint attualmente usati.
- [ ] Filtri temporali condivisi fra tutte le statistiche.

## Portafoglio e rischio

- [x] Riepilogo aggregato dei conti.
- [x] Confronto rendimento/drawdown.
- [x] Profit factor e pips per conto.
- [x] Floating P/L e conteggio delle posizioni aperte.
- [x] Concentrazione delle posizioni aperte per simbolo.
- [x] Lettura sintetica del rischio.
- [~] Aggregazione valutaria: corretta per conti nella stessa valuta; con valute miste l'app non inventa un cambio non fornito dall'API.
- [ ] Esposizione per valuta base e valuta quotata.
- [ ] Correlazione fra conti, strategie e strumenti.
- [ ] Limiti personalizzati e avvisi di rischio.
- [!] Conversione aggregata in USD aggiornata: richiede un feed di cambi aggiuntivo.

## Calendario e report

- [x] Calendario mensile del P/L realizzato.
- [x] Numero di trade per giornata.
- [x] Navigazione fra i mesi.
- [x] Esportazione CSV dello storico disponibile.
- [x] Esportazione PDF del riepilogo.
- [x] Modalità privacy applicata agli export.
- [ ] Dettaglio giornaliero apribile dal calendario.
- [ ] Report settimanali, mensili e annuali confrontabili.
- [ ] Template e intervallo personalizzabili per PDF/CSV.
- [!] Calendario economico, festività, tassi ed indicatori macro: non esposti dall'API account ufficiale.
- [!] Notizie di mercato in tempo reale: richiedono una fonte aggiuntiva.

## Community e sentiment

- [ ] Sentiment generale tramite `get-community-outlook`.
- [ ] Sentiment per Paese tramite `get-community-outlook-by-country`.
- [ ] Storico locale del sentiment e confronto con le proprie esposizioni.
- [!] Discussioni, profili sociali, messaggi, sistemi pubblici e classifiche: non esposti dall'API ufficiale.
- [!] Concorsi: non esposti dall'API ufficiale.
- [!] Quota premium dell'Outlook Indicator: richiede il relativo piano Myfxbook.

## Strumenti Myfxbook non inclusi nell'API account

- [!] Calendario economico internazionale.
- [!] News e panoramica mercati.
- [!] Calcolatori Forex.
- [!] Backtest e caricamento dei report Strategy Tester.
- [!] Confronto e directory dei broker.
- [!] Heatmap, correlazioni e volatilità di mercato in tempo reale.
- [!] VPS, AutoTrade e servizi commerciali Myfxbook.

Queste voci non devono essere presentate come completate finché non viene scelta e documentata una fonte lecita e affidabile. Non si devono estrarre pagine private, simulare dati o dichiarare parità usando valori inventati.

## Esperienza nativa BlueSpherix

- [x] Tema chiaro e scuro della dashboard originale con preferenza persistente.
- [x] Materiale vetro BlueSpherix originale e interattivo.
- [x] Sidebar comprimibile.
- [x] Modalità privacy persistente.
- [x] Supporto Apple Silicon e Intel.
- [x] Supporto minimo macOS 15.
- [x] Diagnostica nativa eseguita durante la build.
- [ ] Firma Developer ID e notarizzazione Apple.
- [ ] Aggiornamento automatico opzionale dell'app.
- [ ] Preferenze per notifiche e avvisi.

## Regola di manutenzione

Quando viene implementata una voce:

1. aggiornare questa checklist nello stesso commit;
2. cambiare lo stato soltanto dopo build e verifica reale;
3. aggiungere una nota se la funzione dipende da limiti o piani Myfxbook;
4. non riesaminare le voci `[x]` non coinvolte dalla modifica;
5. rieseguire una verifica completa solo prima di una release principale o se cambia l'API Myfxbook.
