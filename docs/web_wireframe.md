# Wireframe spletne strani — TEMPO

**Faza 1:** Podstran na obstoječi spletni strani **AMS d.o.o.** (npr. `ams-[domena].si/tempo`).  
**Faza 2:** Samostojna domena (npr. `tempo.si`) z enako modularno strukturo in samo zamenjano glavo strani.

Interaktivni HTML wireframe (s preklopom *Faza 1 ↔ Faza 2*): [tempo-subpage-wireframe.html](../web/wireframe/tempo-subpage-wireframe.html)  
Pravni dokumenti: [privacy-policy.html](../web/legal/privacy-policy.html), [terms-of-service.html](../web/legal/terms-of-service.html)

---

## Arhitektura strani (od zgoraj navzdol)

1. **Glava + drobtinice (Faza 1)**  
   * Obstoječa AMS navigacija (`Domov`, `Rešitve`, **`TEMPO`**, `O nas`, `Kontakt`).
   * Breadcrumb: `AMS d.o.o. / Rešitve / TEMPO`.
   * V Fazi 2 se zamenja s preprosto navigacijo za TEMPO (`Kako deluje`, `Odseki`, `Zasebnost`, `FAQ`, `Prenesi`).
2. **Hero sekcija**  
   * Jasna vrednost: *»Sekcijsko merjenje hitrosti brez stresa in brez oblaka.«*
   * Primarna gumba: **App Store** in **Google Play**.
   * Vizualni prikaz aplikacije z novo **dvojno razporeditvijo hitrosti** (levo trenutna, desno povprečna, spodaj dinamični rdeči izračun pri prekoračitvi).
   * 3 kratke oznake zaupanja: lokalna obdelava, brez računa, lokalna zgodovina.
3. **Kako deluje (3 koraki)**  
   * 1. Samodejna zaznava vstopa (usmerjeni portali A1/A2).
   * 2. Dvojni prikaz hitrosti + dinamični izračun za povratek v omejitev.
   * 3. Lokalni povzetek brez strežnika.
4. **Pokriti uradni odseki DARS (2×2 kartice)**  
   * A1 Podmilj – Ločica (Trojane), smer Maribor, 11,8 km, 100 km/h (predori).
   * A1 Logatec – Vrhnika, smer Ljubljana, 7,2 km, 130 km/h.
   * A2 Ljubljana Brod – Vodice, smer Kranj, 6,8 km, 130 km/h.
   * A2 Grosuplje – Višnja Gora, smer Novo mesto, 5,2 km, 100 km/h.
5. **Zasebnost in lokalna zgodovina**  
   * Poudarek na 100 % lokalni obdelavi, skladnosti z GDPR/ZVOP-2 in brisanju zgodovine z enim klikom.
6. **FAQ**  
   * Zakaj GPS kaže 2–3 km/h manj kot avtomobilski števec (UN ECE R39).
   * Delovanje v predorih na Trojanah.
   * Kako deluje lokalna zgodovina voženj.
7. **Noga strani**  
   * Povezave na `Politika zasebnosti`, `Pogoji uporabe`, kontakt podpore in avtorske pravice AMS d.o.o.

## Pred objavo na AMS spletni strani
* V [privacy-policy.html](../web/legal/privacy-policy.html) in [terms-of-service.html](../web/legal/terms-of-service.html) zamenjati označena polja `[NASLOV SEDEŽA]`, `[MATIČNA ŠT.]`, `[DAVČNA ŠT.]` in `[E-POŠTA]`.
* Povezati App Store / Google Play gumbe na dejanske povezave ob objavi aplikacije.
