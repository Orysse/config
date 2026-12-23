# Retour aux outils standard : niri, waybar, fuzzel, mako, et le poster de l'album

*   **Auteur :** Abel Chartier
*   **Statut :** Implemented, 2026-12-08 (S0 à S7). Écarts à la spec : swaylock gardé au lieu de hyprlock (3.5, 6.1) ; pas de tap sur `Mod` seul pour l'overview (absent de niri 26.04) ; menu musique `Mod+Shift+M` et espace nommé `music` non faits. Design figé sur maquette ; points non vérifiés listés en fin de document.
*   **Date :** 2026-12-08
*   **Sources :** session de design du 2026-12-08 (maquette HTML `/tmp/desk-mock`, non versionnée), capture de l'ancien bureau `.github/screenshot.jpg` (retirée, voir l'historique git), `docs/laptop-platine.md` (retiré, voir l'historique git et la branche `platine-v2`) (spec de Platine, remplacée par celle-ci), historique git (modules supprimés par Platine).
*   **Config concernée :** `/home/abel/config`, flake NixOS du laptop `thinkpad`, branche `main`. Platine v2 reste intact sur la branche `platine-v2`. Mêmes règles que les specs précédentes : une génération par étape, `nixos-rebuild build`, `test`, puis `switch` ; `git add -N` pour tout nouveau fichier ; travail non commité de l'auteur jamais embarqué (`git add -p`). Les chemins sont relatifs à ce dossier.

--------------------------------------------------------------------------------

## 1. Décision

Platine (shell Quickshell, environ 12 000 lignes de QML, de shell et de Rust) remplace une dizaine d'outils standard par du code maison. Le propriétaire juge que le coût d'entretien n'est plus justifié. Le bureau revient à des outils standard composés par configuration, sur le compositeur actuel (niri). Une seule idée de Platine est conservée : **le poster de l'album en cours comme fond d'écran**.

Principes retenus pendant la session de design :

1. **Clavier d'abord, terminal d'abord.** Rien n'est cliquable dans la barre ; tout se pilote au clavier.
2. **Pas d'information inutile.** Pas de titre de fenêtre, pas de compteur de ressources.
3. **Composer, ne pas écrire.** Chaque fonction est assurée par un outil packagé dans nixpkgs et configuré ; le code maison se limite à des scripts courts (sélecteurs fuzzel, focus-or-spawn, poster).
4. **Le design de l'ancien bureau Everforest** (avant Platine) sert de référence : cadre de focus épais, terminal translucide sur un poster musical, barre plate en bas.

## 2. Arbitrages pris

| Sujet | Décision | Écarté |
| --- | --- | --- |
| Compositeur | niri (conservé) | retour à sway |
| Palette | **Everforest Dark Medium**, accent vert (`_palette.nix` de `f1e0bff`) | Rosé Pine Main (palette de Platine) |
| Code de Platine | **supprimé de `main`** ; l'historique et `platine-v2` le conservent | désactivé dans l'arbre ; garder le lecteur seul |
| Barre | waybar en bas, variante « S1 stepped » (3.3) | barre latérale ; puces flottantes ; barre en haut |
| Fond d'écran | poster de l'album ; **dernier album conservé** quand rien ne joue | fond uni ; image fixe |
| Accent | vert fixe | accent qui suit l'album |
| Client musique | **Supersonic** (4) | Feishin (Electron, pas de CLI) ; moteur mpv maison |
| Menus | fuzzel pour le lanceur et tous les menus | rofi ; terminal flottant |
| Verrouillage | swaylock existant, déjà patché pour lire l'empreinte en parallèle du mot de passe (`modules/features/swaylock/fingerprint.patch`) | hyprlock (dépendance nouvelle sans gain) |
| Veille | swayidle conservé (`modules/features/session`) | hypridle |
| OSD | wob, restauré depuis l'historique | swayosd (dépendance nouvelle sans gain) |

## 3. Design

### 3.1 Palette et typographie

* **Couleurs :** Everforest Dark Medium, seule source `modules/system/systemTheme/_palette.nix`, restauré depuis `f1e0bff` (`bg0 #2d353b`, `bg1 #343f44`, `bg2 #3d484d`, `bg3 #475258`, `fg #d3c6aa`, `grey0/grey/grey2`, `red #e67e80`, `orange #e69875`, `yellow #dbbc7f`, `green #a7c080`, `aqua #83c092`, `blue #7fbbb3`, `purple #d699b6`, 16 couleurs ANSI de `kitty-themes everforest_dark_medium`). Ajouter `bg4 = "4f585e"` et `bgDim = "232a2e"` (workspace vide, texte sur le bloc vert).
* **Règle d'usage :** les valeurs sont toujours en `fg` ; les libellés secondaires en `grey`/`grey2` ; la couleur sert aux icônes et aux états ; `red` et `orange` sont réservés aux alertes (batterie faible, DND).
* **Polices :** IBM Plex Mono partout (texte), IosevkaTerm Nerd Font pour les icônes et les séparateurs. Hanken Grotesk (Platine) est retiré.
* **Formes :** coins carrés (0 px), gaps de 4 px.

### 3.2 Fenêtres (niri)

* Cadre de focus **4 px vert** (`focus-ring`), pas de bordure sur les fenêtres inactives.
* **kitty translucide** (≈ 0.80) avec flou niri (règle existante dans `config.kdl`) ; navigateur opaque.
* fuzzel et mako translucides (≈ 0.85) avec flou (`layer-rule` + `background-effect`).
* `center-focused-column "on-overflow"`, `always-center-single-column`.

### 3.3 Barre : waybar, variante « S1 stepped »

Barre continue de 28 px en bas, fond `bg0`. Deux ailes en dégradé de gris vers les bords de l'écran, séparées par des coupes obliques Nerd Font (`` côté gauche, `` côté droit, toutes penchées dans le même sens) :

```
[ ] [1 ■2 3 4] [󰝚 Khruangbin  María También  1:42]          [󰖂 srs 󰖩 eduroam] [󰕾 62% 󰂁 81%] [14:32 󰃭 Tue 8 Dec]
 bg3     bg2                 bg1                        bg0          bg1               bg2               bg3
```

| Module | Contenu | Détails |
| --- | --- | --- |
| `custom/nix` | logo NixOS en vert | capuchon gauche, fond `bg3` |
| `niri/workspaces` | numéros | focus : bloc plein `green` sur texte `bgDim` ; occupé : `grey2` ; vide : `bg4` |
| `mpris` | icône, artiste, titre, position | pause : icône pause, texte atténué ; masqué si aucun lecteur |
| `custom/wireguard` | nom du tunnel actif | masqué si aucun `wg-quick-*` actif ; icône `purple` |
| `network` | SSID | icône `aqua` ; `offline` en `red` si déconnecté |
| `wireplumber` | volume % | icône `blue` |
| `battery` | % | icônes par niveau (`format-icons`), `yellow` ; `red` sous 10 % |
| `custom/dnd` | `dnd` | visible seulement si mako est en mode do-not-disturb ; `orange` |
| `clock` | `HH:MM`, icône, `Tue 8 Dec` | capuchon droit, fond `bg3` ; calendrier en infobulle |

Aucun `on-click`. La variante « S2 bands » (une teinte par aile, séparateurs fins ``) reste le repli si S1 fatigue à l'usage.

### 3.4 Menus : fuzzel

Boîte centrée, coins carrés, fond `bg1` à 0.85 avec flou, bordure 1 px `bg3`, sélection `bg2`, lettres trouvées en `fg` et en `green` sur la ligne sélectionnée. Pas d'icônes dans les menus dmenu.

| Menu | Touche | Implémentation |
| --- | --- | --- |
| Lanceur | `Mod+D` | `fuzzel` |
| Fenêtres | `Mod+Space` | `niri msg --json windows` → fuzzel → `focus-window --id` (id dans la ligne, pas de grep sur le titre) |
| Presse-papiers | `Mod+V` | cliphist (module existant) |
| Sortie audio | `Mod+A` | `wpctl status` → fuzzel → `wpctl set-default` (ids wpctl uniquement) ; entrées `mute`, `mixer…` |
| Wi-Fi | `Mod+Shift+W` | `nmcli` → fuzzel → connexion ; entrée `turn wifi off` |
| Historique des notifications | `Mod+Shift+N` | `makoctl history` → fuzzel ; `restore last`, `dismiss all`, copie d'une entrée |
| Session | `Mod+Shift+E` | lock / suspend / log out / reboot / power off |
| Nommer l'espace | `Mod+Shift+P` | `niri msg action set-workspace-name` |
| Musique | `Mod+Shift+M` | CLI de Supersonic (4.3) |

Point de départ : `modules/features/fuzzel` et `modules/features/menus`, supprimés par `6ad1fb1`, restaurés depuis `6ad1fb1^`.

### 3.5 Notifications, OSD, verrouillage, greeter

* **mako** (restauré depuis `6126097^`) : coin haut droit, fond `bg1` à 0.85, bordure 1 px `bg3`, `red` si critique, 5 s, 3 visibles, `group-by=app-name,summary`, mode `do-not-disturb` (`invisible=1`) basculé par `Mod+Shift+B`, historique conservé.
* **wob** (restauré depuis `c1baf2a^`) : volume et luminosité, aux couleurs de la palette ; les scripts `osd-volume` / `osd-brightness` de Platine sont remplacés par ceux de wob.
* **swaylock** (module existant) : fond = poster flouté (`--image`), couleurs de la palette, empreinte en parallèle du mot de passe (patch existant, PAM inchangé).
* **Greeter :** tuigreet, noir et blanc comme GRUB, restauré depuis `8538907^` (`modules/features/greetd`).

### 3.6 Fond d'écran : le poster

* À chaque changement d'album, un script suit `playerctl --follow metadata` (`mpris:artUrl`, artiste, album, année) et produit avec ImageMagick : la pochette très floutée et assombrie, un grain baké (≈ 6 %), la pochette nette et le titre dans un coin.
* `awww` affiche l'image avec un fondu ; une `layer-rule` niri `place-within-backdrop true` le garde immobile dans l'overview.
* Quand rien ne joue, le dernier poster reste affiché. Au premier démarrage sans poster, fond uni `bg0`.
* Point de départ possible : `modules/features/music-wall` (supprimé par `f333007`), à relire.
* swaylock réutilise le même fichier.

## 4. Musique : Supersonic

### 4.1 Pourquoi

Seuls Supersonic et Feishin couvrent Navidrome, AutoDJ, MPRIS et sont packagés. Supersonic est natif (Go/Fyne, Wayland natif depuis 0.22.0), joue par libmpv (sans pertes, mode exclusif optionnel), a un « Autoplay » sur les morceaux similaires et une radio par morceau ou par artiste, et expose une CLI et une IPC qui permettent un lanceur fuzzel. Feishin est écarté : Electron, pas de CLI, et un `audio-samplerate` forcé observé dans un rapport de bug.

### 4.2 Bit-perfect

PipeWire suit déjà le débit du flux (commit `0e1dd81`). Côté Supersonic, à vérifier et à fixer : ReplayGain désactivé, volume logiciel à 100 %, aucun `audio-samplerate` imposé, lecture sans pertes active. Vérification à l'écoute de fichiers 44.1, 96 et 192 kHz avec `pw-top` (le débit du nœud doit suivre le fichier).

### 4.3 Intégration

* Démarrage rapide : `Mod+P` focus-or-spawn sur Supersonic ; `Mod+Shift+M` ouvre un menu fuzzel qui cherche un album ou un morceau et le lance par la CLI.
* Barre, touches média (`allow-when-locked`) et poster passent par MPRIS : rien ne dépend du client.
* **Thème :** fichier de thème Supersonic généré depuis `_palette.nix` (fonds `bg0`/`bg1`, texte `fg`, primaire `green`), IBM Plex Mono.
* **Identifiants :** le mot de passe Navidrome ne doit pas être écrit en clair dans un fichier persistant. Vérifier le stockage de Supersonic (Secret Service ou fichier) ; s'il écrit en clair, ne pas persister le fichier et le régénérer depuis le secret sops existant (`api/navidrome`).
* **Persistance (impermanence) :** configuration et cache de Supersonic sous `~/.config/supersonic` et `~/.cache/supersonic`, à déclarer après vérification des chemins.

## 5. Clavier (niri)

| Touche | Action | Nouveau |
| --- | --- | --- |
| `Mod+Return` | nouveau terminal | |
| `Mod+T` / `Mod+W` / `Mod+P` | kitty / Firefox / Supersonic : focus si ouvert, lance sinon, revient en arrière si déjà focus | oui |
| `Mod` seul (relâché) | overview | oui |
| `Mod+Tab` | fenêtres récentes | |
| ``Mod+` `` | fenêtres de la même application | oui |
| `Mod+R` / `Mod+F` / `Mod+Shift+F` | largeur prédéfinie / maximiser la colonne / plein écran | |
| `Mod+Ctrl+F` | étendre la colonne à la largeur libre | oui |
| `Mod+G` | colonne en onglets | oui |
| `Mod+,` / `Mod+.` | absorber / expulser une fenêtre | |
| `Mod+Shift+V` / `Mod+Ctrl+V` | flottante ↔ tuilée / basculer le focus flottant ↔ tuilé | oui (`Ctrl+V`) |
| `Mod+X` | verrouiller, `allow-inhibiting=false` | oui (attribut) |
| `Mod+S` / `Print` | capture d'une zone / de l'écran, presse-papiers seulement (`write-to-disk=false`) | oui (attribut) |
| `Mod+N` / `Mod+Shift+N` / `Mod+Shift+B` | fermer la notification / historique / DND | `Shift+N` change |
| `Mod+[ \ ]` et touches média | précédent / lecture-pause / suivant, aussi verrouillé | |
| Menus | voir 3.4 | |

Retirés : `Mod+B` (feuille), mode calme, `Mod+Shift+X` (swaylock de secours, devenu le verrou principal), les fermetures du lecteur Platine sur `Mod+1…9`.

**Règles de fenêtre :** Picture-in-Picture et boîtes de dialogue flottantes ; Supersonic sur un espace nommé `music` ; largeurs par défaut par application si besoin.

## 6. Retrait de Platine : inventaire

| Fichier | Changement |
| --- | --- |
| `modules/features/platine/` | supprimé |
| `modules/system/desktop/default.nix` | retirer `platine` ; ajouter `waybar`, `fuzzel`, `menus`, `mako`, `wob`, `poster`, `supersonic` |
| `modules/features/niri/config.kdl`, `default.nix` | retirer les appels `@quickshell@`, les includes `/run/user/1000/platine/*.kdl`, la `layer-rule` `platine-wall` ; nouveaux binds (5), règles, focus 4 px |
| `modules/features/kitty/default.nix` | retirer l'include `/run/user/1000/platine/kitty.conf` ; le socket de contrôle distant reste coupé |
| `modules/features/session/default.nix` | commande de verrouillage de swayidle : `swaylock -f` ; polkit-gnome, logind et upower repris de Platine |
| `modules/features/greetd/default.nix` | tuigreet à la place de `platine-greeter` |
| `modules/system/core/user.nix` | retirer les tmpfiles `%t/platine` |
| `modules/system/core/default.nix` | `quickshell` retiré de la liste de priorité ; `vivid-platine.yml` renommé `vivid-everforest.yml` |
| `modules/system/impermanence/default.nix` | retirer `/var/lib/platine-greeter` ; ajouter les chemins de Supersonic et du poster |
| `modules/features/{starship,btop}`, `systemTheme` | palettes nommées `platine` renommées `everforest` |
| PAM, logind, gpg-agent, upower, secret `api/navidrome` | services `platine-lock*` retirés ; PAM de swaylock inchangé ; bouton d'alimentation rendu à niri (menu session) ; pinentry de Platine remplacé (6.1) ; upower conservé (batterie de waybar) ; secret conservé seulement si 4.3 en a besoin |

### 6.1 Remplacements des invites

* **YubiKey (gpg-agent) :** `pinentry-gnome3`. Le `pinentry-curses` d'avant Platine échoue sans `GPG_TTY` (constaté : « Inappropriate ioctl for device ») et hors terminal.
* **polkit :** `polkit-gnome`, comme avant Platine.

## 7. Plan par générations

Chaque génération : `nixos-rebuild build`, `test`, vérification à l'écran, `switch`, commit.

| | Contenu | Vérification |
| --- | --- | --- |
| **S0** | Palette Everforest restaurée ; kitty, nvim, tmux, starship, btop, vivid, fuzzel, GTK repassés en Everforest | contrastes et rendu de nvim/kitty conformes à la capture d'avant Platine |
| **S1** | Retrait de Platine (6) ; waybar, fuzzel, menus, mako, wob et tuigreet d'avant Platine restaurés (le bureau reste utilisable) ; menu session ; swaylock conservé ; pinentry et polkit (6.1) | connexion, verrouillage mot de passe et empreinte, suspend, invite YubiKey |
| **S2** | waybar S1 (3.3) | rendu comparé à la maquette ; joints des séparateurs ; états (pause, batterie 9 %, DND, VPN) |
| **S3** | fuzzel + menus (3.4) | chaque menu ouvert et utilisé une fois |
| **S4** | mako + wob (3.5) | notification critique, groupage, DND, historique ; OSD volume et luminosité |
| **S5** | niri : binds (5), focus-or-spawn, règles, overview au tap, center-on-overflow, flou des layers | chaque nouveau bind essayé |
| **S6** | Poster (3.6) : script, awww, layer-rule, fond de swaylock | changement d'album, redémarrage (dernier poster), overview |
| **S7** | Supersonic : thème, bit-perfect (4.2), identifiants, persistance, menu musique | `pw-top` à 44.1/96/192 kHz ; aucun mot de passe en clair dans un chemin persistant |
| **S8** | Ménage : `docs/laptop-platine.md` marqué « Superseded », mémoire et README mis à jour | |

## 8. Dépendances

Retirées : `quickshell`, `platine`, `platine-greeter`, `platine-pinentry`, `osd-volume`, `osd-brightness`, `hanken-grotesk`, `mpvScripts.mpris` (lecteur Platine).

Revenues (déjà utilisées avant Platine) : `waybar`, `fuzzel`, `mako`, `wob`, `tuigreet`.

Nouvelles, à valider :

| Paquet | Version (nixpkgs) | Raison |
| --- | --- | --- |
| `awww` | 0.12.1 | fond avec fondu pour le poster |
| `imagemagick` | 7.1.2-36 | génération du poster |
| `supersonic` | 0.22.1 | client Navidrome |
| `pinentry-gnome3` | variante de `pinentry` | invite YubiKey graphique (6.1) |

## 9. Sécurité

* **Entrées non fiables, à relire avant merge.** Le script du poster lit des métadonnées MPRIS (titres, `artUrl`) et décode des images venues du serveur : la chaîne de traitement doit citer toutes les variables, n'accepter que `file://` ou l'URL du serveur Navidrome connu, refuser les chemins hors du cache, et rendre le texte via des fichiers (`-annotate @file`) plutôt que dans la ligne de commande. ImageMagick décode des formats nombreux : restreindre les codecs (politique `policy.xml` limitée à JPEG/PNG/WebP) et lancer le script en service utilisateur avec durcissement systemd (`ProtectSystem`, `PrivateNetwork` si l'image est déjà en cache, `NoNewPrivileges`).
* **Authentification.** PAM inchangé (swaylock et son patch d'empreinte conservés) ; seuls pinentry et l'agent polkit changent (6.1).
* **Identifiants Navidrome.** Voir 4.3 : pas de mot de passe en clair dans un chemin persistant.
* **kitty.** `allow_remote_control no` conservé.
* **Presse-papiers.** cliphist inchangé ; l'historique fuzzel des notifications peut afficher des contenus sensibles, il reste local et non persistant.

## 10. Non vérifié

* Joints de 1 px possibles entre les séparateurs Nerd Font et les segments dans waybar.
* Icône dédiée aux espaces **vides** dans le module `niri/workspaces` de waybar.
* `on-scroll` et état « paused » du module `mpris` ; repli : module `custom` sur `playerctl`.
* Flou de kitty translucide sous niri 26.04 ; flou des layers fuzzel et mako.
* `place-within-backdrop` appliqué à la surface d'awww.
* Supersonic : noms exacts des options Autoplay, ReplayGain et volume ; fonctionnement du mode exclusif sur PipeWire ; syntaxe de la CLI (`--search-track`, `-play-track-by-id`) ; format du fichier de thème ; stockage du mot de passe.
