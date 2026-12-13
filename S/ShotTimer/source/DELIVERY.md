# ShotTimer : OnUpdate piloté par les évènements

Branche `claudex/shottimer-onupdate-passage-aux-evenement`, deux commits sur `master` (5225a13) :

1. `6f97c91` **[ add ] /shottimer perf** : l'instrumentation seule, sur le code d'origine. C'est la référence « avant ».
2. `174df9a` **[ change ] event-driven OnUpdate** : la modification, avec la même instrumentation. C'est l'« après ».

**Pas testé en jeu** : je ne peux pas lancer le client. Le code a été compilé avec Lua 5.0.3 et rejoué dans un banc qui bouchonne l'API WoW (voir plus bas). Les seuls chiffres disponibles sont ceux du banc. La checklist en fin de document permet de valider en jeu.

## Constat de départ

L'état du timer était **déjà piloté par des évènements** : `UNIT_CASTEVENT` (SuperWoW : Auto Shot id 75, Multi-Shot, Steady Shot, Aimed Shot), `START_AUTOREPEAT_SPELL` et `STOP_AUTOREPEAT_SPELL`. L'OnUpdate, throttlé à 15 ms, tournait pourtant **à chaque image, sans fin**, pour tous les chasseurs, y compris hors combat et barre cachée. À chaque tick, il faisait :

