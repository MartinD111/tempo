# PACE · Razvojna specifikacija za Flutter, iOS in Android

**Različica 2.0 · 21. december 2026 · AMS Solutions**

> **En projekt Flutter, dva načina vožnje.** Najprej dokažimo, da telefon pravilno izmeri odsek po uporabnikovem zagonu. Vzporedno preverimo, ali isti rezultat dobimo, ko je telefon zaklenjen in PACE več dni ni bil odprt.

| Način | Kaj dobi voznik | Kaj potrebuje telefon |
|---|---|---|
| Začni vožnjo | En dotik pred odhodom. Vsi odseki na tej poti se začnejo in končajo sami. | Natančno lokacijo med uporabo in delujočo sejo v ozadju. |
| Samodejno | Telefon lahko prepozna približevanje odseku, tudi če uporabnik ni odprl aplikacije. | Dodatni dostop v ozadju, registrirano območje, pravočasen sistemski dogodek in dovolj dobre GPS-točke. |
| Predstavitev | Preizkus opozoril in izračunov na izmišljeni poti. | Brez dostopa do senzorjev. Za resničen sistemski preizkus obvestila velja dovoljenje za obvestila. |

### Odločitev o obsegu

En repozitorij, en Flutterjev vmesnik, en algoritem v Dartu, dve namestitveni datoteki. Od prvega dne predvidi majhna priključka za iOS in Android. Vsak sistemski klic naj ima enega lastnika. Kjer preizkušen vtičnik že pokrije potrebo, uporabi njegovo izvorno implementacijo. Ne podvajaj zaslonov, stanj vožnje ali formul v Swiftu in Kotlinu.

Prvi trg je Slovenija. Delovna cena je 2,99 € enkrat prek trgovine. Brez prijave, oglasov, naročnine, lastnega plačilnega sistema in strežnika. Prvi interni cilj za 3. januar 2027 je ročna vožnja s samodejnim merjenjem več odsekov, simulator in merljiv poskus samodejnega prebujanja. Datum ni obljuba javne izdaje.

### Kaj lahko poenostavimo

Za meritev potrebujemo preverjeno traso, smer, lokacijo in čas. Na Androidu že v prvem samodejnem prototipu preverimo zaznavo vožnje. Zavrnitev ne blokira ročnega načina. Na iOS je Core Motion dodatek po meritvah. Brez lastnega branja žiroskopa, pospeškomera ali Bluetootha.

### Kaj lahko pokvari izdelek

Google navaja povprečno zakasnitev **2–3 minute**, kadar veljajo omejitve lokacije v ozadju. Pri 130 km/h to pomeni 4,3–6,5 km. Obvestilo o vstopu v območje zato le pripravi natančnejše merjenje. Čas prehoda določimo iz meritev na obeh straneh začetne črte. Če teh ni, PACE pokaže »Začetek odseka ni bil zaznan«.

### Kako brati raziskavo

Zahteve platform so podprte s povezavami na koncu vsakega poglavja. Izbira minimalnih različic, potek nastavitve in merila za izdajo so predlogi za PACE. Gre za pregled dokumentacije. Delovanje na fizičnih telefonih in odobritev trgovin še nista preverjena.

