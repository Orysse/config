# Platine lecteur : le shell comme client Navidrome, mpv comme moteur headless

*   **Auteur :** Abel Chartier
*   **Statut :** Superseded le 2026-12-08 par `docs/laptop-stock.md` (Platine retiré de `main`, conservé sur la branche `platine-v2`).
*   **Config concernée :** `/home/abel/config`, laptop `thinkpad`. Suite de `docs/laptop-platine.md`.

## Pourquoi

Feishin est un client Electron : un Chromium entier (300 à 500 Mo) pour jouer du son et tenir une file. Le shell parle déjà directement à Navidrome (morceau en cours, pochettes, paroles, liste d'albums) et dessine déjà la lecture (fil, feuille, lock, mode musique). Il manque le moteur et la file. Le seul usage de Feishin qui retient est son **AutoDJ** : quand la file se vide, il la remplit avec des morceaux proches.

## Objectifs

1. Un moteur de lecture sans interface : `mpv --idle`, piloté par sa socket IPC, vu par le reste du bureau en MPRIS.
2. Le shell comme client : parcourir (albums, artistes, recherche), lancer, file d'attente, playlists, favoris, scrobbling.
3. **AutoDJ** : la file se remplit seule avec des morceaux proches de celui en cours.
4. Rien ne change pour le fil, la feuille, le lock et le mode musique : ils lisent MPRIS.

**Cible : un lecteur complet entièrement au clavier, dans le langage du shell** (feuilles, fil, Hanken et Plex Serif, ressort unique). La souris reste possible, jamais nécessaire.

Hors périmètre : lecture hors ligne, multi-appareils, égaliseur, transcodage.

## Architecture

```
 shell (QML)  --ids-->  platine-nd (bash)  --URL avec jeton-->  mpv (socket IPC)  --MPRIS-->  fil, feuille, lock
      ^                      |                                     |
      |  JSON nettoyé        v                                     v
      +------------------  Navidrome (Subsonic)               pipewire
```

* **`platine-player`**, service utilisateur : `mpv --idle=yes --no-video --no-terminal --input-ipc-server=$XDG_RUNTIME_DIR/platine/mpv.sock --gapless-audio=weak --replaygain=album`, avec le script `mpvScripts.mpris` (nixpkgs). La socket vit dans `$XDG_RUNTIME_DIR/platine` (0700). La **file d'attente est la playlist de mpv** : `loadfile … append`, `playlist-move`, `playlist-remove`, `playlist-next`.
* **`platine-nd`**, script bash (la fonction `subsonic` de `_platine.sh`, sortie dans un fichier commun) : le seul à connaître le mot de passe. Sous-commandes appelées par le shell avec des **identifiants seulement** : `search`, `album`, `artist`, `playlists`, `playlist`, `similar`, `star`, `unstar`, `scrobble`, `queue-add <id>…`, `play <id>…`. Les sous-commandes de lecture construisent l'URL de stream et l'écrivent elles-mêmes dans la socket de mpv : **le shell ne voit jamais de jeton**. Toutes les réponses JSON passent par le même nettoyage que le suivi (caractères de contrôle et bidi retirés, longueurs plafonnées).
* **Le shell** : nouveaux modes du launcher (albums, artistes, playlists, recherche ; le mode albums actuel en devient un), une colonne « file » dans le mode musique (à côté des paroles), un interrupteur AutoDJ dans la feuille. Il lit l'état de mpv par la socket (`observe_property` : `playlist`, `playlist-pos`, `pause`, `time-pos`).
* **Le suivi** (`_platine.sh`) : l'identifiant du morceau vient de l'URL que mpv joue (`id=` dans `xesam:url`) au lieu de `mpris:trackid` de Feishin. Le reste (pochette, paroles, `now.json`) ne change pas.

## AutoDJ

Quand il reste moins de deux morceaux après celui en cours et que l'AutoDJ est actif :

1. `getSimilarSongs?id=<morceau en cours>&count=30`. Navidrome a une clé Last.fm (`ND_LASTFM_APIKEY`, `apps/music` du cluster) : il connaît les artistes similaires et renvoie leurs morceaux présents dans la bibliothèque.
2. Retirer ce qui est déjà dans la file et ce qui a été joué dans les 100 derniers morceaux.
3. Ajouter 5 morceaux, mélangés, pas deux fois le même artiste à la suite.
4. Repli si la liste est vide : `getTopSongs` de l'artiste en cours, puis `getRandomSongs?genre=<genre en cours>`.

L'historique (100 identifiants) vit dans `$XDG_RUNTIME_DIR/platine/history`, perdu au redémarrage, ce qui suffit.

## Scrobbling, favoris, playlists

* **Scrobbling** : `scrobble?id=…&submission=false` au début d'un morceau (« en cours » dans Navidrome), `submission=true` passé la moitié ou 4 minutes, comme Last.fm.
* **Favoris** : `star` et `unstar` ; touche dans le mode musique et la feuille.
* **Playlists** : `getPlaylists`, `getPlaylist`, et `updatePlaylist?songIdToAdd=` pour ajouter le morceau en cours.

## Sécurité

* Le mot de passe reste dans le fichier sops et dans `platine-nd`. Le jeton par requête passe à curl par stdin (comme aujourd'hui).
* **Point accepté** : les URL de stream contiennent le jeton (Subsonic n'a pas d'autre moyen pour un flux). Elles vivent dans mpv et apparaissent dans ses métadonnées MPRIS (`xesam:url`), lisibles par tout programme de la session. Feishin expose déjà le même jeton dans `mpris:artUrl`. Le modèle de menace de Platine exclut l'attaquant local : pas de changement de niveau. Le suivi et le shell ne lisent jamais cette URL entière, seulement l'identifiant (le check Nix le vérifie, comme pour `artUrl`).
* Le shell ne passe à `platine-nd` que des identifiants validés (`^[A-Za-z0-9_-]{1,64}$`) et des termes de recherche encodés par `jq @uri`. `platine-nd` revalide.
* La socket mpv est dans un dossier 0700 : seul l'utilisateur peut la piloter.
* **Ne pas copier la sortie de `playerctl metadata`** hors de la machine : `xesam:url` y montre le couple `t`/`s`, qui suffit à se connecter à Navidrome tant que le mot de passe ne change pas (arrivé le 2026-11-27 : mot de passe à changer). Pour lire un champ : `playerctl -p mpv metadata xesam:title`.
* La file que lit le shell est un miroir sans URL (`queue.json`, tenu par `platine-nd`) : la playlist de mpv, qui contient les URL, n'est jamais lue par le shell.
* À relire en profondeur avant fusion (règle de la config : code touchant l'authentification).

## Étapes

1. **Moteur** : service `platine-player`, `platine-nd` avec `play` et `album`, le mode albums du launcher joue par mpv au lieu du websocket de Feishin. Feishin reste installé.
2. **Suivi** : identifiant depuis l'URL de mpv ; vérifier fil, feuille, lock, mode musique.
3. **File** : colonne « file » du mode musique (voir, réordonner, retirer), « jouer ensuite ».
4. **Scrobbling**.
5. **AutoDJ**, interrupteur dans la feuille.
6. **Parcourir** : artistes, recherche, playlists, favoris dans le launcher.
7. **Retrait de Feishin** une fois deux semaines d'usage sans manque.

Chaque étape est une génération testable seule, et un commit.

## Questions ouvertes

1. **mpv-mpris et les métadonnées** : titre, artiste et pochette viennent de ce que mpv lit dans le flux (tags FLAC). À vérifier sur la bibliothèque ; sinon, `platine-nd` passe `force-media-title` au `loadfile`.
2. **Gapless sur HTTP** : `--gapless-audio=weak` et un `--prefetch-playlist=yes` devraient suffire ; à mesurer sur un album live.
3. ~~Transcodage~~ : tranché (2026-11-27), flux d'origine, pas de transcodage.
