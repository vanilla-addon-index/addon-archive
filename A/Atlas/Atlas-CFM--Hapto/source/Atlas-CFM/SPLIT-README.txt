Atlas-CFM split into stub + LoadOnDemand core (local change, 2026-11-14, based on upstream v1.87)
================================================================================================

Atlas-CFM        always loaded, small: minimap button, /atlascfm, key bindings, World Map markers
                 and cursor coordinates, settings guard, quest-completion queue, loader.
Atlas-CFM_Core   ## LoadOnDemand: 1. Maps UI, loot browser, quest panel, search, tooltips,
                 profession hooks and all data tables. Loaded the first time it is needed:
                 Atlas window/options, a World Map marker click, a trade skill/craft window,
                 or at login if "/atlascfm preload" is on.

Both folders must stay installed and enabled. Original folder backup:
  D:\OctoWoW\_backup\Atlas-CFM_v1.87_2026-11-14

Slash commands added by the stub:
  /atlascfm preload   toggle loading the full addon at login (old behaviour, slow /reload)
  /atlascfm status    show whether the core is loaded

What changed in upstream files (everything else was only moved, unchanged):
  * CFMAtlas\AtlasUI.lua      minimap button + World Map coords blocks moved to Stub\Minimap.lua
  * CFMAtlas\AtlasOptions.lua defaults/backup guard + PLAYER_LOGOUT mirror moved to Stub\Persistence.lua
  * CFMAtlas\AtlasMapMarkers.lua (stub) marker click loads the core first; hover uses Stub\MarkerNames.lua
  * CFMLoot\Core\DataIndex.lua (core) index steps run 50 per frame (IndexTimer; DataIndex.fastIndex = false
                              restores the original one-step-per-frame pacing). The stub starts the index
                              as soon as the core has loaded.
  * CFMLoot\Core\Search.lua (core) while indexing, a typed-ahead (predictive) search can no longer
                              replace the search you submitted with Enter / the Search button
  * Locales\locales.xml     QuestData.lua files moved to Atlas-CFM_Core\Locales\QuestData.xml
  * Atlas-CFM.toc             new file list; extra SavedVariables AtlasCFMStubOptions / AtlasCFMStubCharDB
                              (AtlasCFMOptions / AtlasCFMCharDB unchanged)

UPDATING FROM UPSTREAM: do NOT just drop a new Atlas-CFM folder on top. The new folder would load
everything again AND Atlas-CFM_Core would load a second copy. Either redo the split on the new
version, or delete Atlas-CFM_Core and go back to the single upstream addon.
