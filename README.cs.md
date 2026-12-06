<div align="center">

# State of War na macOS · Apple Silicon

**Hraj _State of War_ a _State of War: Warmonger_ (Steam) na Macu s M1 / M2 / M3 / M4 — přes Wine a Windows klienta Steamu, bez CrossOveru, bez Parallels, bez virtuálu.**

[![macOS](https://img.shields.io/badge/macOS-14%2B-000000?logo=apple&logoColor=white)](#požadavky)
[![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-M1%E2%80%93M4-555555?logo=apple&logoColor=white)](#požadavky)
[![Wine](https://img.shields.io/badge/Wine-11.0-8B0000?logo=wine&logoColor=white)](https://www.winehq.org/)
[![Steam](https://img.shields.io/badge/Steam-App%20748040-1b2838?logo=steam&logoColor=white)](https://store.steampowered.com/app/748040/)
[![Licence: MIT](https://img.shields.io/badge/Licence-MIT-green.svg)](LICENSE)
[![GitHub stars](https://img.shields.io/github/stars/Thominho/state-of-war-macos?style=social)](https://github.com/Thominho/state-of-war-macos/stargazers)

[Rychlý start](#rychlý-start) · [Co to opravuje](#co-to-opravuje) · [Jak to funguje](#jak-to-funguje) · [Řešení problémů](#řešení-problémů) · [English](README.md)

</div>

---

_State of War_ (2000) a _State of War: Warmonger_ (2003) jsou klasické realtimové strategie od českého studia **Cypron Studios**. Na Steamu se prodávají spolu jako **State of War : Warmonger / 蓝色警戒 (Classic 2000)**, jen pro Windows. Tenhle projekt je rozběhne na Macích s Apple Silicon, **včetně českého dabingu** a **správného textu s diakritikou**.

Jeden skript všechno nastaví a do `~/Applications` přidá dvě normální aplikace:

| Aplikace | Hra | Potřebuje klienta Steamu |
| --- | --- | --- |
| **State of War** | _State of War_ (2000) | ano (Steamworks) |
| **State of War Warmonger** | _State of War: Warmonger_ (2003) | ne |

## Co umí

- 🎮 **Spuštění dvojklikem**: skutečné aplikace `.app` s obalem hry jako ikonou.
- 🖥️ **Celá obrazovka bez okrajů**, přeškálovaná se správným poměrem stran (přes [cnc-ddraw](https://github.com/FunkyFr3sh/cnc-ddraw)).
- 🗣️ **Funguje dabing** (DirectShow → GStreamer).
- 🔤 **Čistý text**, žádné „□“ kostičky za každým řádkem.
- 🔐 **Tvůj vlastní účet a soubory hry**: nic se necrackuje ani neupravuje, soubory hry zůstanou beze změny.
- ✅ **Stahování s kontrolou součtů**, jen z oficiálních zdrojů. Instalátor jde bezpečně spustit znovu.

## Požadavky

- Mac s **Apple Silicon** (vyzkoušeno na M1 Pro s macOS 26) a **Rosetta 2**
- **State of War : Warmonger** ve tvé knihovně na Steamu ([stránka v obchodě](https://store.steampowered.com/app/748040/))
- Zhruba **6 GB** volného místa
- Heslo správce (jednou, kvůli instalaci GStreameru pro dabing)

## Rychlý start

```bash
softwareupdate --install-rosetta --agree-to-license   # pokud ještě nemáš Rosettu 2
git clone https://github.com/Thominho/state-of-war-macos.git
cd state-of-war-macos
./install.sh
```

Instalátor tě provede jen dvěma kroky, kde musíš něco udělat sám:

1. **Přihlásit se do Steamu** v okně Windows Steamu, které se otevře (QR kódem z mobilní aplikace Steam, nebo heslem).
2. **Zadat heslo k Macu** při instalaci GStreameru.

Pak spusť **State of War** nebo **State of War Warmonger** z `~/Applications`.
Při úplně prvním spuštění odsouhlas v okně Steamu licenční podmínky hry. Steam pak sám doinstaluje Visual C++.

> [!TIP]
> Aplikace si přetáhni do Docku. Jazyk hry se řídí jazykem macOS (čeština → český text i dabing).

## Co to opravuje

Každý z těchto problémů se objeví, když steamovou verzi pustíš v čistém Wine na macOS:

| Příznak | Příčina | Oprava |
| --- | --- | --- |
| Okno Windows Steamu je **černé** | rozhraní Steamu (Chromium) potřebuje pod Wine na macOS `--in-process-gpu` | malá proxy `winmm.dll`, která přepínač přidá jen pro `steamwebhelper.exe` ([podrobnosti](steamfix/README.md)) |
| Steam **zamrzne a ukončí se** („BMainLoop stalled“) | automatické hledání proxy se ptá na `wpad.local`, což na macOS trvá 10 s na dotaz | vypnuté automatické hledání proxy (přímé připojení) |
| Hra **padá**, visí na úvodní obrazovce nebo bliká | vlastní cesty DirectDraw ve Wine (OpenGL / GDI / Vulkan) na macOS selhávají | [cnc-ddraw](https://github.com/FunkyFr3sh/cnc-ddraw) s OpenGL vykreslováním |
| **Kostičky (□)** za každým textem | hra kreslí i ukončovací nulový znak řetězce a písma z macOS z něj udělají `.notdef` | kopie písem Times New Roman / Tahoma / Arial s prázdným `.notdef`, jen uvnitř prostředí Wine |
| **Bez dabingu** | řeč se přehrává přes DirectShow a ten ve Wine potřebuje GStreamer | oficiální GStreamer runtime |
| Potíže se Steam overlayem | overlay se věší do vykreslování | overlay je pro obě hry vypnutý |

## Jak to funguje

```mermaid
flowchart TD
    A["State of War.app"] --> B["launch.sh"]
    B --> C["Windows klient Steamu<br/>(Wine, -silent)"]
    C --> D["State of War.exe"]
    W["State of War Warmonger.app"] --> X["launch-direct.sh"] --> Y["State of War Warmonger.exe"]
    D & Y --> E["cnc-ddraw → OpenGL → Metal"]
    D & Y --> F["řeč přes DirectShow → GStreamer"]
    D & Y --> G["text přes GDI → opravená písma"]
```

Všechno je uložené v `~/Library/Application Support/State of War macOS/`:

```
wine/        Wine 11.0 (build WineHQ pro macOS od Gcenx)
prefix/      prostředí Windows se Steamem a hrou
launch.sh    spustí Steam + State of War, po odchodu ze hry Steam ukončí
launch-direct.sh  spustí Warmonger napřímo
downloads/   stažené soubory
```

<details>
<summary><b>Kroky instalátoru</b> (každý jde spustit i samostatně: <code>./install.sh &lt;krok&gt;</code>)</summary>

| Krok | Co dělá |
| --- | --- |
| `check` | macOS, Apple Silicon, Rosetta 2, místo na disku |
| `wine` | stáhne Wine 11.0 (s kontrolou součtu) |
| `prefix` | vytvoří prostředí Wine |
| `steam` | nainstaluje Windows klienta Steamu (oficiální instalátor od Valve) |
| `steamfix` | oprava černého okna, vypnutí hledání proxy, spouštěče |
| `login` | spustí Steam, aby ses mohl přihlásit |
| `game` | nechá Steam stáhnout State of War (app 748040) |
| `cncddraw` | nainstaluje a nastaví cnc-ddraw 7.1 do obou her |
| `fonts` | vytvoří opravené kopie písem |
| `gstreamer` | nainstaluje GStreamer 1.28.6 (s kontrolou součtu, zeptá se na heslo) |
| `apps` | vytvoří obě aplikace v `~/Applications` |

Proměnné prostředí: `WG_ROOT` (složka instalace), `WG_APPS_DIR` (složka aplikací), `WG_FORCE=1` (znovu vytvořit aplikace).

</details>

## Řešení problémů

<details>
<summary><b>Okno Steamu zůstává černé</b></summary>

Zavři ho a spusť `./install.sh steamfix login`. První start Steamu stahuje zhruba 300 MB aktualizací a přihlášení se může objevit až po pár minutách.

</details>

<details>
<summary><b>Po otevření aplikace se nic nestane</b></summary>

Podívej se do `~/Library/Logs/State of War.log`. Steam možná čeká na licenční podmínky nebo aktualizaci, tak jeho okno vytáhni dopředu (Cmd+Tab → „wine“). Pokud Steam běží z dřívějška, spouštěč ho sám restartuje.

</details>

<details>
<summary><b>Nejde dabing</b></summary>

Zkontroluj, že existuje `/Library/Frameworks/GStreamer.framework`, jinak spusť `./install.sh gstreamer`. Ve hře ověř, že je zapnutý _Možnosti → zvuk → hlas_.

</details>

<details>
<summary><b>Chci angličtinu místo jazyka systému</b></summary>

Hra bere jazyk z nastavení systému. Spusť spouštěč s jiným jazykem, třeba `LANG=en_US.UTF-8` v `launch.sh`, nebo ho přepni v možnostech hry, pokud to tvoje verze nabízí.

</details>

<details>
<summary><b>Odinstalace</b></summary>

```bash
rm -rf ~/"Library/Application Support/State of War macOS" \
       ~/Applications/"State of War.app" ~/Applications/"State of War Warmonger.app"
# volitelně, pokud ho nepoužívá nic jiného:
sudo rm -rf /Library/Frameworks/GStreamer.framework
```

</details>

## Časté otázky

**Potřebuji CrossOver, Whisky, Parallels nebo virtuál?** Ne. S opravami výše stačí čisté Wine.

**Odstraňuje se tím DRM nebo upravuje hra?** Ne. Přihlásíš se vlastním účtem Steamu, Steam hru stáhne a soubory hry zůstanou beze změny. Projekt jen přidá vedle hry náhradu DirectDraw a nastaví Wine.

**Bude to fungovat na Macu s Intelem?** Nejspíš ano, ale vyzkoušené je to jen na Apple Silicon.

**A jiné hry ve Wine?** Spouštěče jsou obecné (`launch.sh <AppID> <exe> <Název>`) a opravy Steamu pomůžou jakékoli Windows hře ze Steamu ve Wine na macOS.

## ⭐ Pomohlo ti to?

Pokud ti díky tomu State of War na Macu jede, **dej repozitáři hvězdičku**. Pomůžeš tím ostatním hráčům s Macem ho najít. Díky! 🙏

Narazil jsi na problém, nebo ti to běží na jiném Macu? [Založ issue](https://github.com/Thominho/state-of-war-macos/issues), každá zpětná vazba se hodí.

## Poděkování a licence

- Tento repozitář: [MIT](LICENSE)
- [Wine](https://www.winehq.org/) (LGPL), buildy pro macOS od [Gcenx](https://github.com/Gcenx/macOS_Wine_builds), stahuje instalátor
- [cnc-ddraw](https://github.com/FunkyFr3sh/cnc-ddraw) od FunkyFr3sh (MIT), stahuje instalátor
- [GStreamer](https://gstreamer.freedesktop.org/) (LGPL), stahuje instalátor
- Steam je ochranná známka společnosti Valve. _State of War_ © Cypron Studios. Projekt není spojen s Valve ani Cypron Studios.

<sub>Klíčová slova: State of War Mac, State of War macOS, State of War Warmonger Mac, 蓝色警戒 Mac, Cypron Studios, česká hra, český dabing, Apple Silicon, M1, M2, M3, M4, MacBook, Wine, Steam na Macu, klasická RTS, retro hry, cnc-ddraw, GStreamer.</sub>
