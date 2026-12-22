# Tempo website brief

## Project description

Tempo is a mobile driving aid by AMS Solutions for iOS and Android. A driver starts a session manually and sees their current GPS speed. When Tempo detects entry into a supported motorway section in the correct direction and receives reliable positioning, it can also estimate average speed using the section length and elapsed time. With alerts enabled, Tempo can issue local section notifications. Completed measurements appear in a local history the driver can clear. The app has an offline demo that uses a fictional route.

**Public description in Slovenian**

Tempo je informativni vozniški pripomoček za iOS in Android. Med vožnjo prikazuje trenutno GPS-hitrost, na podprtih avtocestnih odsekih pa tudi oceno povprečne hitrosti. Zaključene meritve shrani v zgodovino na telefonu. Tempo lahko preizkusite v predstavitveni vožnji brez dovoljenja za lokacijo.

## Prompt for Claude Code

Build a responsive product page for **Tempo**, a mobile app by **AMS Solutions**. Use the existing website framework, navigation, typography and components. Use the existing Tempo route if present. Otherwise add a `/tempo` page. Write all public-facing copy in Slovenian. Use the description and copy below. Deliver the page and its legal links in the website codebase.

### Product facts

- **Platforms:** iOS 17 and later, Android 10 and later. The source Flutter app has an internal test build. Use App Store and Google Play buttons only when you have verified public listing URLs for Tempo. Until then, use **Kako deluje** as the main link and point it to the relevant section of the page.
- **Live drive:** The user grants precise location and manually starts a drive. Tempo displays current GPS speed during an active session when a usable reading is available. Section averages require correct direction, a supported section and reliable GPS. A drive can continue while the screen is locked. The driver can stop it in the app.
- **On-device processing:** Tempo uses on-device calculations and no user account. It keeps up to 200 completed measurements in local history, without storing a raw GPS track. Users can delete history. Tempo does not send drive measurements to AMS Solutions or use in-app analytics for driving data. Use the supplied privacy policy for details on device backups and support.
- **Offline demo:** The in-app demo uses a fictional route and requires no location permission. Refer to it as a feature inside the app. A website illustration or screenshot can be marked **Primer prikaza**.
- **Purpose and limits:** Use **informativni vozniški pripomoček** and **ocena povprečne hitrosti**. Explain that GPS conditions can affect the display and that drivers should follow traffic signs and road conditions. Describe coverage as Tempo's own measurement support. Avoid claims of official affiliation, enforcement coverage, guaranteed alerts, exact readings or protection from fines. Automatic drive detection and vehicle-screen integrations are outside the public feature list.

### Page content

1. **Hero.** Use **»Trenutna in povprečna hitrost med vožnjo«** with the subheading **»Tempo prikazuje trenutno GPS-hitrost in na podprtih avtocestnih odsekih izračuna oceno povprečne hitrosti. Meritve obdeluje na telefonu, brez uporabniškega računa.«** Show a current Tempo screenshot if provided. Use a simple labeled illustration if a screenshot is unavailable.
2. **Kako deluje.** Use three steps. **»Začni vožnjo«** explains the manual start and precise location. **»Spremljaj hitrost«** explains the current display and average on supported sections. **»Poglej rezultate«** explains that completed section measurements appear in local history.
3. **Podprti odseki.** Read the latest `assets/data/catalog.json` from the Tempo repository if available. Use `measurementEnabled` and the direction on each entry. The current snapshot is below. Label the statuses **»Merjenje omogočeno«** and **»Merjenje začasno izklopljeno«**. Below the list, use **»Na odsekih z začasno izklopljenim merjenjem je prikaz trenutne GPS-hitrosti še vedno na voljo.«** Include **© OpenStreetMap contributors** with a link to https://www.openstreetmap.org/copyright if you show the catalog.
4. **Zasebnost in predstavitvena vožnja.** Explain local history, deletion and the fictional demo. A short FAQ can answer **»Ali potrebujem račun?«**, **»Zakaj ni prikazana povprečna hitrost?«** and **»Ali lahko izbrišem zgodovino?«**.
5. **Footer.** Include **Politika zasebnosti**, **Pogoji uporabe** and **info@amssolutions.biz**. Use the text in `docs/legal/privacy-policy.sl.txt` and `docs/legal/terms-of-service.sl.txt` verbatim on the legal pages. Preserve the legal headings, paragraphs and links.

### Current direction coverage

| Road | Section | Direction | Status in Tempo |
| --- | --- | --- | --- |
| A1 | Logatec–Vrhnika | Ljubljana | Enabled |
| A2 | Ljubljana Brod–Vodice | Kranj | Enabled |
| A1 | Podmilj–Ločica (Trojane) | Maribor | Paused while the exit portal is verified |
| A2 | Grosuplje–Višnja Gora | Novo mesto | Paused while the entry portal is verified |

### Brand assets and implementation

Use the supplied Tempo PNGs from the app repository. Copy the chosen asset to the website's existing static asset directory if the repositories are separate.

- `assets/images/tempo_logo.png` is the primary app icon.
- `assets/images/tempo_logo_dark.png` is the variant used in dark mode.
- `assets/images/tempo_logo_light.png` is the variant used in light mode.
- Each PNG is 1024 × 1024 with an opaque background. Use the dark or light variant that matches the surrounding UI and give the logo an appropriate accessible name.

Keep the page legible on mobile with strong contrast, clear headings and visible keyboard focus. Follow the existing website's routing for the legal pages and use working relative links. Review the finished page at mobile and desktop widths and confirm that the legal links and primary call to action work.
