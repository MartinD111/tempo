# Analiza natančnosti merjenja hitrosti (TEMPO)

**Datum:** 22. december 2026  
**Testirana platforma:** iOS (iOS 27), vzporedno preverjena tudi Android implementacija.

---

## 1. Pregled opažanj iz testiranja

* **Vožnja s tempomatom:** odstopanje **2–3 km/h** (npr. avtomobilski števec kaže `40 km/h`, aplikacija `37–38 km/h`).
* **Normalno pospeševanje (brez tempomata):** odstopanje **1–2 km/h**.
* **Splošna ocena:** natančnost je zelo dobra in konsistentna.

---

## 2. Tehnična analiza kode (Swift / Kotlin / Dart / baza)

### iOS (`Swift` — `TempoNativeEngine.swift` & `TempoCapture.swift`)
* Konfiguracija `CLLocationManager`:
  * `activityType = .automotiveNavigation`
  * `desiredAccuracy = kCLLocationAccuracyBestForNavigation`
  * `pausesLocationUpdatesAutomatically = false`
* Prenos hitrosti:
  * Neposredna uporaba `location.speed` (GNSS Doppler hitrost v `m/s`, tip `Double`).
  * Brez predhodnega filtriranja, zaokroževanja ali zakasnitve.
* Podatkovni kanal:
  * `TempoCapture` hrani zadnjih 32 dogodkov v pomnilniku (volatile queue) in jih v obliki `speedMps` (`Double`) takoj posreduje prek `EventChannel('si.sekcijsko.app/location_stream')`.

### Android (`Kotlin` — `TempoLocationService.kt`)
* Konfiguracija `FusedLocationProviderClient`:
  * `Priority.PRIORITY_HIGH_ACCURACY`
  * Interval `1000 ms`, `minUpdateIntervalMillis = 500 ms`, `maxUpdateAgeMillis = 0`.
* Prenos hitrosti:
  * Neposredna uporaba `location.speed.toDouble()` (`m/s`). Brez umetnega zamika ali kvantizacije.

### Dart / obdelava / shranjevanje
* `TrackingEvent.decode` ohranja polno natančnost `double` (`speedMps`).
* Pretvorba v `km/h`: natančen faktor `speedMps * 3.6`.
* **Podatkovna baza / zgodovina:** lokalno shranjevanje (`DriveHistoryStore` prek `SharedPreferences`) shranjuje šele **zaključeni povprečni rezultat** (`v = D / T`) po izstopu iz sekcije in nima nobenega vpliva na sprotno merjenje hitrosti.

**Sklep analize kode:**  
V native implementaciji (**Swift / Kotlin**), prenosu prek kanalov ali lokalnem shranjevanju **ni napake**, ki bi povzročala odstopanje 2–3 km/h.

---

## 3. Zakaj prihaja do odstopanja 2–3 km/h?

1. **Zakonodaja za avtomobilske števce (UN ECE R39):**  
   Avtomobilski števci v EU **ne smejo nikoli** kazati manj od dejanske hitrosti. Proizvajalci jih zato serijsko kalibrirajo navzgor (tipično `+2` do `+5 km/h` pri nižjih hitrostih in `~3–6 %` pri avtocestnih hitrostih).  
   Zato je pri `40 km/h` na tempomatu dejanska hitrost vozila običajno okoli `37–38 km/h` — **vrednost v aplikaciji TEMPO (GPS/GNSS) je torej bližje realni hitrosti**, ki jo izmerijo tudi uradni merilniki DARS/Policije.
2. **Zakaj je med pospeševanjem razlika manjša (1–2 km/h)?**  
   GPS sprejemnik izračuna hitrost preko Dopplerjevega efekta s kratko notranjo integracijo (~0,5–1 s), kar pri hitrem pospeševanju povzroči majhen fazni zamik v eno smer, medtem ko ima avtomobilski števec lastno blaženje igle/zaslona. Ob konstantni hitrosti (tempomat) pride do izraza čista kalibracijska razlika `ECE R39`.

---

## 4. Ali je smiselno dodati matematično kalibracijo ali glajenje?

### ❌ Umetna kalibracija (+2 ali +3 km/h): **NE**
* Uradna sekcijska merjenja DARS merijo **dejanski čas prehoda** med portaloma (`v = s / t`).
* Če bi aplikacija umetno prištela `+2` do `+3 km/h`, bi:
  * lažno prikazovala hitrost, ki se ne ujema z dejanskim povprečjem sekcije,
  * različni avtomobili (celo različne pnevmatike ali tlak v gumah) imajo različen over-read, zato univerzalna konstanta ne obstaja.

### ✅ Lahko glajenje samo za prikaz trenutne hitrosti: **DA**
* Uvedli smo lahek, prikazni **`SpeedSmoother`** (`lib/core/utils/speed_smoother.dart`):
  * Eksponentno drseče povprečje (EMA) z `alpha = 0.65`.
  * Mrtva cona (deadband): `< 1.5 km/h -> 0.0 km/h` (prepreči poskakovanje `0–1 km/h` pri stoječem vozilu).
  * Takojšnja inicializacija na prvi veljavni vzorec (brez zakasnitve ob zagonu).
* **Pomembno:** `SpeedSmoother` se uporablja **izključno** za vizualni prikaz *trenutne hitrosti* (levi kartici). **Povprečna hitrost v sekciji** ostaja čista fizikalna formula `v = D / Δt` iz interpoliranih prečkanj vstopnega in izstopnega portala.

### ✅ Uporabniška transparentnost
* V aplikaciji ostaja jasna razlaga (*"Števec ~130 · Zakaj GPS kaže manj?"*), ki uporabniku kratko pojasni razliko med UN ECE R39 števcem in GPS hitrostjo.
