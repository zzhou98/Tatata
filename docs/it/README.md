<p align="center">
  <a href="../../README.md">English</a> &nbsp; · &nbsp; <a href="../zh-CN/README.md">简体中文</a> &nbsp; · &nbsp; <strong>Italiano</strong>
</p>

<picture>
  <source media="(max-width: 600px)" srcset="../images/portrait.jpg">
  <img src="../images/cover.jpg" width="100%" alt="Tatata, un giardino di filo. Tre foglie ricamate di Armor Caladium con nervature rosse su fondo avorio.">
</picture>

<p align="center">
  <a href="https://github.com/zzhou98/Tatata/releases/latest"><strong>Scarica</strong></a> &nbsp; · &nbsp; <a href="COLLECTION.md">Collezione</a> &nbsp; · &nbsp; <a href="CHANGELOG.md">Novità</a>
</p>

# Tatata · Biblioteca&nbsp;botanica

Tatata raccoglie **17 piante ricamate** in una guida da sfogliare offline su iPhone, iPad e Mac. Parti da una miniatura in vaso, segui una nervatura fino all’ultimo punto e confrontala con una foglia vera. Poi scegli le foglie che preferisci per creare la tua composizione.

<!-- edition:start -->
**1.7.150** · Build 193 &nbsp; Scrittura dei biglietti, apertura delle schede e poster in alta risoluzione &nbsp; [Tutte le novità →](CHANGELOG.md)
<!-- edition:end -->

## Dal vaso al singolo punto

![Tre schermate in inglese. La biblioteca con Anthurium Clarinervium, lo studio del ricamo di Begonia Matcha Chocolat e la composizione di Armor Caladium.](../images/screens.jpg)

**01 &nbsp; Sfoglia la collezione**<br>
Inizia dai due cuori verde scuro di *Anthurium Clarinervium*. Passa dalla pianta in vaso alle sole foglie per vedere come si sovrappongono. In **Tutte le piante** puoi filtrare per collezione o numero di foglie, salvare le preferite e affiancare due o tre modelli.

**02 &nbsp; Osserva il ricamo**<br>
Apri **Esplora il ricamo** per *Begonia Matcha Chocolat* e tocca un punto dorato. Segui i punti corti dove il verde lime incontra il cacao. Passa da **Motivo** a **Bordo** per vedere come il filo cambia direzione. In **Confronto**, trascina la linea tra il ricamo a sinistra e la sua interpretazione botanica a destra. Per tutti i **17 modelli** le due immagini si ingrandiscono e si spostano insieme. Scegli una miniatura per vedere una delle **94 fotografie botaniche**.

**03 &nbsp; Crea una composizione**<br>
In **Crea la tua Tatata** scegli un vaso bianco o nero e due o tre foglie tra **43 fotografie singole**. Trascina le foglie per scambiarle. Blocca la tua preferita e prova **Affinità** o **Contrasto** per cambiare le altre. Puoi dare un nome alla composizione, salvarla sul dispositivo e condividere un poster con due o tre varianti.

[Sfoglia tutti i modelli e le singole foglie →](COLLECTION.md)

## Un biglietto da regalare

![Una pianta sul davanzale e i due lati del biglietto Serenità con un messaggio per la nuova casa di Livia.](../images/paper.jpg)

> Anche nelle giornate più piene, ti auguro un angolo di quiete tutto tuo.
>
> *Serenità · Anthurium Clarinervium · ANA09*

Ogni pianta ha un messaggio. Apri **Crea un biglietto**, scegli la carta, il tessuto o la grafica piana e gira il biglietto per scrivere il nome e la dedica. Controlla l’anteprima e condividilo come immagine.

### In studio o in mostra

In **Opzioni di visualizzazione** scegli una collezione, le preferite o una sequenza personalizzata. Regola il tempo dedicato a ogni opera, usa una composizione salvata come copertina oppure cambia lingua a ogni giro. Al primo avvio la lingua è l’inglese. Dalla barra in alto puoi scegliere anche l’italiano o il cinese semplificato.

L’app include fotografie, schede botaniche e dettagli del ricamo. Puoi sfogliare, creare e presentare le opere offline. I collegamenti allo studio e alle fonti esterne richiedono una connessione.

## Scarica Tatata

Scegli **un solo pacchetto** dall’[ultima versione](https://github.com/zzhou98/Tatata/releases/latest). Ciascuno occupa circa 1,4 GB e comprende le immagini e i dettagli ad alta risoluzione.

| Dispositivo o ambiente | Pacchetto | Primi passi |
| --- | --- | --- |
| iPhone o iPad · iOS / iPadOS 17 o successivi | [IPA senza firma](https://github.com/zzhou98/Tatata/releases/latest/download/Tatata-Unsigned.ipa) | Firma il pacchetto per il tuo dispositivo prima di installarlo. In alternativa usa Xcode. |
| Mac · macOS 14 o successivi | [Anteprima Mac](https://github.com/zzhou98/Tatata/releases/latest/download/Tatata-Mac-preview.zip) | Estrai Tatata.app. L’anteprima Mac Catalyst ha una firma ad hoc e non è autenticata da Apple. macOS potrebbe bloccarne l’apertura. |
| iPad · Swift Playground | [Progetto Playground](https://github.com/zzhou98/Tatata/releases/latest/download/Tatata-Playground.zip) | Estrai lo ZIP in File, apri il pacchetto `Tatata.swiftpm` in Swift Playground e avvialo. |
| Mac · Xcode | [Progetto Xcode](https://github.com/zzhou98/Tatata/releases/latest/download/Tatata-Xcode.zip) | Tieni insieme i due progetti. Apri `Tatata.xcodeproj`, scegli lo schema Tatata e la destinazione. |

<details>
<summary><strong>Verifica il download</strong></summary>

Scarica [SHA256SUMS.txt](https://github.com/zzhou98/Tatata/releases/latest/download/SHA256SUMS.txt) dalla stessa versione. Nel Terminale, entra nella cartella con entrambi i file. Per verificare uno ZIP sostituisci il nome dell’IPA con quello del pacchetto.

```sh
grep '  Tatata-Unsigned\.ipa$' SHA256SUMS.txt | shasum -a 256 -c -
```

Il risultato atteso è `Tatata-Unsigned.ipa: OK`. In caso di errore controlla la versione e ripeti il download.

</details>

## Il progetto

SwiftUI gestisce la biblioteca e gli editor. UIKit e Core Animation animano le schede e le transizioni. Quando ingrandisci una foto, Tatata carica dal dispositivo solo i riquadri visibili. Le immagini dei vasi e dei gruppi di foglie arrivano a **9.000 × 12.000 pixel**.

- [Guida allo sviluppo in inglese](../DEVELOPMENT.md) · struttura, avvio e verifiche
- [Cronologia completa](CHANGELOG.md) · tutti gli aggiornamenti documentati dalla prima edizione
- [Segnala un problema](https://github.com/zzhou98/Tatata/issues/new) · indica build, dispositivo, sistema operativo, lingua e passaggi per riprodurlo