- `GetPlayerMapPosition("player")` pour détecter un déplacement, même quand Auto Shot était coupé (alors que le reset ne s'applique que quand Auto Shot est actif) ;
- environ 9 appels de widgets, même quand rien ne bouge : Show/Hide de chaque texture, `SetWidth`, `SetText`, et `SetBackdropBorderColor` à chaque tick ;
- `string.format` et la logique de visibilité.

## Ce qui change

- **OnUpdate en sommeil** : le tick (`ShotTimer_OnUpdate`) dessine la barre comme avant, puis indique si quelque chose peut encore changer avec le temps. Si ce n'est pas le cas, il retire son script OnUpdate (`SetScript("OnUpdate", nil)`). Il reste actif tant que l'une de ces conditions est vraie :
  - le timer tourne (`RangedSwingTime > 0`) : la barre bouge et la valeur de l'API macro change ;
  - la barre Multi-Shot (10 s) est en cours ;
  - Auto Shot est actif : la détection de déplacement doit tourner à chaque tick ;
  - on est en combat dans les 2 s qui suivent « prêt », avant que la barre verrouillée disparaisse (« ready too long »).
- **Réveil (`Wake()`)** : il remet le script et force un tick à l'image suivante. Il est appelé par `UpdateShotTimerVisibility()` (donc après chaque `UNIT_CASTEVENT` du joueur, `START_AUTOREPEAT_SPELL`, `VARIABLES_LOADED` et les commandes lock / unlock / show / hide / reset), ainsi que par `PLAYER_REGEN_DISABLED`, `PLAYER_REGEN_ENABLED` et `PLAYER_DEAD`. Les sorts des autres unités (`UNIT_CASTEVENT` non joueur) ne réveillent rien.
- **Moins d'appels par tick** : Show/Hide, `SetWidth`, `SetText` et la couleur de bordure passent par un cache. Un widget inchangé ne coûte plus d'appel. Le texte est toujours formaté avec `string.format("%.1f")` puis comparé, ce qui garantit un affichage identique.
- **Position du joueur** : elle n'est lue que quand Auto Shot est actif. `START_AUTOREPEAT_SPELL` enregistre la position de départ. L'ancien code prenait comme base la position du tick précédent, soit au plus une image plus tôt.
- Comportements conservés sans modification : la barre MS cachée hors combat (barre verrouillée), la barre qui disparaît après 2 s à l'état prêt en combat, le contournement de la file de sorts nampower (`NP_QueueCastTimeSpells`) et le correctif pour les anciennes versions de nampower (`CastSpellByName`). `ST_SafeShot`, `ST_SafeFD` et le reste de l'API macro n'ont pas été modifiés.

## Évènements ClassicAPI / nampower : vérifiés, mais non utilisés

J'ai vérifié les noms et les payloads dans les autres addons du client et dans les textes d'aide embarqués dans `dll/ClassicAPI.dll` et `nampower.dll` :

| Évènement | Source | Payload confirmé | Utilisé ? |
|---|---|---|---|
| `PLAYER_SWING` | ClassicAPI | `arg1` = secondes avant le prochain coup (« Seconds from now until this swing type's next attack »), `arg2` = `Enum.PlayerSwingType` (MainHand = 0 d'après Duciel ; Ranged lu via `Enum.PlayerSwingType.Ranged` dans pfUI). Il se déclenche à chaque remise à zéro du timer d'attaque, en mêlée comme à distance. | Non |
| `PLAYER_SWING_RANGE_UPDATE` | ClassicAPI | `arg1` = swingType, `arg2` = isInRange, `arg3` = checksRange (pfUI) | Non |
| `AUTO_ATTACK_SELF` / `AUTO_ATTACK_OTHER` | nampower ≥ 2.24, CVar `NP_EnableAutoAttackEvents=1` | attackerGuid, targetGuid, totalDamage, hitInfo, victimState, subDamageCount, blockedAmount, totalAbsorb, totalResist (ChronicleCompanion, ShaguDPS) | Non |
| `PLAYER_STARTED_MOVING` / `PLAYER_STOPPED_MOVING` | ClassicAPI (nom présent dans la DLL) | pas de payload documenté trouvé | Non |

Pourquoi aucun de ces évènements n'est utilisé :

- **`PLAYER_SWING` (Ranged)** suit l'horloge du serveur. L'utiliser comme source du timer changerait le moment de départ et la durée de la barre par rapport à `UNIT_CASTEVENT` + `UnitRangedDamage`. La consigne demandait une précision identique, et je ne sais pas non plus si l'évènement part au lancement d'Auto Shot, au premier tir ou à l'arrêt. En réveil seul, il n'apporterait rien : `UNIT_CASTEVENT` réveille déjà au même moment.
- **`AUTO_ATTACK_*`** correspond aux coups blancs (paquet attacker-state). Pour Auto Shot, rien ne prouve qu'il soit émis, et s'il l'était, ce serait à l'impact, après le vol du projectile, donc inutilisable pour le timer. Le payload est confirmé pour la mêlée, **pas pour le tir à distance**.
- **`PLAYER_STARTED/STOPPED_MOVING`** : leur comportement en cas de knockback, de chute ou de déplacement forcé n'est pas documenté, alors que l'ancien code réagit à tout changement de position. De plus, en combat avec Auto Shot actif, le tick tourne de toute façon pour la barre. Le gain serait d'un `GetPlayerMapPosition` par tick, au risque de modifier le reset de rechargement.

## Le repli

Il n'y a pas de chemin de code séparé à détecter. Tous les évènements utilisés (`UNIT_CASTEVENT` de SuperWoW, `START/STOP_AUTOREPEAT_SPELL`, `PLAYER_REGEN_*`, `PLAYER_DEAD`) existent sur tout client qui charge l'addon, puisque ShotTimer s'arrête au chargement sans SuperWoW (`SetAutoloot`). Le mécanisme sommeil / réveil fonctionne donc partout de la même façon, avec ou sans ClassicAPI ou nampower. La seule dépendance optionnelle concerne la mesure : `debugprofilestop` (fourni par ClassicAPI). Sans lui, `/shottimer perf` ne donne que les compteurs, sans temps CPU. nampower reste détecté comme avant (`pcall(GetCVar, "NP_QueueCastTimeSpells")`), uniquement pour `ST_SafeShot`.

## Mesure avant / après

### En jeu (à faire)

1. Version « avant » : `git checkout 6f97c91 -- ShotTimer.lua` (ou copier ce fichier), puis `/reload`.
2. Taper `/shottimer perf`, jouer un scénario fixe (par exemple 60 s immobile en ville, puis 60 s sur un mannequin avec Auto Shot, un Multi-Shot et quelques Steady Shots), et retaper `/shottimer perf`. Le chat affiche :
   - la durée et les FPS ;
   - `OnUpdate: N calls (x/s), M ticks (y/s)` ;
   - `OnUpdate time: … ms total, … us/call, max … ms, … ms/s` ;
   - `OnEvent: …`.
3. Version « après » : `git checkout 174df9a -- ShotTimer.lua`, `/reload`, même scénario.
4. Pour recouper, `!!PerfLog` (`/perflog top` ou le viewer) donne le temps CPU et le nombre d'appels des handlers OnUpdate et OnEvent de ShotTimer.

Résultat attendu : hors combat, Auto Shot coupé, `0 calls/s` après, contre environ les FPS avant. En combat, des ticks moins coûteux, avec environ 10 fois moins d'appels de widgets.

### Banc hors jeu (fait)

`dev/bench.lua` (Lua 5.0, non chargé par le jeu) charge les deux fichiers côte à côte avec une API bouchonnée, rejoue les mêmes scénarios scriptés et compare après chaque image l'état visible de chaque widget (affiché ou non, largeur, texte, bordure) ainsi que `RangedSwingTime`.

```
git show 6f97c91:ShotTimer.lua > before.lua
lua50 dev/bench.lua before.lua ShotTimer.lua 60            # comparaison exacte à 60 i/s
lua50 dev/bench.lua before.lua ShotTimer.lua 144 nothrottle # logique seule, throttle neutralisé
```

Résultats à 60 i/s (le temps CPU du banc mesure l'interpréteur avec des bouchons : c'est indicatif, pas un temps WoW) :

| Scénario | OnUpdate appels/s avant → après | appels widgets/s | lectures position/s | images différentes |
|---|---|---|---|---|
| Inactif, verrouillé, hors combat (60 s) | 60 → **0** | 540 → **0** | 60 → 0 | 0 / 3600 |
| Inactif, déverrouillé (60 s) | 60 → **0** | 480 → **0** | 60 → 0 | 0 / 3600 |
| Inactif + 50 sorts/s d'autres joueurs (60 s) | 60 → **0** | 540 → **0** | 60 → 0 | 0 / 3600 |
| Combat : Auto Shot 3,0 s, Multi, Steady, déplacements (60 s) | 60 → 47 | 581 → **61** | 60 → 44 | 0 / 3600 |
| Combat, Auto Shot coupé, prêt > 2 s puis caché (20 s) | 60 → 33 | 563 → **12** | 60 → 0 | 0 / 1200 |
| Bascules hide / show / unlock / lock pendant le timer (20 s) | 60 → 51 | 612 → **58** | 60 → 15 | 0 / 1200 |

À 144 i/s : 0 image différente sur tous les scénarios avec le throttle neutralisé (idem à 240 i/s). Le banc détecte bien les régressions : en supprimant le reset au déplacement, en passant le délai de 2 s à 2,5 s, ou en affichant la barre MS hors combat, on obtient des images différentes.

**Seul écart connu : la phase du throttle au-dessus d'environ 66 i/s.** À 60 i/s, chaque image dépasse 15 ms, donc chaque image dessine, et le résultat est strictement identique. Au-delà, l'ancien code dessinait une image sur 2 ou 3, avec une phase arbitraire. Au réveil, le nouveau code dessine dès l'image suivante, puis garde la même cadence. Un évènement est donc visible au plus tôt aussi vite qu'avant, jamais plus tard, mais les images où le dessin a lieu peuvent être décalées de 1 ou 2 images (7 à 14 ms à 144 i/s).

## Hors périmètre, signalé

- Bug existant non corrigé : dans `VARIABLES_LOADED`, la ligne `ShotTimerDB.barHidden = ShotTimerDB.barHidden or` est suivie d'une ligne vide puis de `shotTimer:SetScale(...)`. Lua lit `barHidden or shotTimer:SetScale(...)`, si bien que l'échelle sauvegardée n'est pas réappliquée au chargement quand la barre est cachée (`/shottimer hide`).
- `barHidden` est une variable globale (fuite dans `_G`), comme avant.
- MouseoverCast n'a pas été touché.

## Checklist en jeu

- [ ] Chasseur, `/reload` hors combat, `/shottimer perf` pendant 30 s immobile, puis `/shottimer perf` : `0 calls/s` attendu (barre verrouillée ou non).
- [ ] Déverrouillé (`/shottimer unlock`) : bordure dorée, barre visible et déplaçable, texte `0.0`.
- [ ] Verrouillé, Auto Shot sur une cible : la barre apparaît. Le premier tir est un rechargement de 0,5 s, les suivants durent la vitesse de l'arme, avec la partie rouge sur les 0,5 dernières secondes et l'icône Steady Shot tant qu'il reste plus de 1,5 s.
- [ ] Se déplacer pendant la partie rouge (ou quand la barre est prête, Auto Shot actif) : la barre repart à 0,5 s et reste pleine tant qu'on bouge.
- [ ] Multi-Shot : la barre jaune de 10 s défile. Hors combat, avec la barre verrouillée et le timer terminé, elle disparaît.
- [ ] En combat, couper Auto Shot : la barre reste 2 s à l'état prêt, puis disparaît (verrouillée).
- [ ] `/shottimer hide` puis `/shottimer show` pendant que le timer tourne : tout disparaît puis réapparaît avec les bonnes longueurs.
- [ ] Macros : `/shottimer steady` ne coupe pas l'Auto Shot (lit `RangedSwingTime`) et `/shottimer fd` fonctionne ; avec nampower, la file de sorts est toujours contournée.
- [ ] Mort en combat, puis résurrection : pas de barre figée.
- [ ] Sur un personnage d'une autre classe : rien ne s'affiche (inchangé).
- [ ] Comparer `/shottimer perf` en combat (même scénario) entre `6f97c91` et `174df9a`, et noter les valeurs `us/call` et `ms/s`.

## Choix à valider

1. Aucun évènement ClassicAPI ou nampower n'est utilisé pour le timer : la source reste `UNIT_CASTEVENT` + `UnitRangedDamage`, afin de garder une précision identique.
2. Pas de détection de capacités ni de chemin de repli séparé : le sommeil et le réveil reposent uniquement sur des évènements vanilla et SuperWoW, toujours présents.
3. L'OnUpdate reste actif tant que le timer tourne, que la barre MS défile, qu'Auto Shot est actif (détection de déplacement par position) ou pendant le délai de 2 s en combat.
4. Le déplacement est toujours détecté par `GetPlayerMapPosition` (et non par `PLAYER_STARTED_MOVING`), mais seulement quand Auto Shot est actif.
5. Au réveil, le tick part dès l'image suivante (au lieu d'attendre la phase du throttle).
6. Le banc `dev/bench.lua` est versionné dans le dépôt (non chargé par le jeu) ; il peut être retiré.