**Viri**  [Apple, ravni dostopa](https://developer.apple.com/documentation/CoreLocation/requesting-authorization-to-use-location-services) · [Apple, ozadje](https://developer.apple.com/documentation/corelocation/handling-location-updates-in-the-background) · [Android, območja in zamiki](https://developer.android.com/develop/sensors-and-location/location/geofencing) · [Android, zagon storitev](https://developer.android.com/develop/background-work/services/fgs/restrictions-bg-start) · [Urad RS za meroslovje](https://www.gov.si/novice/2026-09-03-prva-overitev-treh-od-stirih-odsekov-z-odsekovnimi-merilniki-hitrosti-tipa-icar5/)

---

## 01 / Katere telefone podpreti

**Za prvo interno različico predlagam iOS 17+ in Android 10+ (API 29).** Če je razvojni čas omejen, naj bo prvi preizkus samodejnega načina na iOS 18 ali novejšem. Podporo vsaki različici potrdimo z meritvijo na napravi.

| iOS | Razlika za implementacijo |
|---|---|
| 14 in starejši | Zunaj trenutne podporne matrike Flutterja. |
| 15–16 | Flutter ju podpira. Potrebna je starejša pot prek `CLLocationManager` za spremljanje regij. Odložil bi ju zaradi druge poti za testiranje. |
| 17 | Na voljo so `CLMonitor`, `CLLocationUpdate` in `CLBackgroundActivitySession`. Kodo za `CLServiceSession` zaščiti s preverjanjem razpoložljivosti. |
| 18 | `CLServiceSession` omogoča izrecen cilj avtorizacije in diagnostiko. Pri sodobnih API-jih je pomembna obnova seje ob ponovnem zagonu procesa. |
| 19–25 | Apple je pri javnih različicah prešel z 18 na 26. iOS 25 ne obstaja. |
| 26 | Enaka osnovna razdelitev dostopa. Preveri nadgradnjo z že dodeljenimi dovoljenji, zaklenjen zaslon in prehod v Google Maps. |
| 27 in 27.3 | V pregledani dokumentaciji ni dodatnega obveznega poziva za običajno lokacijo. Apple starejši `startMonitoring(for:)` označuje kot zastarel. Za novo izvedbo preveri `CLMonitor`. |

### Minimalna različica telefona in različica orodja

- **Apple** od 28. aprila 2026 zahteva najmanj Xcode 26 in ustrezni SDK 26 za nalaganje. Za preizkus 27.3 uporabi združljivo različico Xcode 27.3. Preveri tudi zahteve za macOS. SDK 27 ne pomeni minimalnega iOS 27.
- **Android** v pregledani matriki Flutter podpira API 24–37. Za telefon Google Play od 31. avgusta 2026 pri novih aplikacijah in posodobitvah zahteva vsaj target API 36. Za prvo izdajo izberi `minSdk 29`, `compileSdk 37`, `targetSdk 36`. Na napravi z Androidom 17 preizkusi tudi ta build. Ločeno preveri target 37 pred migracijo. Ob oddaji ponovno preveri pravila trgovine.
- **Vtičniki** lahko zvišajo minimum. Odločilna sta dejanski build in zaklenjen seznam odvisnosti.

**Viri**  [Flutter](https://docs.flutter.dev/reference/supported-platforms) · [Xcode](https://developer.apple.com/xcode/system-requirements) · [Najmanjši SDK](https://developer.apple.com/support/upcoming-requirements/requirement-20260428a/) · [Google Play target API](https://support.google.com/googleplay/android-developer/answer/11926878) · [Preskok na 26](https://9to5mac.com/2025/09/16/why-is-it-called-ios-26-what-happened-to-ios-19-for-iphone/) · [CLMonitor](https://developer.apple.com/documentation/corelocation/clmonitor-2r51v) · [CLServiceSession](https://developer.apple.com/documentation/corelocation/clservicesession-pt7n) · [iOS 26](https://developer.apple.com/documentation/ios-ipados-release-notes/ios-ipados-26-release-notes) · [iOS 27](https://developer.apple.com/documentation/ios-ipados-release-notes/ios-ipados-27-release-notes) · [27.3](https://developer.apple.com/news/releases/release-20261214g) · [Starejši API](https://developer.apple.com/documentation/corelocation/cllocationmanager/startmonitoring%28for%3A%29)

---

## 02 / iPhone · zaporedje dovoljenj

Uporabnik nastavitve uredi pred vožnjo. Ob prvem odprtju vidi kratek prikaz delovanja, izbiro načina in možnost preizkusa. Sistemske pozive sproži šele izbira funkcije. Besedila sistemskih gumbov, vrstni red možnosti in jezik določi iOS.

### 1. Uporabnik izbere »Začni vožnjo« ali »Samodejno«

Preveri `locationServicesEnabled`, `authorizationStatus` in `accuracyAuthorization`. Če dovoljenje še ni določeno, v ospredju uporabi `requestWhenInUseAuthorization()` oziroma ustrezno pot izbranega vtičnika. Preberi odgovor iz povratnega klica.

| Odločitev | Odziv PACE |
|---|---|
| Med uporabo + natančna | Ročna vožnja je mogoča. Za samodejni način sledi dodatna razlaga. |
| Samo enkrat | Dovoljenje je začasno. iOS v tej seji prezre zahtevo za Always. Ne obljubi samodejnega načina. Javna vrednost statusa sama ne loči zanesljivo obeh vrst dostopa med uporabo. |
| Približna lokacija | Pri zmanjšani natančnosti iOS ne omogoča spremljanja regij. Ponudi nastavitev natančne lokacije. Za ročno sejo je možna začasna zahteva. |
| Zavrnitev ali omejitev | Pri `denied` ponudi nastavitve. Pri `restricted` pojasni morebitno sistemsko omejitev. Predstavitev ostane dostopna. |

### 2. Samo ob izbiri samodejnega načina

Pojasni uporabo ob zaprti aplikaciji. Pri že dodeljenem trajnem dostopu med uporabo lahko `requestAlwaysAuthorization()` zahteva nadgradnjo samo enkrat. Če uporabnik ohrani nižji dostop, ponudi ročni način in povezavo do nastavitev.

Neposredna zahteva za Always ob prvem stiku lahko privede do začasnega statusa `authorizedAlways` in kasnejše sistemske potrditve. Zato priporočam postopno pot. Ne sklepaj o uspehu samo iz tega, da se je sistemski dialog zaprl.

### 3. Opozorila so ločena izbira

Ob vklopu opozoril zahtevaj `.alert` in `.sound`. Po zavrnitvi običajna ponovitev zahteve ne prikaže novega dialoga. Preveri `getNotificationSettings`. Za lastni pojasnjevalni zaslon tik pred Applovim pozivom uporabi en nevtralen gumb »Nadaljuj«. Ne posnemaj sistemskega dialoga.

**Viri**  [Apple, avtorizacija](https://developer.apple.com/documentation/CoreLocation/requesting-authorization-to-use-location-services) · [Always in Allow Once](https://developer.apple.com/documentation/corelocation/cllocationmanager/requestalwaysauthorization%28%29) · [Natančnost](https://developer.apple.com/documentation/corelocation/cllocationmanager/accuracyauthorization) · [Začasni dostop](https://developer.apple.com/documentation/corelocation/cllocationmanager/requesttemporaryfullaccuracyauthorization%28withpurposekey%3Acompletion%3A%29) · [Obvestila](https://developer.apple.com/documentation/UserNotifications/asking-permission-to-use-notifications) · [Apple HIG](https://developer.apple.com/design/human-interface-guidelines/privacy)

---

## 03 / iPhone · nastavitve projekta

V Xcode za cilj Runner omogoči **Signing & Capabilities → Background Modes → Location updates**. Spodnji izsek je za oba načina. Vrednosti dodaj v obstoječi slovar `ios/Runner/Info.plist`. Ne prepiši že uporabljenih načinov ali podvajaj ključev.

```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>PACE uses precise location to detect section boundaries
and calculate your average speed during a drive.</string>
<key>NSLocationAlwaysAndWhenInUseUsageDescription</key>
<string>PACE uses location in the background to detect a section
and alert you even when another app is open or the screen is locked.</string>
<key>UIBackgroundModes</key>
<array>
    <string>location</string>
</array>
```

### Slovenska lokalizacija

Vključi `sl.lproj/InfoPlist.strings` in ustrezno angleško različico v Runner oziroma uporabi preverjeno lokalizacijo prek kataloga nizov Xcode. Jezik sistemskega poziva preveri na sveži namestitvi. Preklop jezika v Flutterju sam ne prevede sistemskih opisov.

```text
"NSLocationWhenInUseUsageDescription" = "PACE z natančno lokacijo zazna začetek in konec odseka ter izračuna tvojo povprečno hitrost.";
"NSLocationAlwaysAndWhenInUseUsageDescription" = "PACE uporablja lokacijo v ozadju, da zazna odsek in te opozori tudi ob zaklenjenem zaslonu ali med uporabo druge aplikacije.";
```

### Izbirni ključi

- `NSLocationTemporaryUsageDescriptionDictionary` dodaj samo ob klicu `requestTemporaryFullAccuracyAuthorization`. V slovar daj ključ `SectionMeasurement` z razlogom »Natančna lokacija omogoča zaznavo prehoda čez začetno črto odseka.« Zahtevaj v ospredju. Odobritev poteče.
- `NSMotionUsageDescription` dodaj pred uporabo `CMMotionActivityManager`. Primer besedila je »Prepoznavanje vožnje pomaga omejiti uporabo GPS-a, ko miruješ.«
- `NSSupportsLiveActivities` uporabi samo ob uvedbi Live Activities. Za navadna lokalna opozorila ne potrebuješ APNs. Za lokacijsko sejo ne dodajaj navideznega predvajanja zvoka ali periodičnega prenosa podatkov.

Pri različici samo z ročnim zagonom ne zahtevaj Always. Preveri navodila za izbrani vtičnik, zastavice gradnje in vsebino končnega arhiva.

**Viri**  [Info.plist](https://developer.apple.com/documentation/CoreLocation/requesting-authorization-to-use-location-services) · [Način delovanja](https://developer.apple.com/documentation/corelocation/handling-location-updates-in-the-background) · [Začasna natančnost](https://developer.apple.com/documentation/corelocation/cllocationmanager/requesttemporaryfullaccuracyauthorization%28withpurposekey%3Acompletion%3A%29) · [Core Motion](https://developer.apple.com/documentation/BundleResources/Information-Property-List/NSMotionUsageDescription) · [Live Activities](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities) · [Geolocator](https://pub.dev/packages/geolocator) · [App Review](https://developer.apple.com/app-store/review/guidelines/)

---

## 04 / iPhone · samodejni zagon

**Dovoljenje je le en pogoj.** Aplikacija mora registrirati območja, obnoviti spremljanje po ponovnem zagonu procesa in dobiti uporabno lokacijo pred začetkom odseka.

### Od mirovanja do prve meritve

Pri samodejnem načinu primerjaj območja pred pristopi, spremljanje večjih sprememb položaja in poskusno območje okoli zadnjega potrjenega mirovanja s polmerom približno 200 m. Izhod je signal za kratko preverjanje. Preveri hitrost, smer in kakovost več vzorcev, nato ob neaktivnosti izklopi natančni GPS. Polmer je hipoteza. Storitev za večje spremembe ni zagotovljen dogodek ob vsaki menjavi bazne postaje.

Pri aktivni meritvi na poti CLLocationManager preizkusi `activityType = .automotiveNavigation` in `pausesLocationUpdatesAutomatically = false` samo za čas, ko je potrebna neprekinjenost. Ob koncu merjenja znižaj porabo. Meri izpade tudi z zaklenjenim zaslonom. Neprekinjen GPS ne jamči trajnega delovanja procesa.

[Apple, večje spremembe položaja](https://developer.apple.com/documentation/corelocation/cllocationmanager/startmonitoringsignificantlocationchanges%28%29)

### Dve poti za Core Location

1. **Ročno začeta vožnja.** Začni posodobitve v ospredju. Pri `CLLocationManager` uporabi `allowsBackgroundLocationUpdates = true` in ustrezno konfiguracijo projekta. Pri novejših API-jih v ospredju vzpostavi `CLBackgroundActivitySession` za čas aktivne vožnje. Dovoli sistemski indikator. Ob koncu seje ustavi posodobitve.
2. **Samodejno zaznavanje.** Ob vklopu v ospredju registriraj predhodna območja v smeri vožnje. Za `CLMonitor.events` in `liveUpdates` na iOS 18+ vzpostavi in hrani izrecno `CLServiceSession` s ciljem `.always`, ko potrebuješ ta dostop. Ob sistemskem ponovnem zagonu takoj obnovi ustrezne seje, monitor z istim imenom in poslušanje dogodkov. Ne čakaj na prikaz prvega zaslona.

Za iOS 17 uporabi pot brez `CLServiceSession` in posebej preveri avtorizacijo. Če vtičnik uporablja starejši `CLLocationManager`, preveri njegov dejanski življenjski cikel. Podvajanje monitorjev in zahtev za dovoljenja lahko povzroči dvojne dogodke.

| Primer | Posledica |
|---|---|
| iOS konča proces | Always omogoča poskus zagona za izbrane dogodke, med drugim regijo ali večjo spremembo lokacije. Navaden tok GPS sam tega ne zagotovi. |
| Uporabnik odstrani aplikacijo iz preklopnika | Izjeme so odvisne od API-ja in sistema. Samodejnega ponovnega zagona ne obljubljaj. Pred naslednjo potjo aplikacijo ponovno odpri. |
| Ponovni zagon telefona | Spremljanje je možno šele po prvem odklepu. Preveri obnovo stanja. |
| Osveževanje v ozadju izklopljeno | Starejša dokumentacija opozarja na omejitve. Vključi v diagnostiko in testiraj na 26 in 27. Ne enači z zavrnjenim dovoljenjem za lokacijo. |
| Prepoznavanje gibanja | Core Motion med zamrznitvijo procesa ne zagotavlja sprotne dostave. Samo gibanje ni zadosten sprožilec. |

iOS ima omejitev **20 hkratnih pogojev na aplikacijo**. Pri širjenju seznama odsekov izbiraj najbližje relevantne pristope, posebej preveri vožnjo iz že registriranega območja.

**Viri**  [Klasična pot](https://developer.apple.com/documentation/corelocation/cllocationmanager/allowsbackgroundlocationupdates) · [WWDC24](https://developer.apple.com/videos/play/wwdc2024/10212/) · [Obnova sej](https://developer.apple.com/documentation/corelocation/handling-location-updates-in-the-background) · [Spremljanje območij](https://developer.apple.com/documentation/corelocation/monitoring-the-user-s-proximity-to-geographic-regions) · [Apple o zapiranju](https://developer.apple.com/forums/thread/810022) · [Arhiv](https://developer.apple.com/library/archive/documentation/UserExperience/Conceptual/LocationAwarenessPG/CoreLocation/CoreLocation.html) · [Core Motion](https://developer.apple.com/documentation/coremotion/cmmotionactivitymanager/startactivityupdates%28to%3Awithhandler%3A%29)

---

## 05 / Android · različice in dostop

Android loči različico naprave, ciljno različico aplikacije (`targetSdk`) in pravila trgovine. Na primer Android 17 omeji zvok v ozadju tudi starejšim aplikacijam, dodatne omejitve pa veljajo pri ciljanju API 37.

| Sistem | Kaj spremeni za PACE |
|---|---|
| 7–9 / API 24–28 | Odložena podpora. Ni ločenega `ACCESS_BACKGROUND_LOCATION`. Od API 26 so obvezni kanali obvestil. Od API 28 je potreben `FOREGROUND_SERVICE`. Starejši Activity Recognition uporablja dovoljenje Google Play services. |
| 10 / API 29 | Ločen dostop do lokacije v ozadju. Sistem lahko ponudi »Vedno dovoli« v dialogu. Za storitev določi tip `location`. Prepoznavanje dejavnosti je ločen runtime dostop. |
| 11 / API 30 | Možnost samo enkrat. Za trajni dostop v ozadju mora uporabnik v nastavitve. Pri ciljanju 30+ sistem prezre skupno zahtevo za ospredje in ozadje. |
| 12 in 12L / API 31–32 | Natančno in približno lokacijo zahtevaj skupaj. Uporabnik lahko dovoli samo približno. Znižanje natančnosti lahko ponovno zažene proces. Omejen zagon storitev iz ozadja. |
| 13 / API 33 | `POST_NOTIFICATIONS` za običajna opozorila. Uporabnik lahko ustavi aplikacijo v upravitelju aktivnih aplikacij. |
| 14 / API 34 | Pri targetu 34+ je za lokacijski FGS potreben tudi `FOREGROUND_SERVICE_LOCATION`. Sistem preveri pravice že ob ustvarjanju storitve. |
| 15 / API 35 | Force Stop prekliče čakajoče `PendingIntent`. Pri targetu 35+ zahteva za zvočni fokus potrebuje vidno aplikacijo ali FGS. Hitro ponovljena opozorila lahko sistem utiša. |
| 16 / API 36 | Preveri kvote za opravila iz FGS. Vzorčenje lokacije naj ne temelji na periodičnih opravilih. Live Updates so izbirna nadgradnja. |
| 17 / API 37 | Novi pogoji za zvok v ozadju. Ločeno preveri obveznosti za natančno lokacijo na Google Play in uporabo sistemskega lokacijskega gumba. |

**FGS** je Androidova storitev v ospredju, ki omogoča uporabniku vidno delo, tudi ko je na zaslonu druga aplikacija. Ob zagonu mora aplikacija zagotoviti obvestilo. To samo po sebi ne podeli dostopa do GPS-a.

**Viri**  [Razvoj pravil FGS](https://developer.android.com/develop/background-work/services/fgs/changes) · [Natančnost](https://developer.android.com/develop/sensors-and-location/location/permissions/runtime) · [Ozadje](https://developer.android.com/develop/sensors-and-location/location/permissions/background) · [Obvestila](https://developer.android.com/develop/ui/compose/notifications/notification-permission) · [Ustavitev](https://developer.android.com/develop/background-work/services/fgs/handle-user-stopping) · [Android 15](https://developer.android.com/about/versions/15/behavior-changes-all) · [Zvok](https://developer.android.com/about/versions/15/behavior-changes-15) · [Omejevanje obvestil](https://developer.android.com/develop/ui/compose/notifications) · [Android 17](https://developer.android.com/about/versions/17/changes/bg-audio) · [Prepoznavanje dejavnosti](https://developers.google.com/android/reference/com/google/android/gms/location/ActivityRecognitionClient)

---

## 06 / Android · sistemski pozivi

### Pot od prvega zaslona do merjenja

1. **Izbira načina.** V buildu s samodejno lokacijo pred prvim pozivom za lokacijo pojasni vse uporabe in da je ozadje vključeno samo ob izbiri samodejnega načina. Vse poti, tudi iz nastavitev in po zavrnitvi, vodi skozi isti postopek. Pred nadgradnjo ponovi namen. V ročnem buildu brez ozadnega dovoljenja uporabi samo dejansko razlago ročne seje.
2. **Lokacija med uporabo.** V istem zahtevku pošlji `ACCESS_COARSE_LOCATION` in `ACCESS_FINE_LOCATION`. Preveri vsako vrnjeno vrednost. Le približna lokacija ne zadostuje za zanesljivo razlikovanje cest. Ne izračunaj navidezno natančnega povprečja.
3. **Lokacija v ozadju.** Samo za samodejni način. Na Androidu 10 zahtevaj ločeno nadgradnjo. Na 11+ pojasni izbiro v nastavitvah. Za lokalizirano ime možnosti uporabi `getBackgroundPermissionOptionLabel()`. Po vrnitvi ponovno preberi pravice. Omogoči zavrnitev.
4. **Obvestila.** Na Androidu 13+ ob vklopu opozoril zahtevaj `POST_NOTIFICATIONS`. Na vseh različicah preveri nastavitve aplikacije in na 8+ še posamezne kanale. Ponudi preizkus, ko vozilo miruje.
5. **Gibanje.** Samo ob dejanski uporabi Activity Transition API na 10+ zahtevaj `android.permission.ACTIVITY_RECOGNITION`. Dogodka `IN_VEHICLE` ENTER/EXIT sta lahko sprožilec ali pomoč. Sama ne razlikujeta med voznikom in sopotnikom.

### Predlog obveznega pojasnila pri samodejnem načinu

> PACE uporablja natančno lokacijo tudi v ozadju, ko aplikacija ni odprta, da samodejno zazna merjeni odsek, izračuna povprečno hitrost in te opozori med vožnjo. Izračuni potekajo na telefonu. Samodejno spremljanje lahko kadarkoli izklopiš.

> PACE uses precise location in the background, even when the app is closed or not in use, to detect monitored road sections automatically, calculate your average speed and alert you while driving. Calculations run on your phone. You can turn off automatic monitoring at any time.

Besedilo mora ustrezati dejanski končni aplikaciji, tudi vtičnikom. Predlagana gumba za Android sta »Nadaljuj« in »Uporabi ročni način«. Ob trajni zavrnitvi odpri nastavitve samo na uporabnikovo zahtevo. Ne zaganjaj kroga pozivov ob vrnitvi.

**Viri**  [Google Play, razkritje](https://support.google.com/googleplay/android-developer/answer/9799150) · [Skupna zahteva](https://developer.android.com/develop/sensors-and-location/location/permissions/runtime) · [Dostop v ozadju](https://developer.android.com/develop/sensors-and-location/location/permissions/background) · [Obvestila](https://developer.android.com/develop/ui/compose/notifications/notification-permission) · [Prehodi](https://developer.android.com/develop/sensors-and-location/location/transitions) · [Dovoljenja za gibanje](https://developers.google.com/android/reference/com/google/android/gms/location/ActivityRecognitionClient) · [Zavrnitve](https://developer.android.com/topic/performance/issues/permissions)

---

## 07 / Android · manifest in storitev

Spodnja predloga velja za obe vrsti vožnje. Dovoljenja dodaj kot neposredne otroke `<manifest>` v `android/app/src/main/AndroidManifest.xml`. Vsaka vrstica mora imeti dejansko uporabo. Preveri tudi združen manifest različice release.

```xml
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
<uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
<uses-permission android:name="android.permission.FOREGROUND_SERVICE_LOCATION"/>
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>

<!-- Samo za samodejno lokacijo v ozadju -->
<uses-permission android:name="android.permission.ACCESS_BACKGROUND_LOCATION"/>
<!-- Samo ob ponovni registraciji po zagonu naprave -->
<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
<!-- Samo pri prepoznavanju dejavnosti -->
<uses-permission android:name="android.permission.ACTIVITY_RECOGNITION"/>
```

V `<application>` mora imeti **dejanska storitev** tip `location`. Spodnji primer velja le, če implementiraš lastni razred. Če storitev že zagotavlja vtičnik, preveri njen vnos in ne dodajaj še ene.

```xml
<service android:name=".PaceLocationService"
    android:exported="false"
    android:foregroundServiceType="location" />
```

### Prebujanje in obnova

V internem samodejnem načinu poveži Activity Transition API za `IN_VEHICLE` z območji pristopov in poskusnim izhodom iz območja mirovanja. Posamezen signal nikoli ne potrdi odseka. Uporabi eksplicitne PendingIntente za sprejemnike, ustrezne zastavice za izbrani API in odpravo dvojnikov. Po ponovnem zagonu obnovi samo dovoljene registracije. Ne zaženi merjenja ob zagonu telefona. Po GEOFENCE_NOT_AVAILABLE, vrnitvi lokacijskih storitev ali spremembi dovoljenj preveri stanje in po potrebi ponovi registracijo. Ob izklopu samodejnega načina prekliči vse njegove sprožilce.

### Začetek in konec

- V ročnem načinu zaženi storitev iz vidne aplikacije po uporabnikovem dotiku. Takoj jo prestavi v ospredje z obvestilom in pravilnim tipom. Zagotovi dejanje »Končaj vožnjo« in izklop po koncu vožnje.
- V samodejnem načinu preveri **oba pogoja**. Dogodek geofence ali Activity Transition lahko predstavlja izjemo za zagon FGS iz ozadja. Za lokacijsko storitev, zagnano po tej poti iz ozadja, potrebuješ tudi veljaven dostop v ozadju. Sam Always ni splošna izjema za zagon FGS.
- Prestrezaj `ForegroundServiceStartNotAllowedException` in `SecurityException`. Brez veljavne seje prenehaj računati. Če je dovoljeno, ponudi obvestilo za ročni začetek naslednje vožnje.
- `RECEIVE_BOOT_COMPLETED`, dovoljenji FGS in morebitni `WAKE_LOCK` nimajo lastnega uporabniškega poziva. Zadnjega vključi le, če ga zahteva izbrana izvedba. Dovoljenje brez sprejemnika ali pravilne kode ne obnovi območij.

**Viri**  [Tip location](https://developer.android.com/develop/background-work/services/fgs/service-types) · [Izjeme za zagon](https://developer.android.com/develop/background-work/services/fgs/restrictions-bg-start) · [Obvestilo FGS](https://developer.android.com/develop/ui/compose/notifications/notification-permission) · [Geofencing](https://developer.android.com/develop/sensors-and-location/location/geofencing) · [Konfiguracija vtičnika](https://pub.dev/packages/native_geofence)

---

## 08 / Kaj se zgodi ob Google Maps

PACE ne potrebuje dostopa do Google Maps, vsebine drugih aplikacij ali zaslona. Oba programa lahko uporabljata sistemske lokacijske storitve. PACE izračuna svoje podatke in prosi sistem za prikaz opozorila. Prikaza pasice ali predvajanja zvoka ni mogoče zagotoviti v vseh nastavitvah.

### iOS

- **Lokalno obvestilo** pošlji le ob pomembni spremembi. Preveri dovoljenje za pasice, zaklenjen zaslon in zvok. V ospredju določi predstavitev z delegatom `UNUserNotificationCenter`. Zavrnjena obvestila ne pomenijo zavrnjene lokacije.
- **Focus / Driving** lahko omeji opozorila. `Time Sensitive` uporabi samo za dejansko časovno občutljiv dogodek, z ustrezno zmogljivostjo in upoštevanjem uporabnikovih nastavitev. `Critical Alerts` zahtevajo posebno Applovo odobritev in niso del predloga.
- **Live Activity** je ločena razširitev WidgetKit/SwiftUI. Običajen lokalni začetek zahteva ospredje. Obstajajo posebne poti, npr. `LiveActivityIntent` ali oddaljen zagon. Sam geofence ne zagotavlja začetka. Prva verzija naj deluje tudi brez Dynamic Islanda.
- **Glas** preizkusi z `AVSpeechSynthesizer` in ustrezno sejo `AVAudioSession`, npr. načinom `voicePrompt`. Po govoru sprosti zvočno sejo. Preveri prekinitev ob klicu in vrnitev glasbe.

CarPlay zahteva odobritev aplikacije in vključitev upravičenih kategorij obvestil. Za V1 ne predpostavljaj prikaza. Preveri Bluetooth, CarPlay, klic, Spotify in sočasna navodila Maps. Govor naj ne preglasi navigacijskih navodil. Zastarelo opozorilo zavrzi. Način audio dodaj le za upravičeno in preverjeno predvajanje. [Apple, CarPlay](https://developer.apple.com/documentation/usernotifications/unnotificationcategoryoptions/allowincarplay)

### Android

- Loči tih kanal za tekočo meritev od kanala za redka pomembna opozorila. Na Androidu 13+ zavrnitev obvestil ne prepove zagona FGS, vendar njegovo obvestilo v tem primeru uporabnik vidi v upravitelju opravil namesto med običajnimi obvestili.
- Live Updates na podprtih napravah so dodatek. Za promocijo sta potrebna `POST_PROMOTED_NOTIFICATIONS` in zahteva za promocijo. Sistem in uporabnik odločata o prikazu.
- **Android 17** za zvočne interakcije v ozadju praviloma zahteva viden zaslon aplikacije ali FGS, ki ni tipa shortService. Pri targetu 37 mora imeti FGS tudi zmožnost uporabe med aktivno rabo (WIU). Ta pri zagonu iz geofence ni samoumevna. Glasovni izhod izbrane TTS izvedbe preveri ločeno. Če odpove, uporabi dovoljeno sistemsko obvestilo. Ne uporabljaj alarmov za obhod.

**Viri**  [Apple, obvestila](https://developer.apple.com/documentation/UserNotifications/asking-permission-to-use-notifications) · [Časovno občutljivo](https://developer.apple.com/documentation/usernotifications/unnotificationinterruptionlevel/timesensitive) · [Critical Alerts](https://developer.apple.com/documentation/usernotifications/unauthorizationoptions/criticalalert) · [ActivityKit](https://developer.apple.com/documentation/activitykit/activity) · [WidgetKit](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities) · [Voice prompt](https://developer.apple.com/documentation/avfaudio/avaudiosession/mode-swift.struct/voiceprompt) · [Kanali](https://developer.android.com/design/ui/mobile/guides/home-screen/notifications) · [FGS](https://developer.android.com/develop/ui/compose/notifications/notification-permission) · [Live Updates](https://developer.android.com/develop/ui/views/notifications/live-update) · [Zvok na Androidu 17](https://developer.android.com/about/versions/17/changes/bg-audio)

---

## 09 / En Flutter projekt in dve povezavi s sistemom

| Del | Odgovornost |
|---|---|
| Flutter | En komplet zaslonov, SL/EN, nastavitve, dostopnost, predstavitev in prikaz diagnostike. |
| Čisti Dart | En deterministični izračun, stanja, smer, trasa, veljavnost, priporočila in pravila opozarjanja. Ista koda za realno vožnjo in simulacijo. |
| iOS | Swift oziroma vtičnik za Core Location, obnovo seje, sistemske dogodke in izhod opozoril. Uskladi AppDelegate in UIScene. |
| Android | Kotlin oziroma vtičnik za lokacijski FGS, sprejem dogodkov, Activity Transition, obnovo območij in izhod opozoril. |

### Pogodba med sistemom in Dartom

Začni z vmesnikom `TrackingPort`. Podpira branje stanja, začetek in konec ročne vožnje, vklop samodejnega načina, tok dogodkov ter prevzem zamujenih dogodkov po zaporedni številki. Uporabi obstoječi vtičnik ali MethodChannel in EventChannel. En vir lokacije na sistem. Kontrolirano ustavi in znova odpri tok, če izvajalec ne spremeni natančnosti med delovanjem.

Dogodek vsebuje različico sheme, ID seje, zaporedje, vrsto, čas meritve, čas dostave, kakovost, vir in po potrebi položaj, smer ter hitrost z enotami. Za trajanje uporabljaj monoton čas, kjer je na voljo. Zavrni nezdružljive časovne osnove, preskoke ure in seje čez restart. En potrošnik deduplicira dogodke in beleži zadnji potrjeni dogodek.

**Ko uporabniškega vmesnika ni**, mora dovoljeni sistemski dogodek doseči isto Dartovo jedro. Preveri delujoč Flutter engine ali ozadni vstop z registracijo vtičnikov in `@pragma('vm:entry-point')`. Hranjenje dogodkov za poznejši prikaz ni dokaz pravočasnega opozorila. Če izvajanje zamuja, označi nedostopnost, ne predvajaj starih opozoril. Pred podvajanjem algoritma primerjaj strošek z eno skupno knjižnico ali že preverjenim SDK.

### Kaj vzeti iz Trembla

Poročane težave so testni primeri. Preveri dejansko različico vtičnika. Riverpod in predpomnilnik preferenc nista medprocesna komunikacija. Za preproste nastavitve uporabi sveže branje, za dogodke omejeno lokalno vrsto z enim zapisovalcem. Preverjaj starost zadnjega vzorca in stanje storitve. Sam izpis »running« ni dokaz sledenja.

Za prvi poskus oceni geolocator za ročno sejo in native_geofence za območja. Preveri zagonske klice tudi v release. Ne dodaj obeh, če podvajata lastne storitve. Če po tednu poskusov ni pravočasnih meritev, primerjaj komercialni flutter_background_geolocation v5 na istih poteh. Release zahteva licenco na obeh platformah. Nakup ni odobren.

Pri uporabi `flutter_tts` na Androidu 11+ dodaj naslednji namen v `<queries>` pod `<manifest>`. Mikrofon za sintezo govora ni potreben.

```xml
<intent><action android:name="android.intent.action.TTS_SERVICE"/></intent>
```

**Viri**  [Geolocator](https://pub.dev/packages/geolocator) · [Native Geofence](https://pub.dev/packages/native_geofence) · [Izvorna koda](https://github.com/ChunkyTofuStudios/native_geofence) · [UIScene](https://docs.flutter.dev/release/breaking-changes/uiscenedelegate) · [Obvestila](https://pub.dev/packages/flutter_local_notifications) · [Flutter TTS](https://pub.dev/packages/flutter_tts) · [Licenca SDK](https://pub.dev/packages/flutter_background_geolocation)

---

## 10 / Kako preprečiti napačno meritev

**Ob približevanju območju vključi natančnejši GPS. Začetno črto določa trasa.** Android omogoča do 100 območij na aplikacijo na uporabnika naprave. Google opozarja, da ob nezanesljivi podatkovni povezavi dogodek lahko izostane. Lokalni izračun je lahko brez povezave, samodejno zaznavanje pa ni brezpogojno na voljo.

### Predlagani potek meritve

1. **Priprava.** Za vsako smer shrani ID, preverjeni začetni in končni presek, traso po cesti, dolžino, veljavno omejitev za podprto vrsto vozila, vir in datum preverbe. Začetnih 500 m iz makete je primer za prikaz, ne zadostna razdalja za prebujanje.
2. **Približevanje.** Predhodno območje določi po izmerjenem zamiku in času do uporabne lokacije. Ob dogodku začasno zvišaj natančnost. Preveri vzorec gibanja, smer in več zaporednih položajev. Pri vzporedni cesti, zavijanju ali prekinitvi približevanja se vrni v varčni način.
3. **Vstop.** Zahtevaj dovolj sveža in natančna vzorca pred in za črto. Oceni čas prečkanja z interpolacijo po trasi. Uporabi čas lokacijske meritve, ne časa dostave povratnega klica. Zavrni stare, podvojene ali časovno nelogične točke. Dolgih vrzeli ne zapolnjuj z ugibanjem.
4. **Odsek.** Povprečje v km/h je `3,6 × razdalja v metrih / čas v sekundah`. Razdaljo določi po trasi. Vključi zastoje in postanke. V predoru označi manjkajoč položaj. Če sta oba prehoda zanesljiva in je pot nedvoumna, je možna končna ocena iz dolžine in časa.
5. **Izstop.** Ponovi preverjanje prehoda. Ob vmesnem izvozu, poznem vstopu ali nejasni smeri ne prikaži končnega rezultata. Ustavi natančno spremljanje, ko ga ni več treba izvajati. Pri ročni seji naj ostane možna zaznava naslednjega odseka.

### Izračun in omejitve

Za znano dolžino L in prevoženo razdaljo d v metrih, pretečeni čas t v sekundah in veljavno stalno omejitev V v km/h je najmanjši skupni čas 3,6 × L / V. Če je preostali potrebni čas pozitiven, je matematična meja za preostanek 3,6 × (L − d) / (3,6 × L / V − t). Ne prikaži je kot cilj za pospeševanje. Pri ničelnem ali negativnem imenovalcu ne deli. Napoved ob trenutni hitrosti v > 0 je 3,6 × L / (t + 3,6 × (L − d) / v). Zastoj ne ustavi ure. Izračun pokaži šele pri uporabnih podatkih.

Preizkus na izmišljeni 10-kilometrski poti s 6 km pri povprečju 138 in omejitvijo 130 da približno 119,6 km/h za preostanek. Priporočilo zaokroži konservativno navzdol. Izogni se nevarno nizkim številčnim priporočilom in ob dvomu pokaži le »Upoštevaj omejitev in razmere na cesti«. Ne spreglej trenutne prekoračitve zaradi nizkega povprečja. GPS in avtomobilski merilnik se lahko razlikujeta. Ne uporabljaj fiksnega popravka.

### Meja uporabnosti za voznika

Urad RS za meroslovje navaja Logatec–Vrhnika proti Ljubljani kot zaprt odsek. Brod–Vodice in Grosuplje–Ivančna Gorica imata vmesne priključke. Objava o overitvi sama ne potrjuje datuma kaznovanja, natančnih koordinat ali trenutne omejitve.

Pri neznani ali spremenljivi omejitvi prikaži le zanesljivo izmerjeno povprečje. Ne prikazuj dovoljene »rezerve« ali zagotovila o kazni. Nikoli ne predlagaj pospeševanja, prekoračitve ali sunkovitega zaviranja. V prednosti so znaki in razmere na cesti.

**Viri**  [Android, zamiki in omrežje](https://developer.android.com/develop/sensors-and-location/location/geofencing) · [iOS, območja](https://developer.apple.com/documentation/corelocation/monitoring-the-user-s-proximity-to-geographic-regions) · [Urad RS za meroslovje](https://www.gov.si/novice/2026-09-03-prva-overitev-treh-od-stirih-odsekov-z-odsekovnimi-merilniki-hitrosti-tipa-icar5/) · [Apple, točka 1.4.4](https://developer.apple.com/app-store/review/guidelines/)

---

## 11 / Google Play · priprava na pregled

**Loči tri utemeljitve.** Dostop do natančne lokacije, dostop v ozadju in lokacijska storitev v ospredju rešujejo različne tehnične potrebe. Odgovore prilagodi dejanskemu buildu.

### 1. Natančna lokacija

Google za januar 2027 napoveduje uveljavitev dodatnih pravil. Za `ACCESS_FINE_LOCATION` pripravi deklaracijo že zdaj. Od **27. januarja 2027** je pri targetu 37+ za enkratne ali občasne potrebe pomemben sistemski lokacijski gumb. Ta ne zagotavlja dostopa v ozadju. Samodejni PACE potrebuje trajnejšo uporabo. Za samostojno različico s samo ročno sejo posebej preveri, ali jo v celoti podpira sistemski gumb.

Če obrazec uporablja navedene kategorije, preveri »Live tracking« in »Area specific actions«. PACE brez navodil zavoj za zavojem ne uvrščaj avtomatično med navigacijo.

> PACE needs a sequence of precise positions to identify the correct road and direction, estimate crossing times at both section boundaries and calculate average speed. Approximate location can confuse adjacent roads. A one-time location button cannot detect later approaches while the app is not in use.

### 2. Ena osrednja funkcija v ozadju

> Automatic section-speed monitoring detects an approaching road section while the phone is locked or another app is visible. It uses precise location to measure the crossing and provide timely speed guidance. Requiring the driver to reopen PACE at the start would miss the entry time. Users can disable automatic monitoring at any time.

Pojasnilo prikaži v aplikaciji pred pozivom, v opisu trgovine in na spletnem mestu. Pripravi kratko demonstracijo, priporočeno do 30 sekund. Pokaži razkritje, dovoljenja, vklop, prehod v drugo aplikacijo in dejanski dogodek v ozadju. Testno pot jasno označi. Video naj bo pregledovalcu dostopen brez posebnih pravic.

Demonstracijo posnemi na Androidu na točno tisti različici, ki gre v pregled. Ob spremembi dovoljenj ali zaslonov jo ponovi. To je interni kontrolni ukrep iz izkušenj s Tremblom.

### 3. Storitev v ospredju

Za target 34+ deklariraj dejanski tip `location` v Play Console. Opiši sprožilec, zakaj dela ni mogoče odložiti, učinek ob prekinitvi in konec storitve. V videu pokaži tudi aktivno obvestilo in ustavitev. Pri ročnem načinu naj bo začetek izrecno uporabniški.

**Odobritev ni zagotovljena.** Če samodejni način ne prestane pregleda, je možna ročna izdaja z odstranjeno kodo in dovoljenji za dostop v ozadju. Preveri vse aktivne testne kanale.

**Viri**  [Background location](https://support.google.com/googleplay/android-developer/answer/9799150) · [FGS](https://support.google.com/googleplay/android-developer/answer/13392821) · [Lokacijski gumb in deklaracija](https://support.google.com/googleplay/android-developer/answer/17033915) · [Datum spremembe](https://support.google.com/googleplay/android-developer/answer/16909972) · [Tehnična izvedba](https://developer.android.com/guide/topics/permissions/private-alternatives/location-button) · [Testni kanali](https://support.google.com/googleplay/android-developer/answer/9214102)

---

## 12 / App Store, zasebnost in distribucija

### Apple App Review

V opombah za pregled opiši samodejno spremljanje, razlog za lokacijo v ozadju, kje ga uporabnik izklopi in kako se izvede preizkus zunaj Slovenije. Jasno označena predstavitvena pot naj bo dostopna tudi brez lokacije. Interni meni za razvijalce odstrani iz produkcije. Pregledovalcu navedi vse dostopne funkcije.

> PACE provides average-speed guidance on supported road sections. Drivers can start a trip manually or opt into automatic monitoring. Background location enables detection while another app is visible or the phone is locked. To test without driving, open Settings → Demo drive. The demo uses simulated positions. No account is required.

To je osnutek za različico, ki dejansko vsebuje opisani meni. Pri pregledu upoštevaj predvsem 1.4.4, 2.5.4, 2.5.19 in 5.1.5. Opis izdelka naj poudari varno spremljanje hitrosti. Plačljiva vrednost je izračun in vodenje po preverjenih odsekih. Izogni se obljubi o preprečevanju kazni.

### Podatki, ki zapustijo napravo

- Lokacije obdeluj lokalno. Privzeto ne zapisuj poti ali koordinat v analitiko, dnevnike napak ali varnostne kopije. Za diagnostiko zadostujejo npr. lokalni časi dogodkov, ocene natančnosti in razlogi za zavrnitev meritve. Omogoči brisanje.
- Pred navedbo »Data Not Collected« preveri promet izdaje, knjižnice, glasovni pogon in morebitne prenose posodobitev. Google in Apple izključujeta povsem lokalno obdelavo iz svojih definicij zbiranja, pravila za prenesene podatke pa se razlikujejo.
- Objavi javno spletno politiko zasebnosti, dostopno brez prijave, in povezavo v aplikaciji. Opiši namene, izklop, podatke, hrambo, ponudnike in kontakt AMS. Pri Applu preglej `PrivacyInfo.xcprivacy`, zahtevane razloge za API-je in podpise SDK-jev. Na seznamu sta Flutter in geolocator_apple.

### Interna distribucija

TestFlight podpira do 100 upravičenih notranjih uporabnikov App Store Connect. V Google Play Internal Testing je do 100 testerjev, ki lahko plačljivo aplikacijo namestijo brez plačila. Zato aplikacije ni treba najprej ponuditi brezplačno. Google že brezplačno ponujene aplikacije ne dovoli preprosto spremeniti v plačljivo.

Samo interni kanal Google Play je izvzet iz obrazca Data safety. Opozorila za občutljiva dovoljenja so še vedno možna. Preveri podpisan AAB, 16 KB podporo vseh izvornih knjižnic, Apple signing ter pogodbe in bančne podatke za prodajo.

**Viri**  [App Review](https://developer.apple.com/app-store/review/guidelines/) · [App Privacy](https://developer.apple.com/app-store/app-privacy-details/) · [SDK](https://developer.apple.com/support/third-party-SDK-requirements/) · [Data safety](https://support.google.com/googleplay/android-developer/answer/10787469) · [Deklaracije](https://support.google.com/googleplay/android-developer/answer/9214102) · [TestFlight](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers) · [Play Internal](https://support.google.com/googleplay/android-developer/answer/9845334) · [Cene](https://support.google.com/googleplay/android-developer/answer/6334373) · [Izplačila](https://developer.apple.com/help/app-store-connect/manage-banking-information/enter-banking-information) · [16 KB](https://developer.android.com/guide/practices/page-sizes)

---

## 13 / Terenski preizkus pred objavo

**Prvo vprašanje za interni build** je, ali je telefon pred začetno črto že dostavil zanesljive lokacijske podatke? Uspešno prikazano dovoljenje ali obvestilo še ne dokazuje pravilnosti meritve.

| Preizkus | Pričakovani rezultat |
|---|---|
| Čista namestitev in zavrnitev vsakega dovoljenja | Ni zanke pozivov. Prikaz razloga, dostop do predstavitve in po možnosti ročna vožnja. |
| Samo enkrat, približna lokacija, naknadna sprememba v nastavitvah | Ponovno preverjanje ob vrnitvi, nobenega lažnega statusa »Pripravljeno«. |
| Ročni zagon, Maps, zaklenjen zaslon, glasba in klic | Sproten tok uporabnih vzorcev, ločeno merjenje dostave obvestil in govora. |
| Samodejno po 24 in 72 urah brez odpiranja | Zabeleži trenutek prebujanja, prvi veljavni položaj, prehod črte in morebitni zamik. Ne odpiraj PACE tik pred testom. |
| OS konča proces, uporabnik zapre aplikacijo, Force Stop, ponovni zagon | Obravnavaj ločeno. Po ponovnem zagonu Androida obnovi območja. Na iOS preveri prvi odklep. Upoštevaj namerno ustavitev. |
| Vstop s priključka, nasprotna smer, vzporedna cesta, start znotraj območja | Brez lažnega odseka ali izmišljenega časa vstopa. |
| Predor, brez podatkov, slaba natančnost, zastoj | Ocena postane nedostopna, kadar ni dovolj podatkov. Čas zastoja ostane v povprečju. |
| Varčevanje z energijo, Focus, izklopljen kanal, zaslon ugasnjen | Primerjaj dostavo opozoril in porabo z enako potjo brez PACE. Preveri tudi napravo brez storitev Google Play. |

### Dnevnik in ponovljivo testiranje

Samo interni build ima diagnostični zaslon na dolg pritisk. Omeji ga na zadnjih 200 dogodkov brez surovih koordinat. Prikaži razlog prebujanja, starost vzorca, natančnost, dovoljenja, stanje registracij, prehode, napake in poskus dostave opozorila. Omogoči brisanje in ročni izvoz brez identifikatorjev. Za resnične koordinate zahtevaj ločeno začasno privolitev za test in samodejni izbris. Izpis debugPrint lahko deluje v release, vendar ni trajen dnevnik. [Flutter, debugPrint](https://api.flutter.dev/flutter/rendering/debugPrint.html)

Predvajaj isto sintetično GPX pot v Dart testu, Xcode in Android emulatorju. Preveri dejansko kadenco vzorcev. Nato na iPhonu, Samsungu in Xiaomiju izmeri hladni zagon brez priključenega razhroščevalnika. Pri težavah s porabo ponudi ciljno pomoč brez splošne zahteve po izjemi optimizacije baterije. Testiraj tudi iPad brez zanesljive lokacije v predstavitvenem načinu.

### Priporočena merila za odločitev

Uporabi fizične iPhone na 17, 18, 26 in 27 ter Android 10/11, 12/13, 14/15, 16 in 17. Če vseh ni, označi netestirane skupine. Med Androidi vključi Pixel, Samsung in napravo z agresivnim varčevanjem. Primerjaj podpisani release z razvojnim buildom.

Za vsak način posebej poročaj delež pravočasno zaznanih vstopov, lažne aktivacije, odstopanje časa prehoda od neodvisne reference, zamik opozorila in porabo na uro. Testne prekoračitve simuliraj. Na cesti naj podatke spremlja sopotnik.

**Pogoj za objavo** je, da aplikacija pri zgrešenem začetku nikoli ne prikaže potrjene številke. Če samodejni zagon na določeni platformi ostaja nezanesljiv, naj ostane preizkusna možnost. Ročno začeta vožnja še vedno omogoča samodejno menjavanje odsekov brez resetiranja.

**Viri**  [Ustavitev FGS](https://developer.android.com/develop/background-work/services/fgs/handle-user-stopping) · [Force Stop](https://developer.android.com/about/versions/15/behavior-changes-all) · [Hibernacija](https://developer.android.com/topic/performance/app-hibernation) · [Geofencing](https://developer.android.com/develop/sensors-and-location/location/geofencing) · [Prvi odklep](https://developer.apple.com/documentation/corelocation/monitoring-the-user-s-proximity-to-geographic-regions) · [Glas v ozadju](https://developer.android.com/about/versions/17/changes/bg-audio) · [Vmesni priključki](https://www.gov.si/novice/2026-09-03-prva-overitev-treh-od-stirih-odsekov-z-odsekovnimi-merilniki-hitrosti-tipa-icar5/)

---

## 14 / Besedila za wireframe

Spodnja besedila pripadajo aplikaciji. Sistem izbere videz in prevod svojih dialogov. To so predlogi za dva jezika, ne napoved dobesednega besedila na posameznem telefonu.

| Zaslon | Slovenščina | English |
|---|---|---|
| Prvi zagon | Kako želiš začeti vožnjo? | How would you like to start a drive? |
| Samodejno | PACE poskusi zaznati odsek tudi takrat, ko imaš odprto drugo aplikacijo. | PACE can detect sections even when another app is open. |
| Ročno | Pred odhodom tapni »Začni vožnjo«. PACE nato sam prepozna odseke. | Tap Start drive before you leave. PACE then detects sections automatically. |
| Obvestila | Želiš opozorilo, ko se povprečje približa omejitvi? | Want an alert when your average approaches the limit? |
| Približna lokacija | Za zaznavo prave ceste in začetka odseka vklopi natančno lokacijo. | Turn on precise location to identify the right road and section entry. |
| Omejen dostop | Za zdaj lahko vožnjo začneš ročno. | For now, you can start a drive manually. |
| Obvestila izklopljena | Meritev lahko spremljaš v PACE. Sistemska opozorila so izklopljena. | You can view the measurement in PACE. System alerts are off. |
| Pripravljenost | Samodejno zaznavanje je vključeno. | Automatic detection is on. |
| Zgrešen vstop | Začetka odseka nismo zaznali. Povprečje ni na voljo. | Section entry missed. Average speed is unavailable. |
| Izguba signala | Signal GPS je prešibek za zanesljivo meritev. | GPS signal is too weak for a reliable measurement. |
| Opozorilo | Povprečje je nad omejitvijo. Varno in postopoma zmanjšaj hitrost. | Average speed exceeds the limit. Slow down gradually when safe. |

### Pogoji za prikaz stanja

»Samodejno zaznavanje je vključeno« prikaži le ob soglasju, ustreznih dovoljenjih, aktivnih lokacijskih storitvah in potrjeni registraciji območij. »Merjenje poteka« je ločeno stanje in zahteva potrjen vstop. Ne objavljaj vsake spremembe številke kot novo opozorilo.

Ponudi samo ukrep, ki odpravi trenutno težavo. Na primer »Odpri nastavitve«, »Začni vožnjo« ali »Preizkusi opozorilo«. Med vožnjo ne odpiraj čarovnika za dovoljenja. Ob vrnitvi iz nastavitev osveži stanje brez ponovne zahteve za dostop.

**Viri**  [Apple HIG](https://developer.apple.com/design/human-interface-guidelines/privacy) · [Obvestila](https://developer.apple.com/documentation/UserNotifications/asking-permission-to-use-notifications) · [Android, izbira v nastavitvah](https://developer.android.com/develop/sensors-and-location/location/permissions/background) · [Razkritje o lokaciji](https://support.google.com/googleplay/android-developer/answer/9799150)


---

## 15 / Vrstni red izdaje

1. **Prvi delujoči prototip.** Simulator, en skupen izračun, diagnostični zaslon in pravi lokacijski dogodek z vsake platforme. Predstavitev mora delovati brez dovoljenj.
2. **Interni preizkus.** Ročni zagon pred potjo, več odsekov brez resetiranja, samodejno prebujanje za preizkuševalce. Posebej beleži izgubljene vstope in čas do prvega uporabnega vzorca. Cilj je 3. januar 2027.
3. **Terensko preverjanje.** Do sredine januarja primerjaj sprožilce na istih poteh. Vir, smer, koordinate, dolžina in veljavne omejitve vsakega odseka potrebujejo preverbo. Izmišljene podatke omeji na simulator.
4. **Odločitev o objavi.** Ob koncu januarja presodi glede na meritve in pregled trgovin. Če je preizkušen samo ročni način, javna izdaja zahteva jasno označbo in odločitev lastnika izdelka. Brez trditve o delovanju po prisilnem zaprtju. Pred širitvijo iz Slovenije preveri pravila vsake države, prikaz opozoril in obnašanje pri prehodu meje. Omejitev trgovine sama ne prepreči uporabe v tujini.
