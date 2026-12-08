-- pfUI-TotemBar
-- A pfUI third-party module for shamans:
--   * one button per element showing the "active" totem of that element
--   * hover a button to open the list of every totem known for that element
--       left-click  -> cast that totem
--       right-click -> make it the active totem of its element
--   * left-click an element button to cast its active totem
--   * /totembar all  -> casts every active totem in a row (uses Nampower's queue)

-- global API (usable from macros, /run and key bindings)
pfTotemBar = pfTotemBar or {}

BINDING_HEADER_PFTOTEMBAR = "pfUI Totem Bar"
BINDING_NAME_PFTOTEMBAR_ALL = "Cast all active totems"
BINDING_NAME_PFTOTEMBAR_EARTH = "Cast active Earth totem"
BINDING_NAME_PFTOTEMBAR_FIRE = "Cast active Fire totem"
BINDING_NAME_PFTOTEMBAR_WATER = "Cast active Water totem"
BINDING_NAME_PFTOTEMBAR_AIR = "Cast active Air totem"
BINDING_NAME_PFTOTEMBAR_SHIELD = "Cast active shield"
BINDING_NAME_PFTOTEMBAR_WEAPON = "Cast active weapon enchant"
BINDING_NAME_PFTOTEMBAR_RELIC = "Equip active totem item"
BINDING_NAME_PFTOTEMBAR_TOTEMS = "Cast the 4 active totems (no shield)"

pfUI:RegisterModule("totembar", "vanilla", function()
  local _, class = UnitClass("player")

  -- [[ default configuration ]] --
  local defaults = {
    enable     = "1",
    earth      = "", fire = "", water = "", air = "",   -- active totem per element (spell name)
    all_earth  = "1", all_fire = "1", all_water = "1", all_air = "1",
    order      = "earth,fire,water,air",               -- cast-all order (and bar order)
    skipactive = "1",                                  -- cast-all skips totems already down
    skipremain = "0",                                  -- ...unless less than X seconds left
    rangecheck = "1",                                  -- recast totems you are out of range of (UnitXP)
    shield     = "",                                   -- active shield (spell name)
    all_shield = "0",                                  -- include the shield in cast-all
    shieldcharges = "0",                               -- recast the shield at X charges or less (0 = only when gone)
    showshield = "1",                                  -- show the shield button on the bar
    weapon     = "",                                   -- active weapon enchant (spell name)
    all_weapon = "0",                                  -- include the weapon enchant in cast-all
    weaponremain = "0",                                -- recast at X minutes or less left (0 = only when gone)
    showweapon = "1",                                  -- show the weapon enchant button on the bar
    relic      = "",                                   -- active totem item (relic slot), item name
    all_relic  = "0",                                  -- include the totem item swap in cast-all
    showrelic  = "1",                                  -- show the totem item button on the bar
    reverse    = "0",                                  -- reverse the button order on the bar
    sec_earth  = "", sec_fire = "", sec_water = "", sec_air = "",   -- secondary totem per element
    enable_shield = "1",                               -- shield feature on/off
    enable_weapon = "1",                               -- weapon enchant feature on/off
    enable_relic  = "1",                               -- totem item swap feature on/off
    size       = "30",
    spacing    = "2",
    direction  = "HORIZONTAL",
    flyout     = "TOP",
    hover      = "1",
    timer      = "1",
    showbg     = "1",
  }
  for key, value in pairs(defaults) do
    pfUI:UpdateConfig("totembar", nil, key, value)
  end

  -- v1.1: cast-all only refreshes missing totems by default
  if not C.totembar.migrated_skip then
    C.totembar.skipactive = "1"
    C.totembar.skipremain = "0"
    C.totembar.migrated_skip = "1"
  end

  if class ~= "SHAMAN" then
    _G.pfTotemBar.CastAll = function() end
    _G.pfTotemBar.Cast = function() end
    _G.pfTotemBar.CastShield = function() end
    _G.pfTotemBar.CastTotems = function() end
    _G.pfTotemBar.CastWeapon = function() end
    _G.pfTotemBar.EquipRelic = function() end
    return
  end

  local cfg = C.totembar
  local PREFIX = "|cff33ffccpf|rTotemBar: "
  local hasNampower = QueueSpellByName and true or nil

  local ELEMENTS = { "earth", "fire", "water", "air" }              -- totem elements
  local GROUPS = { "earth", "fire", "water", "air", "shield", "weapon", "relic" }   -- everything on the bar
  local VALID = { earth = true, fire = true, water = true, air = true, shield = true, weapon = true, relic = true }
  local RELIC_SLOT = 18   -- ranged slot, used as relic slot

  -- PERF (local change): config keys built once instead of on every call
  local KEY_ENABLE, KEY_ALL, KEY_SEC = {}, {}, {}
  for el in pairs(VALID) do
    KEY_ENABLE[el], KEY_ALL[el], KEY_SEC[el] = "enable_" .. el, "all_" .. el, "sec_" .. el
  end

  -- optional features that can be switched off in the config
  local function Enabled(el)
    if el == "shield" or el == "weapon" or el == "relic" then
      return cfg[KEY_ENABLE[el]] == "1"
    end
    return true
  end
  local SLOT = { fire = 1, earth = 2, water = 3, air = 4 }         -- same ids as pfUI's libtotem
  local SLOT2EL = { [1] = "fire", [2] = "earth", [3] = "water", [4] = "air" }
  local LABEL = { earth = T["Earth"], fire = T["Fire"], water = T["Water"], air = T["Air"], shield = T["Shield"], weapon = T["Weapon"], relic = T["Totem Item"] }
  local COLOR = {
    earth = { .45, .75, .2 },
    fire  = { .95, .4, .1 },
    water = { .2, .6, 1 },
    air   = { .7, .45, 1 },
    shield = { .9, .8, .2 },
    weapon = { .85, .85, .85 },
    relic  = { .6, .4, .2 },
  }

  -- shaman weapon imbues: icon or name (en/fr/de)
  local WEAPON_TEXTURES = {
    ["spell_nature_rockbiter"] = true,         -- Rockbiter Weapon
    ["spell_fire_flametongue"] = true,         -- Flametongue Weapon
    ["spell_frost_frostbrand"] = true,         -- Frostbrand Weapon
    ["spell_nature_cyclone"] = true,           -- Windfury Weapon
  }
  local WEAPON_NAMES = {
    ["rockbiter weapon"] = true, ["flametongue weapon"] = true,
    ["frostbrand weapon"] = true, ["windfury weapon"] = true,
    ["arme croque-roc"] = true, ["arme langue de feu"] = true,
    ["arme de givre"] = true, ["arme furie-des-vents"] = true,
    ["waffe des felsbeißers"] = true, ["waffe der flammenzunge"] = true,
    ["waffe des frostbrands"] = true, ["waffe des windzorns"] = true,
  }
  local ENCHANT_ITEM_TEMPORARY = 54

  -- shaman shields: icon or name (en/fr/de), checked before the totem tables
  local SHIELD_TEXTURES = {
    ["spell_nature_lightningshield"] = true,   -- Lightning Shield
    ["ability_shaman_watershield"] = true,     -- Water Shield
    ["spell_nature_skinofearth"] = true,       -- Earth Shield
  }
  local SHIELD_NAMES = {
    ["lightning shield"] = true, ["water shield"] = true, ["earth shield"] = true,
    ["bouclier de foudre"] = true, ["bouclier d'eau"] = true, ["bouclier de terre"] = true,
    ["blitzschlagschild"] = true, ["wasserschild"] = true, ["erdschild"] = true,
  }

  -- icon -> totem slot (locale independent, same data pfUI's libtotem uses)
  local TEXTURES = {
    ["spell_fire_sealoffire"] = 1,                -- Fire Nova
    ["spell_nature_guardianward"] = 1,            -- Flametongue
    ["spell_frostresistancetotem_01"] = 1,        -- Frost Resistance
    ["spell_fire_selfdestruct"] = 1,              -- Magma
    ["spell_fire_searingtotem"] = 1,              -- Searing
    ["spell_nature_strengthofearthtotem02"] = 2,  -- Earthbind
    ["spell_nature_stoneclawtotem"] = 2,          -- Stoneclaw
    ["spell_nature_stoneskintotem"] = 2,          -- Stoneskin
    ["spell_nature_earthbindtotem"] = 2,          -- Strength of Earth
    ["spell_nature_tremortotem"] = 2,             -- Tremor
    ["spell_nature_diseasecleansingtotem"] = 3,   -- Disease Cleansing
    ["spell_fireresistancetotem_01"] = 3,         -- Fire Resistance
    ["inv_spear_04"] = 3,                         -- Healing Stream
    ["spell_nature_manaregentotem"] = 3,          -- Mana Spring
    ["spell_frost_summonwaterelemental"] = 3,     -- Mana Tide
    ["spell_nature_poisoncleansingtotem"] = 3,    -- Poison Cleansing
    ["spell_nature_invisibilitytotem"] = 4,       -- Grace of Air
    ["spell_nature_groundingtotem"] = 4,          -- Grounding
    ["spell_nature_natureresistancetotem"] = 4,   -- Nature Resistance
    ["spell_nature_brilliance"] = 4,              -- Tranquil Air
    ["spell_nature_windfury"] = 4,                -- Windfury
    ["spell_nature_earthbind"] = 4,               -- Windwall
    ["spell_nature_removecurse"] = 4,             -- Sentry
  }

  -- SPELL_EFFECT_SUMMON_TOTEM_SLOT1..4 -> totem slot (fallback for custom/unknown totems, needs Nampower)
  local TOTEM_EFFECTS = { [87] = 1, [88] = 2, [89] = 3, [90] = 4 }

  -- "none" choice for an element: nothing is cast for it
  local NONE = "none"
  local NONE_ICON = "Interface\\Buttons\\UI-GroupLoot-Pass-Up"   -- red cross
  local NONE_TEXT = "|T" .. NONE_ICON .. "|t |cffff5555" .. T["None"] .. "|r"   -- no ":" (dropdown splits on it)

  local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. msg)
  end

  -- PERF (local change): redraws the bar soon (set further down)
  local Wake

  -- PERF (local change): lower-case copies of spell names and icon paths are
  -- remembered instead of rebuilt (and garbage collected) on every call.
  -- Only spellbook names and icon paths go in, so the table stays small.
  local lowerCache = {}
  local function Lower(s)
    local l = lowerCache[s]
    if not l then
      l = string.lower(s)
      lowerCache[s] = l
    end
    return l
  end

  -- [[ spellbook scan ]] --
  local known = { earth = {}, fire = {}, water = {}, air = {}, shield = {}, weapon = {}, relic = {} }
  local byname = {}
  local effectCache = {}

  local shortCache = {}   -- PERF (local change)
  local function ShortTexture(tex)
    if not tex then return "" end
    local short = shortCache[tex]
    if not short then
      local _, _, s = string.find(tex, "([^\\]+)$")
      short = string.lower(s or tex)
      shortCache[tex] = short
    end
    return short
  end

  -- Nampower: the totem slot from the spell's own data (summon totem effect)
  -- returns the slot, false when the spell is not a totem, nil when unknown
  local function SlotByEffect(name)
    if not GetSpellIdForName or not GetSpellRecField then return nil end
    local okId, id = pcall(GetSpellIdForName, name)
    if not okId or not id or id == 0 then return nil end
    local ok, effects = pcall(GetSpellRecField, id, "effect")
    if not ok or type(effects) ~= "table" then return nil end
    for _, effect in pairs(effects) do
      if TOTEM_EFFECTS[effect] then return TOTEM_EFFECTS[effect] end
    end
    return false
  end

  local ScanRange
  -- [[ totem ranges ]] --
  -- read "within X yards" from the spell tooltip, fall back to this table
  -- (0 = never treat as out of range)
  local RANGE_FALLBACK = {
    ["spell_nature_stoneclawtotem"] = 0,   -- Stoneclaw: taunt, no aura
    ["spell_nature_groundingtotem"] = 0,   -- Grounding
    ["spell_nature_removecurse"] = 0,      -- Sentry
    ["spell_nature_tremortotem"] = 30,
    ["spell_fire_selfdestruct"] = 8,       -- Magma
    ["spell_fire_sealoffire"] = 10,        -- Fire Nova
    ["spell_nature_strengthofearthtotem02"] = 10, -- Earthbind
  }
  local DEFAULT_RANGE = 20
  local rangeCache = {}   -- PERF (local change): totem name -> range

  local scanner = CreateFrame("GameTooltip", "pfTotemBarScanner", nil, "GameTooltipTemplate")
  scanner:SetOwner(WorldFrame, "ANCHOR_NONE")

  function ScanRange(index, tex)
    local key = ShortTexture(tex)
    if RANGE_FALLBACK[key] then return RANGE_FALLBACK[key] end

    scanner:SetOwner(WorldFrame, "ANCHOR_NONE")
    scanner:ClearLines()
    scanner:SetSpell(index, BOOKTYPE_SPELL)
    for line = 2, (scanner:NumLines() or 0) do
      local left = _G["pfTotemBarScannerTextLeft" .. line]
      local text = left and left:GetText()
      if text then
        local _, _, yards = string.find(text, "(%d+) ?[yY]a?r?d")
        if not yards then _, _, yards = string.find(text, "(%d+) ?m[eè]tres") end
        if yards then return tonumber(yards) end
      end
    end
    return DEFAULT_RANGE
  end

  -- [[ totem items (relic slot) ]] --
  local relicCache = {}

  local function ItemIdFromLink(link)
    local _, _, id = string.find(link or "", "item:(%d+)")
    return tonumber(id)
  end

  local function ItemNameFromLink(link)
    local _, _, name = string.find(link or "", "%[(.+)%]")
    return name
  end

  -- a shaman totem relic: Nampower item data first, GetItemInfo's equip slot otherwise
  local function IsTotemRelic(id)
    if relicCache[id] ~= nil then return relicCache[id] end
    local result
    if GetItemStatsField then
      local ok, inv = pcall(GetItemStatsField, id, "inventoryType")
      if ok and inv then
        local okSub, sub = pcall(GetItemStatsField, id, "subclass")
        result = inv == 28 and (not okSub or sub == nil or sub == 9)   -- relic, armor subclass totem
      end
    end
    if result == nil then
      local info = { GetItemInfo(id) }
      for k = 1, 12 do
        if info[k] == "INVTYPE_RELIC" then result = true end
      end
      if result == nil and info[1] then result = false end
      if result == nil then return false end   -- not cached yet, retry later
    end
    relicCache[id] = result
    return result
  end

  local function ScanRelics()
    for _, entry in pairs(known.relic) do
      if byname[entry.name] == entry then byname[entry.name] = nil end
    end
    known.relic = {}

    local function add(link, icon, bag, slot)
      local id = ItemIdFromLink(link)
      local name = ItemNameFromLink(link)
      if not id or not name or byname[name] or not IsTotemRelic(id) then return end
      local entry = { name = name, element = "relic", itemId = id, icon = icon, bag = bag, slot = slot, equipped = not bag }
      byname[name] = entry
      table.insert(known.relic, entry)
    end

    -- equipped one first
    add(GetInventoryItemLink("player", RELIC_SLOT), GetInventoryItemTexture("player", RELIC_SLOT))
    for bag = 0, 4 do
      for slot = 1, GetContainerNumSlots(bag) or 0 do
        local link = GetContainerItemLink(bag, slot)
        if link then
          local icon = GetContainerItemInfo(bag, slot)
          add(link, icon, bag, slot)
        end
      end
    end
  end

  -- PERF (local change): the equipped totem item is read again only after
  -- UNIT_INVENTORY_CHANGED (the link was a new string on every bar tick)
  local relicId = {}
  local function EquippedRelicId()
    if not relicId.valid then
      relicId.id = ItemIdFromLink(GetInventoryItemLink("player", RELIC_SLOT))
      relicId.valid = true
    end
    return relicId.id
  end

  local function EquipRelic(entry)
    if not entry then return end
    relicId.valid = nil   -- PERF (local change): live check before swapping
    if EquippedRelicId() == entry.itemId then return end
    if CursorHasItem and CursorHasItem() then return end
    -- the item may have moved since the last scan
    for bag = 0, 4 do
      for slot = 1, GetContainerNumSlots(bag) or 0 do
        if ItemIdFromLink(GetContainerItemLink(bag, slot)) == entry.itemId then
          PickupContainerItem(bag, slot)
          EquipCursorItem(RELIC_SLOT)
          if CursorHasItem and CursorHasItem() then ClearCursor() end   -- refused (e.g. combat)
          return
        end
      end
    end
  end

  local function Scan()
    for _, el in pairs(GROUPS) do known[el] = {} end
    byname = {}

    -- spellbook indexes in Mounts / Companions / Toys tabs (for the icon fallback)
    local collection = {}
    if GetNumSpellTabs and GetSpellTabInfo then
      for tab = 1, GetNumSpellTabs() or 0 do
        local tabname, _, offset, count = GetSpellTabInfo(tab)
        local lname = string.lower(tabname or "")
        if offset and count and (string.find(lname, "mount") or string.find(lname, "companion")
          or string.find(lname, "toy") or string.find(lname, "monture") or string.find(lname, "compagnon")
          or string.find(lname, "jouet") or string.find(lname, "reittier") or string.find(lname, "haustier")
          or string.find(lname, "spielzeug")) then
          for idx = offset + 1, offset + count do collection[idx] = true end
        end
      end
    end

    local i = 1
    while true do
      local name, rank = GetSpellName(i, BOOKTYPE_SPELL)
      if not name then break end

      local tex = GetSpellTexture(i, BOOKTYPE_SPELL)
      local el
      local short, lname = ShortTexture(tex), Lower(name)   -- PERF (local change)
      if collection[i] then
        el = nil   -- mounts / companions / toys are never shaman spells
      elseif SHIELD_TEXTURES[short] or SHIELD_NAMES[lname] then
        el = "shield"
      elseif WEAPON_TEXTURES[short] or WEAPON_NAMES[lname] then
        el = "weapon"
      else
        -- spell data first (companions and toys can reuse totem icons),
        -- the icon table only when the spell data can't be read
        if effectCache[name] == nil then
          local bySpell = SlotByEffect(name)
          if bySpell ~= nil then effectCache[name] = bySpell end
        end
        local slot = effectCache[name]
        if slot == nil and not collection[i] then slot = TEXTURES[ShortTexture(tex)] end
        el = slot and SLOT2EL[slot]
      end

      if el then
        local entry = byname[name]
        if not entry then
          entry = { name = name, element = el }
          byname[name] = entry
          table.insert(known[el], entry)
        end
        -- spellbook lists ranks in ascending order: the last one wins
        entry.index, entry.rank, entry.icon = i, rank, tex
        entry.licon = tex and Lower(tex)   -- PERF (local change)
        -- PERF (local change): the tooltip is read once per totem, not once
        -- per rank on every rescan (every rank has the same range)
        if SLOT[el] then
          if not rangeCache[name] then rangeCache[name] = ScanRange(i, tex) end
          entry.range = rangeCache[name]
        end
        if el == "weapon" then
          -- enchant ids applied by every rank (Nampower), to recognise it on the weapon
          entry.enchants = entry.enchants or {}
          if GetSpellIdForName and GetSpellRecField then
            local query = (rank and rank ~= "") and (name .. "(" .. rank .. ")") or name
            local okId, id = pcall(GetSpellIdForName, query)
            if okId and id and id ~= 0 then
              local okE, effects = pcall(GetSpellRecField, id, "effect")
              local okM, misc = pcall(GetSpellRecField, id, "effectMiscValue")
              if okE and okM and type(effects) == "table" and type(misc) == "table" then
                for k, effect in pairs(effects) do
                  if effect == ENCHANT_ITEM_TEMPORARY and misc[k] then entry.enchants[misc[k]] = true end
                end
              end
            end
          end
        end
      end

      i = i + 1
    end

    ScanRelics()

    -- pick a sensible default the first time
    for _, el in pairs(GROUPS) do
      if (cfg[el] == nil or cfg[el] == "") and known[el][1] then
        cfg[el] = known[el][1].name
      end
    end
  end

  local function GetActive(el)
    local list = known[el]
    if not list or not list[1] then return nil end
    local want = cfg[el]
    if want == NONE then return nil end
    if want and byname[want] and byname[want].element == el then
      return byname[want]
    end
    -- a totem item we no longer carry: don't swap to some other item
    if el == "relic" and want and want ~= "" then return nil end
    return list[1]
  end

  local function SpellString(entry)
    if entry.rank and entry.rank ~= "" then
      return entry.name .. "(" .. entry.rank .. ")"
    end
    return entry.name
  end

  local function Cast(entry)
    if not entry then return end
    if Wake then Wake(true) end   -- PERF (local change): redraw after a cast
    if entry.element == "relic" then
      EquipRelic(entry)
    elseif entry.element == "shield" then
      CastSpellByName(SpellString(entry), 1)   -- shields always on yourself
    else
      CastSpellByName(SpellString(entry))
    end
  end

  -- PERF (local change): parsed once per value of the "order" setting.
  -- Callers must not change the returned table.
  local orderCache, orderKey
  local function ParseOrder()
    if orderCache and orderKey == cfg.order then return orderCache end
    orderKey = cfg.order
    orderCache = {}
    local order, seen = orderCache, {}
    for el in string.gfind(string.lower(cfg.order or ""), "%a+") do
      if VALID[el] and not seen[el] then
        table.insert(order, el)
        seen[el] = true
      end
    end
    for _, el in pairs(GROUPS) do
      if not seen[el] then table.insert(order, el) end
    end
    return order
  end

  -- [[ totem state ]] --
  -- GUID of each of our totems. Candidates come from the combat log (totems
  -- are the source of their own buff/heal/mana/damage ticks), target,
  -- mouseover and nameplates; ClassicAPI's UnitOwnerGUID / UnitCreatedBySpell
  -- confirm it is ours and tell which slot it belongs to.
  local totemGUID = {}
  local totemStart = {}   -- PERF (local change): start time of the totem whose GUID we hold
  local notMine, notMineCount = {}, 0
  local playerGUID
  -- PERF (local change): registers the combat log / Nampower events only
  -- while a totem's GUID is still missing (set further down)
  local UpdateGUIDWatch

  local function SameGUID(a, b)
    return a and b and string.upper(a) == string.upper(b)
  end

  local function LearnGUID(guid)
    if not guid or guid == "" or notMine[guid] then return end
    if not UnitOwnerGUID or not UnitCreatedBySpell or not GetTotemInfo then return end
    for _, known in pairs(totemGUID) do
      if known == guid then return end
    end

    playerGUID = playerGUID or UnitGUID("player")
    local okOwner, owner = pcall(UnitOwnerGUID, guid)
    if not okOwner or not SameGUID(owner, playerGUID) then
      -- remember strangers so busy raid combat logs stay cheap
      if notMineCount > 2000 then notMine, notMineCount = {}, 0 end
      notMine[guid] = true
      notMineCount = notMineCount + 1
      return
    end

    local okSpell, spellId = pcall(UnitCreatedBySpell, guid)
    if not okSpell or not spellId then return end
    for slot = 1, 4 do
      local _, _, start, _, _, _, sid = GetTotemInfo(slot)
      if start and start > 0 and sid == spellId then
        totemGUID[SLOT2EL[slot]] = guid
        totemStart[SLOT2EL[slot]] = start   -- PERF (local change)
        if UpdateGUIDWatch then UpdateGUIDWatch() end
        return
      end
    end
  end

  local function LearnUnit(unit)
    if UnitExists(unit) then LearnGUID(UnitGUID(unit)) end
  end

  -- PERF (local change): is the totem described by GetTotemInfo's name / icon
  -- this entry (split out so the bar can reuse one GetTotemInfo call)
  local function SameTotem(entry, name, icon)
    -- cached lower-case icons
    return (icon and icon ~= "" and entry.licon and Lower(icon) == entry.licon)
      or (name and string.find(name, entry.name, 1, true) == 1)
  end

  -- returns start, duration when the active totem of the element is the one down
  local function ActiveTotemDown(entry)
    if not GetTotemInfo then return nil end
    local _, name, start, duration, icon = GetTotemInfo(SLOT[entry.element])
    if not start or start <= 0 then return nil end
    if not SameTotem(entry, name, icon) then return nil end
    return start, duration or 0
  end

  -- nil = in range or unknown, otherwise the distance
  local function OutOfRange(entry)
    if cfg.rangecheck ~= "1" or not UnitXP then return nil end
    local guid = totemGUID[entry.element]
    local range = entry.range or DEFAULT_RANGE
    if not guid or range <= 0 then return nil end
    local ok, dist = pcall(UnitXP, "distanceBetween", "player", guid, "AoE")
    if ok and dist and dist > range then return dist end
    return nil
  end

  -- [[ shield ]] --
  -- charges of the shield on you, nil when it is not up
  local function ShieldCharges(entry)
    if C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then
      local ok, d = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", entry.name, "HELPFUL")
      if ok then return d and (d.applications or 1) or nil end
    end
    local tex = entry.licon   -- PERF (local change)
    for i = 1, 32 do
      local icon, apps = UnitBuff("player", i)
      if not icon then break end
      if Lower(icon) == tex then return apps or 1 end
    end
    return nil
  end

  -- [[ weapon enchant ]] --
  -- seconds left on the main hand enchant when it is the given imbue,
  -- nil when the weapon has no enchant or a different one
  local function WeaponEnchantLeft(entry)
    if GetEquippedItem then
      local ok, item = pcall(GetEquippedItem, "player", 16)
      if not ok then item = nil end
      if not item or not item.tempEnchantId or item.tempEnchantId == 0 then return nil end
      local id, left = item.tempEnchantId, (item.tempEnchantmentTimeLeftMs or 0) / 1000
      if entry.enchants and next(entry.enchants) then
        return entry.enchants[id] and left or nil
      end
      return left   -- spell data unreadable: any enchant counts
    end
    -- without Nampower: any main hand enchant counts as ours
    if GetWeaponEnchantInfo then
      local hasMain, expiration = GetWeaponEnchantInfo()
      if hasMain then return (expiration or 0) / 1000 end
    end
    return nil
  end

  -- [PerfFix] caches for the shield charges and the weapon enchant: both
  -- APIs return a fresh table on every call. They are read at most once per
  -- second (shield) / every 5 seconds (weapon, the remaining time is counted
  -- down locally), and right away when the auras or the gear change.
  -- PERF (local change): moved up here so the cast logic uses them too
  -- (a /totembar all macro pressed several times a second read both APIs
  -- on every press); the events that reset them are registered further down.
  local shieldCache = { t = -10 }
  local function ShieldChargesShown(entry, now)
    if shieldCache.entry ~= entry or now - shieldCache.t >= 1 or now < shieldCache.t then
      shieldCache.entry, shieldCache.t = entry, now
      shieldCache.v = ShieldCharges(entry)
    end
    return shieldCache.v
  end

  -- PERF (local change): weapon re-read every 30 s instead of 5 (the time
  -- left is counted down locally and UNIT_INVENTORY_CHANGED resets it when
  -- the enchant is applied, replaced or fades)
  local weaponCache = { t = -10 }
  local function WeaponEnchantLeftShown(entry, now)
    if weaponCache.entry ~= entry or now - weaponCache.t >= 30 or now < weaponCache.t then
      weaponCache.entry, weaponCache.t = entry, now
      weaponCache.v = WeaponEnchantLeft(entry)
    end
    local left = weaponCache.v
    if left then left = left - (now - weaponCache.t) end
    return left
  end

  -- [[ cast all ]] --
  local function ShouldSkip(entry)
    if entry.element == "shield" then
      local charges = ShieldChargesShown(entry, GetTime())   -- PERF (local change)
      return charges and charges > (tonumber(cfg.shieldcharges) or 0)
    elseif entry.element == "relic" then
      return EquippedRelicId() == entry.itemId
    elseif entry.element == "weapon" then
      local left = WeaponEnchantLeftShown(entry, GetTime())   -- PERF (local change)
      return left and left > (tonumber(cfg.weaponremain) or 0) * 60
    end
    if cfg.skipactive ~= "1" then return nil end
    local start, duration = ActiveTotemDown(entry)
    -- missing, or another totem of this element is down: cast the active one
    if not start then return nil end
    if OutOfRange(entry) then return nil end
    local remain = start + duration - GetTime()
    return remain > (tonumber(cfg.skipremain) or 0)
  end

  -- [[ secondary totem ]] --
  -- used while the primary totem of the element is on cooldown
  local function GetSecondary(el)
    if not SLOT[el] then return nil end
    local want = cfg[KEY_SEC[el]]   -- PERF (local change)
    local entry = want and want ~= "" and byname[want]
    if entry and entry.element == el and entry ~= GetActive(el) then return entry end
    return nil
  end

  -- real cooldown only: 1.5s or less is the global cooldown
  local function OnCooldown(entry)
    local start, duration = GetSpellCooldown(entry.index, BOOKTYPE_SPELL)
    return start and start > 0 and duration and duration > 1.5
  end

  -- the totem a click casts: the primary when ready, else the secondary
  local function Effective(el)
    local primary = GetActive(el)
    if primary and SLOT[el] and OnCooldown(primary) then
      return GetSecondary(el) or primary
    end
    return primary
  end

  -- what a command casts for an element (nil = nothing):
  -- primary still active -> nothing; else primary if ready, otherwise the
  -- secondary (unless the secondary is already active). force = Effective
  local function ToCast(el, force)
    local primary = GetActive(el)
    if not primary then return nil end
    if force then return Effective(el) end
    if ShouldSkip(primary) then return nil end
    local entry = Effective(el)
    if entry ~= primary and ShouldSkip(entry) then return nil end
    return entry
  end

  -- totemsOnly: the 4 totems (ignores the cast-all include boxes), no shield
  -- PERF (local change): one list reused by every press (with its own
  -- count: table.getn would keep the old size after clearing in Lua 5.0)
  local castList, castN = {}, 0
  local function BuildCastList(totemsOnly, force)
    castN = 0
    for _, el in ipairs(ParseOrder()) do
      local wanted
      if totemsOnly then wanted = SLOT[el] else wanted = cfg[KEY_ALL[el]] == "1" end
      if wanted and Enabled(el) then
        local entry = ToCast(el, force)
        if entry then
          castN = castN + 1
          castList[castN] = entry
        end
      end
    end
    for i = castN + 1, 7 do castList[i] = nil end
  end

  -- same as a macro with one /cast line per totem
  local function CastList()
    local n = castN
    for i = 1, n do
      Cast(castList[i])
    end
  end

  -- the 4 totems that need a refresh (force = all 4), never the shield
  local function CastTotems(force)
    BuildCastList(true, force)
    CastList()
  end

  local function CastAll()
    BuildCastList()
    CastList()
  end

  -- [[ the bar ]] --
  local bar = CreateFrame("Frame", "pfTotemBar", UIParent)
  bar.buttons = {}

  local function DefaultBorder(button)
    button:SetBackdropBorderColor(GetStringColor(pfUI_config.appearance.border.color))
  end

  local function ShowNoneTooltip(button, el, main)
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    GameTooltip:SetText(T["None"], 1, .33, .33)
    GameTooltip:AddLine(main and ("No " .. LABEL[el] .. " is cast. Pick one in the list.")
      or ("Right-click: cast no " .. LABEL[el]), 1, 1, 1)
    GameTooltip:Show()
  end

  local function ShowTooltip(button, entry, main)
    if not entry then return end
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    local verb = "Cast"
    if entry.element == "relic" then
      verb = "Equip"
      if entry.equipped then GameTooltip:SetInventoryItem("player", RELIC_SLOT)
      else GameTooltip:SetBagItem(entry.bag, entry.slot) end
    else
      GameTooltip:SetSpell(entry.index, BOOKTYPE_SPELL)
    end
    GameTooltip:AddLine(" ")
    if main then
      GameTooltip:AddDoubleLine("Left-click", verb .. " " .. entry.name, 1, 1, 1, .2, 1, .8)
      GameTooltip:AddDoubleLine("Right-click", "Pin the " .. LABEL[entry.element] .. " list", 1, 1, 1, .2, 1, .8)
    else
      GameTooltip:AddDoubleLine("Left-click", verb, 1, 1, 1, .2, 1, .8)
      if SLOT[entry.element] and entry ~= GetActive(entry.element) then
        GameTooltip:AddDoubleLine("Middle-click", (GetSecondary(entry.element) == entry) and "Remove secondary"
          or "Set as secondary (while the active one is on cooldown)", 1, 1, 1, .2, 1, .8)
      end
      GameTooltip:AddDoubleLine("Right-click", "Set as active " .. LABEL[entry.element], 1, 1, 1, .2, 1, .8)
    end
    GameTooltip:Show()
  end

  local function CreateTotemButton(name, parent)
    local b = CreateFrame("Button", name, parent)
    b:SetWidth(30)
    b:SetHeight(30)
    CreateBackdrop(b, nil, true)

    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetTexCoord(.08, .92, .08, .92)
    SetAllPointsOffset(b.icon, b, 2)

    b.hl = b:CreateTexture(nil, "OVERLAY")
    b.hl:SetAllPoints(b.icon)
    b.hl:SetTexture(1, 1, 1, .2)
    b.hl:Hide()

    b:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp")
    return b
  end

  local function SetActive(el, name)
    if name ~= NONE and (not byname[name] or byname[name].element ~= el) then return end
    cfg[el] = name
    bar:Refresh()
  end

  -- flyout buttons
  local function FlyOnClick()
    if this.none then
      if arg1 == "RightButton" then
        SetActive(this.none, NONE)
        ShowNoneTooltip(this, this.none)
      end
      return
    end
    if not this.entry then return end
    if arg1 == "MiddleButton" then
      local el = this.entry.element
      if not SLOT[el] or this.entry == GetActive(el) then return end
      if GetSecondary(el) == this.entry then cfg["sec_" .. el] = "" else cfg["sec_" .. el] = this.entry.name end
      bar:Refresh()
      ShowTooltip(this, this.entry)
    elseif arg1 == "RightButton" then
      SetActive(this.entry.element, this.entry.name)
      ShowTooltip(this, this.entry)
    else
      Cast(this.entry)
    end
  end

  local function FlyOnEnter()
    this.hl:Show()
    if this.none then ShowNoneTooltip(this, this.none) else ShowTooltip(this, this.entry) end
  end

  local function FlyOnLeave()
    this.hl:Hide()
    GameTooltip:Hide()
  end

  local function FlyoutOnUpdate()
    if this.pinned then return end
    if MouseIsOver(this) or MouseIsOver(this.owner) then
      this.leave = nil
    else
      this.leave = this.leave or GetTime()
      if GetTime() - this.leave > .3 then this:Hide() end
    end
  end

  -- element buttons
  local function MainOnClick()
    if arg1 == "RightButton" then
      local fly = this.fly
      if fly:IsShown() and fly.pinned then
        fly.pinned = nil
        fly:Hide()
      else
        fly.pinned = true
        fly.leave = nil
        fly:Show()
      end
    elseif arg1 ~= "MiddleButton" then
      Cast(Effective(this.element))
    end
  end

  local function MainOnEnter()
    this.hl:Show()
    if cfg.hover == "1" then
      this.fly.leave = nil
      this.fly:Show()
    end
    local entry = Effective(this.element)
    if entry then ShowTooltip(this, entry, true) else ShowNoneTooltip(this, this.element, true) end
  end

  local function MainOnLeave()
    this.hl:Hide()
    GameTooltip:Hide()
  end

  for _, el in pairs(GROUPS) do
    local b = CreateTotemButton("pfTotemBar" .. el, bar)
    b.element = el

    b.cdbg = CreateFrame("Frame", nil, b)
    b.cdbg:SetPoint("CENTER", b, "CENTER", 0, 0)
    b.cd = CreateFrame(COOLDOWN_FRAME_TYPE or "Model", "pfTotemBar" .. el .. "Cooldown", b.cdbg, "CooldownFrameTemplate")
    b.cd.pfCooldownType = "ALL"

    b.textframe = CreateFrame("Frame", nil, b)
    b.textframe:SetAllPoints(b)
    b.textframe:SetFrameLevel(b:GetFrameLevel() + 4)
    b.timer = b.textframe:CreateFontString(nil, "OVERLAY")
    b.timer:SetFont(pfUI.font_default, C.global.font_size, "OUTLINE")
    b.timer:SetPoint("BOTTOM", b, "BOTTOM", 0, 3)

    if SLOT[el] then
      -- small corner icon: the secondary totem, outlined while it is the one cast
      b.secframe = CreateFrame("Frame", nil, b.textframe)
      b.secframe:SetPoint("TOPRIGHT", b, "TOPRIGHT", -1, -1)
      b.secframe:SetWidth(12)
      b.secframe:SetHeight(12)
      CreateBackdrop(b.secframe, nil, true)
      b.secframe.icon = b.secframe:CreateTexture(nil, "OVERLAY")
      b.secframe.icon:SetTexCoord(.08, .92, .08, .92)
      SetAllPointsOffset(b.secframe.icon, b.secframe, 1)
      b.secframe:Hide()
    end

    b:SetScript("OnClick", MainOnClick)
    b:SetScript("OnEnter", MainOnEnter)
    b:SetScript("OnLeave", MainOnLeave)

    b.fly = CreateFrame("Frame", nil, b)
    b.fly.owner = b
    b.fly.buttons = {}
    b.fly:SetFrameStrata("DIALOG")
    b.fly:SetScript("OnUpdate", FlyoutOnUpdate)
    b.fly:Hide()

    bar.buttons[el] = b
  end

  function bar:BuildFlyout(el)
    local b = self.buttons[el]
    local fly, active = b.fly, GetActive(el)
    local list = {}
    for _, entry in pairs(known[el]) do table.insert(list, entry) end
    table.insert(list, NONE)
    local size, spacing, dir = self.size, self.spacing, cfg.flyout
    local count = table.getn(list)
    local step = size + spacing

    for i = 1, count do
      local f = fly.buttons[i]
      if not f then
        f = CreateTotemButton(nil, fly)
        f:SetScript("OnClick", FlyOnClick)
        f:SetScript("OnEnter", FlyOnEnter)
        f:SetScript("OnLeave", FlyOnLeave)
        fly.buttons[i] = f
      end

      local isNone = list[i] == NONE
      f.entry = (not isNone) and list[i] or nil
      f.none = isNone and el or nil
      f:SetWidth(size)
      f:SetHeight(size)
      f:ClearAllPoints()
      if dir == "BOTTOM" then
        f:SetPoint("TOP", fly, "TOP", 0, -(i - 1) * step)
      elseif dir == "LEFT" then
        f:SetPoint("RIGHT", fly, "RIGHT", -(i - 1) * step, 0)
      elseif dir == "RIGHT" then
        f:SetPoint("LEFT", fly, "LEFT", (i - 1) * step, 0)
      else
        f:SetPoint("BOTTOM", fly, "BOTTOM", 0, (i - 1) * step)
      end

      f.icon:SetTexture(isNone and NONE_ICON or list[i].icon)
      if (isNone and not active) or (not isNone and list[i] == active) then
        f:SetBackdropBorderColor(COLOR[el][1], COLOR[el][2], COLOR[el][3], 1)
      else
        DefaultBorder(f)
      end
      f:Show()
    end

    for i = count + 1, table.getn(fly.buttons) do
      fly.buttons[i]:Hide()
    end

    local length = math.max(count * size + (count - 1) * spacing, 1)
    fly:ClearAllPoints()
    if dir == "BOTTOM" then
      fly:SetPoint("TOP", b, "BOTTOM", 0, -spacing)
      fly:SetWidth(size) fly:SetHeight(length)
    elseif dir == "LEFT" then
      fly:SetPoint("RIGHT", b, "LEFT", -spacing, 0)
      fly:SetWidth(length) fly:SetHeight(size)
    elseif dir == "RIGHT" then
      fly:SetPoint("LEFT", b, "RIGHT", spacing, 0)
      fly:SetWidth(length) fly:SetHeight(size)
    else
      fly:SetPoint("BOTTOM", b, "TOP", 0, spacing)
      fly:SetWidth(size) fly:SetHeight(length)
    end
  end

  function bar:Refresh()
    for _, el in pairs(GROUPS) do
      local b = self.buttons[el]
      local entry = GetActive(el)
      if known[el][1] then
        b.cdstart, b.cdduration = nil, nil
        -- [PerfFix] force the next tick to redraw the timer and secondary icon
        b.tcolor, b.secshowing = 0, nil
        -- PERF (local change): and the border, tint and secondary state
        b.tint, b.secstate, b.relicstate, b.cdend = nil, nil, nil, nil
        if entry then
          local eff = Effective(el) or entry
          b.icon:SetTexture(eff.icon)
          b.showing = eff
          b:SetBackdropBorderColor(COLOR[el][1], COLOR[el][2], COLOR[el][3], 1)
        else
          if b.secframe then b.secframe:Hide() end
          b.icon:SetTexture(NONE_ICON)
          b.icon:SetVertexColor(1, 1, 1)
          b.timer:SetText("")
          CooldownFrame_SetTimer(b.cd, 0, 0, 0)
          DefaultBorder(b)
        end
        self:BuildFlyout(el)
      end
    end
    if Wake then Wake(true) end   -- PERF (local change)
  end

  -- hide pfUI's own totem bar (pfTotems) while this bar is enabled
  local function SuppressDefaultTotems()
    local pft = pfUI.totems
    if not pft then return end

    if not pft.pfTotemBarHooked then
      pft.pfTotemBarHooked = true
      local origShow = pft.Show
      pft.Show = function(self)
        if cfg.enable == "1" then return self:Hide() end
        return origShow(self)
      end
    end

    if cfg.enable == "1" then
      pft:Hide()
    elseif pft.RefreshList then
      pft:RefreshList()
    end
  end

  function bar:UpdateConfig()
    SuppressDefaultTotems()
    if UpdateGUIDWatch then UpdateGUIDWatch() end   -- PERF (local change): range check on/off

    if cfg.enable ~= "1" then
      self:Hide()
      return
    end

    local size = tonumber(cfg.size) or 30
    local spacing = tonumber(cfg.spacing) or 2
    local horizontal = cfg.direction ~= "VERTICAL"
    self.size, self.spacing = size, spacing

    local shown, prev = 0, nil
    local order = ParseOrder()
    if cfg.reverse == "1" then
      local reversed = {}
      for i = table.getn(order), 1, -1 do table.insert(reversed, order[i]) end
      order = reversed
    end
    for _, el in ipairs(order) do
      local b = self.buttons[el]
      if known[el][1] and Enabled(el) and (el ~= "shield" or cfg.showshield == "1")
        and (el ~= "weapon" or cfg.showweapon == "1") and (el ~= "relic" or cfg.showrelic == "1") then
        shown = shown + 1
        b:SetWidth(size)
        b:SetHeight(size)
        b.cdbg:SetWidth(size - 3)
        b.cdbg:SetHeight(size - 3)
        if b.secframe then
          local corner = math.floor(size * .42 + .5)
          b.secframe:SetWidth(corner)
          b.secframe:SetHeight(corner)
        end
        b:ClearAllPoints()
        if not prev then
          b:SetPoint("TOPLEFT", self, "TOPLEFT", spacing, -spacing)
        elseif horizontal then
          b:SetPoint("LEFT", prev, "RIGHT", spacing, 0)
        else
          b:SetPoint("TOP", prev, "BOTTOM", 0, -spacing)
        end
        b:Show()
        prev = b
      else
        b.fly:Hide()
        b:Hide()
      end
    end

    if shown == 0 then
      self:Hide()
      return
    end

    local long = spacing + shown * (size + spacing)
    local short = size + spacing * 2
    self:SetWidth(horizontal and long or short)
    self:SetHeight(horizontal and short or long)

    if cfg.showbg == "1" then
      CreateBackdrop(self)
      self.backdrop:Show()
    elseif self.backdrop then
      self.backdrop:Hide()
    end

    self:Show()
    self:Refresh()
  end

  -- cooldowns, mana and totem timers
  local function FormatTime(remain)
    if remain >= 60 then return math.ceil(remain / 60) .. "m" end
    return math.floor(remain + .5)
  end

  -- PERF (local change): the shield / weapon caches moved above the cast
  -- logic. Their reset (and the bar redraw) now live in the "watch" frame below.

  -- timer text: only rebuilt (and set) when what it shows changes
  local function SetTimerText(b, color, value)
    if b.tcolor ~= color or b.tvalue ~= value then
      b.tcolor, b.tvalue = color, value
      b.timer:SetText(color and (color .. value .. "|r") or "")
    end
  end

  -- PERF (local change): the bar used to run on every frame (OnUpdate on the
  -- bar itself, 10 full passes a second). Now:
  --   * a small ticker frame holds the OnUpdate and is shown only while
  --     something counts down (a totem timer, the weapon enchant, a cooldown)
  --     and hidden otherwise, so an idle bar costs nothing;
  --   * while shown it works every 0.2 s, and only on the timers;
  --   * the rest (cooldown wheel, icon of the totem that will be cast,
  --     secondary corner icon, out-of-mana tint, totem item border, shield
  --     charges) is redrawn when an event says it changed, when a cooldown
  --     ends, and once a second as a fallback while the ticker runs.
  local ticker = CreateFrame("Frame", nil, bar)
  ticker:Hide()
  ticker.tick = 0

  function Wake(full)
    if full then ticker.full = true end
    ticker.tick = 0
    ticker:Show()
  end

  local function SetTint(b, r, g, bl)
    if b.tint ~= r then
      b.tint = r
      b.icon:SetVertexColor(r, g, bl)
    end
  end

  -- everything but the timers; returns nothing
  local function UpdateState(b, el, entry)
    if el == "relic" then
      -- glow the border while the selected totem item is equipped
      local on = entry.itemId == EquippedRelicId()
      if b.relicstate ~= on then
        b.relicstate = on
        if on then
          b:SetBackdropBorderColor(COLOR.relic[1], COLOR.relic[2], COLOR.relic[3], 1)
          b.icon:SetVertexColor(1, 1, 1)
        else
          DefaultBorder(b)
          b.icon:SetVertexColor(.6, .6, .6)
        end
      end
      return
    end

    -- the cooldown wheel stays on the primary
    local start, duration, enable = GetSpellCooldown(entry.index, BOOKTYPE_SPELL)
    if start ~= b.cdstart or duration ~= b.cdduration then
      b.cdstart, b.cdduration = start, duration
      CooldownFrame_SetTimer(b.cd, start, duration, enable)
    end
    -- end of a real cooldown (not the global one): the icon may switch back
    if start and start > 0 and duration and duration > 1.5 then
      b.cdend = start + duration
    else
      b.cdend = nil
    end

    -- icon: the totem that will really be cast
    local eff = Effective(el) or entry
    if b.showing ~= eff then
      b.showing = eff
      b.icon:SetTexture(eff.icon)
    end

    local sec = GetSecondary(el)
    b.sec = sec
    if b.secframe then
      local state = sec and (eff == sec and 2 or 1) or 0
      if sec and b.secshowing ~= sec then
        b.secshowing = sec
        b.secframe.icon:SetTexture(sec.icon)
      end
      if b.secstate ~= state then
        b.secstate = state
        if state == 2 then
          b.secframe:SetBackdropBorderColor(COLOR[el][1], COLOR[el][2], COLOR[el][3], 1)
          b.secframe.icon:SetVertexColor(1, 1, 1)
        elseif state == 1 then
          DefaultBorder(b.secframe)
          b.secframe.icon:SetVertexColor(.5, .5, .5)
        end
        if state == 0 then b.secframe:Hide() else b.secframe:Show() end
      end
    end

    if IsSpellUsable then
      local usable, oom = IsSpellUsable(eff.name)
      if usable == 0 and oom == 1 then
        SetTint(b, .4, .5, 1)
      else
        SetTint(b, 1, 1, 1)
      end
    end
  end

  -- the timer text; returns true while it counts down
  -- evt: this pass was asked for by an event (not the 1 s fallback)
  local function UpdateTimer(b, el, entry, now, evt)
    if el == "relic" then
      SetTimerText(b, nil, nil)
      return false
    end
    local tcolor, tvalue, busy
    if el == "shield" then
      -- charges of the active shield: they change with the auras, so they
      -- are only read when an event asks (PLAYER_AURAS_CHANGED wakes one)
      if not evt then return false end
      local charges = cfg.timer == "1" and ShieldChargesShown(entry, now)
      if charges then tcolor, tvalue = "|cffffffff", charges end
    elseif el == "weapon" then
      local left = cfg.timer == "1" and WeaponEnchantLeftShown(entry, now)
      if left and left > 0 then tcolor, tvalue, busy = "|cffffffff", FormatTime(left), true end
    elseif cfg.timer == "1" and GetTotemInfo then
      local active, name, tstart, tduration, icon = GetTotemInfo(SLOT[el])
      if active and tstart then
        local remain = tstart + tduration - now
        if remain > 0 then
          -- white: your active totem, red: out of range, grey: another totem
          local color = "|cffaaaaaa"
          local sec = b.sec
          local down = (tstart > 0 and SameTotem(entry, name, icon) and entry)
            or (sec and tstart > 0 and SameTotem(sec, name, icon) and sec)
          if down then
            color = OutOfRange(down) and "|cffff5555" or "|cffffffff"
          end
          tcolor, tvalue, busy = color, FormatTime(remain), true
        end
      end
    end
    SetTimerText(b, tcolor, tvalue)
    return busy
  end

  ticker:SetScript("OnUpdate", function()
    local now = GetTime()
    if this.tick > now then return end
    this.tick = now + .2

    local evt = this.full
    local full = evt or now >= (this.nextfull or 0)
    if full then
      this.full = nil
      this.nextfull = now + 1
    end

    local busy = false
    for i = 1, 7 do
      local el = GROUPS[i]
      local b = bar.buttons[el]
      local entry = b:IsShown() and GetActive(el)
      if entry then
        if full then UpdateState(b, el, entry) end
        if UpdateTimer(b, el, entry, now, evt) then busy = true end
        if b.cdend then
          if b.cdend > now then
            busy = true
            -- full pass right when the cooldown ends (icon back to primary)
            if b.cdend + .05 < this.nextfull then this.nextfull = b.cdend + .05 end
          else
            b.cdend = nil
            this.full = true
            busy = true
          end
        end
      end
    end
    if not busy and not this.full then this:Hide() end
  end)

  -- events that change what the bar shows
  local watch = CreateFrame("Frame")
  watch:RegisterEvent("PLAYER_AURAS_CHANGED")
  watch:RegisterEvent("UNIT_INVENTORY_CHANGED")
  watch:RegisterEvent("SPELL_UPDATE_COOLDOWN")
  watch:RegisterEvent("ACTIONBAR_UPDATE_USABLE")
  watch:RegisterEvent("UNIT_MANA")
  watch:RegisterEvent("SPELLCAST_STOP")
  if GetTotemInfo then watch:RegisterEvent("PLAYER_TOTEM_UPDATE") end
  watch:SetScript("OnEvent", function()
    if event == "PLAYER_AURAS_CHANGED" then
      shieldCache.t = -10
    elseif event == "UNIT_INVENTORY_CHANGED" then
      if arg1 ~= "player" then return end
      weaponCache.t = -10
      relicId.valid = nil
    elseif event == "UNIT_MANA" then
      if arg1 ~= "player" then return end
    end
    Wake(true)
  end)

  -- [[ events ]] --
  local events = CreateFrame("Frame")
  -- PERF (local change): the rescans run from this frame, shown only while
  -- one is pending (the events frame used to run an OnUpdate on every frame)
  local deferred = CreateFrame("Frame")
  deferred:Hide()
  local guidWatch   -- PERF (local change): combat log / Nampower events registered
  events:RegisterEvent("PLAYER_ENTERING_WORLD")
  events:RegisterEvent("SPELLS_CHANGED")
  events:RegisterEvent("LEARNED_SPELL_IN_TAB")
  events:SetScript("OnEvent", function()
    if event == "COMBAT_LOG_EVENT_UNFILTERED" then
      local _, sub, _, src, _, _, _, dst = CombatLogGetCurrentEventInfo()
      if sub == "UNIT_DIED" or sub == "UNIT_DESTROYED" then
        for el, guid in pairs(totemGUID) do
          if guid == dst then totemGUID[el] = nil end
        end
        return
      end
      -- creatures only (0xF1...): our totems are the source of their effects
      if src and string.sub(src, 1, 4) == "0xF1" then LearnGUID(src) end
      if sub == "SPELL_SUMMON" and dst then LearnGUID(dst) end
      return
    elseif event == "SPELL_GO_OTHER" then
      -- Nampower: a totem pulsing its spell (arg3 = caster GUID)
      if arg3 and string.sub(arg3, 1, 4) == "0xF1" then LearnGUID(arg3) end
      return
    elseif event == "AURA_CAST_ON_SELF" then
      -- Nampower: a totem aura landing on us (arg2 = caster GUID)
      if arg2 and string.sub(arg2, 1, 4) == "0xF1" then LearnGUID(arg2) end
      return
    elseif event == "PLAYER_TARGET_CHANGED" then
      if guidWatch then LearnUnit("target") end   -- PERF (local change)
      return
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
      if guidWatch then LearnUnit("mouseover") end
      return
    elseif event == "NAME_PLATE_UNIT_ADDED" then
      if guidWatch then LearnUnit(arg1) end
      return
    elseif event == "PLAYER_TOTEM_UPDATE" then
      -- slot emptied or a new totem in it: forget its GUID
      -- PERF (local change): also when another totem replaced it (it has a new GUID)
      local el = SLOT2EL[arg1]
      if el and GetTotemInfo then
        local _, _, start = GetTotemInfo(arg1)
        if not start or start <= 0 or start ~= totemStart[el] then totemGUID[el] = nil end
      end
      UpdateGUIDWatch()
      return
    elseif event == "BAG_UPDATE" or event == "UNIT_INVENTORY_CHANGED" or event == "GET_ITEM_INFO_RECEIVED" then
      if event ~= "UNIT_INVENTORY_CHANGED" or arg1 == "player" then
        -- PERF (local change): bag changes come in bursts (loot, potions,
        -- reagents): rescan the totem items once, 1 s after the first one
        if not deferred.bagAt then deferred.bagAt = GetTime() + 1 end
        deferred:Show()
      end
      return
    elseif event == "SPELL_CAST_EVENT" then
      -- queued casts bypass the CastSpellByName hook pfUI uses to track totems
      if arg1 == 1 and GetSpellNameAndRankForId and pfUI.api.libtotem then
        local name, rank = GetSpellNameAndRankForId(arg2)
        local entry = name and byname[name]
        if entry then pfUI.api.libtotem:CheckAddQueue(name, rank, entry.icon) end
      end
      return
    end
    deferred.dirty = true
    deferred:Show()
  end)

  -- PERF (local change): what identifies the totem item list
  local function RelicSignature()
    local sig = cfg.relic or ""
    for _, entry in pairs(known.relic) do
      sig = sig .. ";" .. entry.name .. ":" .. entry.itemId .. ":" .. (entry.bag or "e") .. ":" .. (entry.slot or "") .. ":" .. (entry.icon or "")
    end
    return sig
  end

  deferred:SetScript("OnUpdate", function()
    if this.dirty then
      this.dirty, this.bagAt = nil, nil
      this:Hide()
      Scan()
      bar:UpdateConfig()
    elseif this.bagAt then
      if GetTime() < this.bagAt then return end
      this.bagAt = nil
      this:Hide()
      local before = RelicSignature()
      ScanRelics()
      relicId.valid = nil
      if cfg.relic == "" and known.relic[1] then cfg.relic = known.relic[1].name end
      -- PERF (local change): rebuild the bar only when the list changed
      if RelicSignature() ~= before then bar:UpdateConfig() else Wake(true) end
    else
      this:Hide()
    end
  end)
  events:RegisterEvent("BAG_UPDATE")
  events:RegisterEvent("UNIT_INVENTORY_CHANGED")
  events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
  local canLearn = UnitGUID and UnitOwnerGUID and UnitCreatedBySpell and GetTotemInfo
  if canLearn then
    events:RegisterEvent("PLAYER_TOTEM_UPDATE")
    events:RegisterEvent("PLAYER_TARGET_CHANGED")
    events:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
    events:RegisterEvent("NAME_PLATE_UNIT_ADDED")
  end
  if hasNampower and GetSpellNameAndRankForId then
    events:RegisterEvent("SPELL_CAST_EVENT")
  end

  -- PERF (local change): the GUIDs are only used for the range check, and
  -- once a totem's GUID is known nothing more is needed until it changes.
  -- So the combat log (240,000 events in a raid hour) and Nampower's
  -- SPELL_GO_OTHER / AURA_CAST_ON_SELF are registered only while the range
  -- check is on and a totem that is down has no GUID yet.
  function UpdateGUIDWatch()
    local need = false
    if canLearn and UnitXP and cfg.rangecheck == "1" then
      for slot = 1, 4 do
        local _, _, start, _, icon = GetTotemInfo(slot)
        -- totems with no range (Stoneclaw, Grounding, Sentry) never need one
        if start and start > 0 and not totemGUID[SLOT2EL[slot]] and RANGE_FALLBACK[ShortTexture(icon)] ~= 0 then need = true break end
      end
    end
    if need == (guidWatch or false) then return end
    guidWatch = need or nil
    if need then
      if CombatLogGetCurrentEventInfo then events:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED") end
      if hasNampower then
        -- Nampower 4.5+ enables these events when they are registered
        events:RegisterEvent("SPELL_GO_OTHER")
        events:RegisterEvent("AURA_CAST_ON_SELF")
      end
    else
      if CombatLogGetCurrentEventInfo then events:UnregisterEvent("COMBAT_LOG_EVENT_UNFILTERED") end
      if hasNampower then
        events:UnregisterEvent("SPELL_GO_OTHER")
        events:UnregisterEvent("AURA_CAST_ON_SELF")
      end
    end
  end
  UpdateGUIDWatch()

  bar:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 160)
  UpdateMovable(bar, true)
  Scan()
  bar:UpdateConfig()

  -- [[ public API ]] --
  -- casts unless it is still up (same rules as cast-all); force = always cast
  local function CastElement(el, force)
    el = el and string.lower(el)
    if not VALID[el] or not Enabled(el) then return end
    local entry = ToCast(el, force)
    if entry then Cast(entry) end
  end

  local function Cycle(el, dir)
    local list = known[el]
    local count = list and table.getn(list) or 0
    if count == 0 then return end
    local current = GetActive(el)
    local idx = current and 1 or 0
    for i = 1, count do
      if list[i] == current then idx = i end
    end
    idx = idx + dir
    if idx > count then idx = 1 elseif idx < 1 then idx = count end
    SetActive(el, list[idx].name)
    Print(LABEL[el] .. ": " .. list[idx].name)
  end

  local function FindByName(el, query)
    query = string.lower(query)
    for _, entry in pairs(known[el] or {}) do
      if string.lower(entry.name) == query then return entry end
    end
    for _, entry in pairs(known[el] or {}) do
      if string.find(string.lower(entry.name), query, 1, true) then return entry end
    end
  end

  _G.pfTotemBar.CastAll = CastAll
  _G.pfTotemBar.Cast = CastElement
  _G.pfTotemBar.CastShield = function(force) CastElement("shield", force) end
  _G.pfTotemBar.CastTotems = CastTotems
  _G.pfTotemBar.CastWeapon = function(force) CastElement("weapon", force) end
  _G.pfTotemBar.EquipRelic = function() CastElement("relic") end
  _G.pfTotemBar.Next = function(el) if VALID[el] then Cycle(el, 1) end end
  _G.pfTotemBar.Prev = function(el) if VALID[el] then Cycle(el, -1) end end
  _G.pfTotemBar.SetActive = function(el, name)
    if VALID[el] and name and string.lower(name) == NONE then SetActive(el, NONE) return end
    local entry = VALID[el] and name and FindByName(el, name)
    if entry then SetActive(el, entry.name) end
  end
  _G.pfTotemBar.GetActive = function(el)
    local entry = VALID[el] and GetActive(el)
    return entry and entry.name
  end

  -- PERF (local change): /totembar perf -- measures, with ducielperf's
  -- GetAddOnAllocations, the Lua memory allocated by every way into this
  -- add-on: the macros / key bindings / API, the hook on pfUI's totem bar,
  -- the button clicks and tooltips, and the frame scripts. Wrappers are only
  -- installed between "/totembar perf" and the next "/totembar perf", so
  -- nothing is measured (and nothing costs) the rest of the time.
  local ADDON = "pfUI-TotemBar"
  local probe = { on = nil, calls = {}, bytes = {}, undo = {} }

  local function Alloc()
    local ok, b = pcall(GetAddOnAllocations, ADDON)
    return ok and tonumber(b) or 0
  end

  local function Measure(key, fn)
    return function(a1, a2, a3, a4)
      local before = Alloc()
      local r1, r2 = fn(a1, a2, a3, a4)
      local after = Alloc()
      probe.calls[key] = (probe.calls[key] or 0) + 1
      probe.bytes[key] = (probe.bytes[key] or 0) + after - before
      return r1, r2
    end
  end

  local function WrapField(t, field, key)
    local orig = t and t[field]
    if type(orig) ~= "function" then return end
    local wrapped = Measure(key, orig)
    t[field] = wrapped
    table.insert(probe.undo, function() if t[field] == wrapped then t[field] = orig end end)
  end

  local function WrapScript(frame, script, key)
    local orig = frame and frame:GetScript(script)
    if not orig then return end
    local wrapped = Measure(key, orig)
    frame:SetScript(script, wrapped)
    table.insert(probe.undo, function() if frame:GetScript(script) == wrapped then frame:SetScript(script, orig) end end)
  end

  local function ProbeStart(slash)
    probe.calls, probe.bytes, probe.undo = {}, {}, {}
    -- the slash command, by sub-command
    local orig = SlashCmdList["PFTOTEMBAR"]
    local wrapped = function(msg)
      local before = Alloc()
      orig(msg)
      local after = Alloc()
      local _, _, c = string.find(msg or "", "^%s*(%S*)")
      local key = "/totembar " .. string.lower(c or "")
      probe.calls[key] = (probe.calls[key] or 0) + 1
      probe.bytes[key] = (probe.bytes[key] or 0) + after - before
    end
    SlashCmdList["PFTOTEMBAR"] = wrapped
    table.insert(probe.undo, function() if SlashCmdList["PFTOTEMBAR"] == wrapped then SlashCmdList["PFTOTEMBAR"] = orig end end)
    -- the API (key bindings, /run, other add-ons)
    for _, f in pairs({ "CastAll", "Cast", "CastShield", "CastTotems", "CastWeapon", "EquipRelic", "Next", "Prev", "SetActive", "GetActive" }) do
      WrapField(_G.pfTotemBar, f, "pfTotemBar." .. f)
    end
    -- the hook on pfUI's own totem bar
    if pfUI.totems and pfUI.totems.pfTotemBarHooked then WrapField(pfUI.totems, "Show", "pfUI.totems:Show hook") end
    -- buttons, lists and frame scripts
    for _, el in pairs(GROUPS) do
      local b = bar.buttons[el]
      WrapScript(b, "OnClick", "button OnClick")
      WrapScript(b, "OnEnter", "button OnEnter")
      WrapScript(b, "OnLeave", "button OnLeave")
      WrapScript(b.fly, "OnUpdate", "list OnUpdate")
      for _, f in pairs(b.fly.buttons) do
        WrapScript(f, "OnClick", "list OnClick")
        WrapScript(f, "OnEnter", "list OnEnter")
        WrapScript(f, "OnLeave", "list OnLeave")
      end
    end
    WrapScript(ticker, "OnUpdate", "bar ticker OnUpdate")
    WrapScript(watch, "OnEvent", "bar events OnEvent")
    WrapScript(events, "OnEvent", "events OnEvent")
    WrapScript(deferred, "OnUpdate", "rescan OnUpdate")
    probe.start, probe.t = Alloc(), GetTime()
    probe.on = true
  end

  local function ProbeStop()
    local total = Alloc() - probe.start
    local secs = math.max(GetTime() - probe.t, .001)
    for i = table.getn(probe.undo), 1, -1 do probe.undo[i]() end
    probe.undo = {}
    probe.on = nil

    local keys, covered = {}, 0
    for key, b in pairs(probe.bytes) do
      table.insert(keys, key)
      covered = covered + b
    end
    table.sort(keys, function(a, b) return probe.bytes[a] > probe.bytes[b] end)
    Print(string.format("allocations over %.0f s: %.1f KB (%.2f KB/s)", secs, total / 1024, total / 1024 / secs))
    for _, key in ipairs(keys) do
      local b, n = probe.bytes[key], probe.calls[key]
      DEFAULT_CHAT_FRAME:AddMessage(string.format("  %s: %d calls, %.1f KB, %d B/call", key, n, b / 1024, n > 0 and b / n or 0))
    end
    DEFAULT_CHAT_FRAME:AddMessage(string.format("  |cffaaaaaanot covered by the above: %.1f KB|r", (total - covered) / 1024))
  end

  _G.SLASH_PFTOTEMBAR1 = "/totembar"
  _G.SLASH_PFTOTEMBAR2 = "/ptb"
  _G.SlashCmdList["PFTOTEMBAR"] = function(msg)
    local _, _, cmd, rest = string.find(msg or "", "^%s*(%S*)%s*(.-)%s*$")
    cmd = string.lower(cmd or "")
    if cmd == "item" then cmd = "relic" end

    if cmd == "perf" then
      if type(GetAddOnAllocations) ~= "function" then
        Print("needs ducielperf's GetAddOnAllocations (alloctrack=1 in ducielperf.cfg).")
      elseif probe.on then
        ProbeStop()
      else
        ProbeStart()
        Print("measuring. Play normally, then type /totembar perf again for the report.")
      end
    elseif cmd == "all" then
      CastAll()
    elseif cmd == "totems" then
      CastTotems(string.lower(rest) == "force")
    elseif VALID[cmd] then
      CastElement(cmd, string.lower(rest) == "force")
    elseif (cmd == "next" or cmd == "prev") and VALID[string.lower(rest)] then
      Cycle(string.lower(rest), cmd == "next" and 1 or -1)
    elseif cmd == "set" then
      local _, _, el, name = string.find(rest, "^(%a+)%s+(.+)$")
      el = el and string.lower(el)
      if el and VALID[el] and name and string.lower(name) == NONE then
        SetActive(el, NONE)
        Print(LABEL[el] .. ": " .. T["None"])
        return
      end
      local entry = el and VALID[el] and FindByName(el, name)
      if entry then
        SetActive(el, entry.name)
        Print(LABEL[el] .. ": " .. entry.name)
      else
        Print("unknown element or spell. Examples: /totembar set fire searing, /totembar set shield water")
      end
    elseif cmd == "list" then
      for _, el in ipairs(ParseOrder()) do
        local entry = GetActive(el)
        Print(LABEL[el] .. ": " .. (entry and entry.name or "-") .. (cfg["all_" .. el] == "1" and "" or " (not in cast-all)"))
      end
    elseif cmd == "debug" then
      Print("UnitXP: " .. (UnitXP and "yes" or "|cffff5555no|r") ..
        ", UnitOwnerGUID: " .. (UnitOwnerGUID and "yes" or "|cffff5555no|r") ..
        ", combat log: " .. (CombatLogGetCurrentEventInfo and "yes" or "|cffff5555no|r") ..
        ", range check: " .. (cfg.rangecheck == "1" and "on" or "off"))
      for _, el in pairs(ELEMENTS) do
        local entry = GetActive(el)
        -- fix (local change): the loop variable "_" was overwritten here, which
        -- broke pairs() in Lua 5.0 ("invalid key for `next'") after the first element
        local name, start, sid, skip
        if GetTotemInfo then skip, name, start, skip, skip, skip, sid = GetTotemInfo(SLOT[el]) end
        local guid = totemGUID[el]
        local dist
        if guid and UnitXP then
          local ok, d = pcall(UnitXP, "distanceBetween", "player", guid, "AoE")
          dist = ok and d
        end
        DEFAULT_CHAT_FRAME:AddMessage(string.format("  %s: active=%s range=%s | slot=%s spell=%s | guid=%s dist=%s | down=%s out=%s",
          LABEL[el], entry and entry.name or "-", entry and tostring(entry.range) or "-",
          (start and start > 0) and tostring(name) or "empty", tostring(sid),
          tostring(guid), dist and string.format("%.1f", dist) or "-",
          entry and (ActiveTotemDown(entry) and "yes" or "no") or "-",
          entry and (OutOfRange(entry) and "|cffff5555yes|r" or "no") or "-"))
      end
      for _, el in pairs(ELEMENTS) do
        local sec = GetSecondary(el)
        local primary = GetActive(el)
        if sec then
          DEFAULT_CHAT_FRAME:AddMessage(string.format("  %s secondary: %s | primary on cooldown=%s | next cast=%s",
            LABEL[el], sec.name, primary and (OnCooldown(primary) and "yes" or "no") or "-",
            (Effective(el) or {}).name or "-"))
        end
      end
      local sh = GetActive("shield")
      DEFAULT_CHAT_FRAME:AddMessage(string.format("  %s: active=%s charges=%s refresh at <= %s",
        LABEL.shield, sh and sh.name or "-", sh and tostring(ShieldCharges(sh)) or "-", tostring(cfg.shieldcharges)))
      local wp = GetActive("weapon")
      local mh = GetEquippedItem and GetEquippedItem("player", 16)
      local ids = ""
      if wp and wp.enchants then for id in pairs(wp.enchants) do ids = ids .. id .. " " end end
      DEFAULT_CHAT_FRAME:AddMessage(string.format("  %s: active=%s ids=%s | weapon enchant=%s left=%s | refresh at <= %s min",
        LABEL.weapon, wp and wp.name or "-", ids ~= "" and ids or "-",
        mh and tostring(mh.tempEnchantId) or "-", wp and tostring(WeaponEnchantLeft(wp)) or "-", tostring(cfg.weaponremain)))
    elseif cmd == "scan" then
      Scan()
      bar:UpdateConfig()
      Print("spellbook rescanned.")
    else
      Print("commands:")
      DEFAULT_CHAT_FRAME:AddMessage("  /totembar all |cffaaaaaa- cast everything ticked in Cast All that needs a refresh")
      DEFAULT_CHAT_FRAME:AddMessage("  /totembar totems [force] |cffaaaaaa- cast the 4 active totems that need a refresh (no shield)")
      DEFAULT_CHAT_FRAME:AddMessage("  /totembar earth|fire|water|air |cffaaaaaa- cast the active totem of an element if it needs a refresh")
      DEFAULT_CHAT_FRAME:AddMessage("  /totembar shield |cffaaaaaa- cast the active shield if it is gone / low on charges")
      DEFAULT_CHAT_FRAME:AddMessage("  /totembar weapon |cffaaaaaa- cast the active weapon enchant if it is gone / about to expire")
      DEFAULT_CHAT_FRAME:AddMessage("  /totembar relic |cffaaaaaa- equip the active totem item (alias: /totembar item)")
      DEFAULT_CHAT_FRAME:AddMessage("  /totembar <element|shield> force |cffaaaaaa- cast it even if it is still up")
      DEFAULT_CHAT_FRAME:AddMessage("  /totembar next|prev <element> |cffaaaaaa- cycle the active totem")
      DEFAULT_CHAT_FRAME:AddMessage("  /totembar set <element> <name|none> |cffaaaaaa- e.g. /totembar set air windfury")
      DEFAULT_CHAT_FRAME:AddMessage("  /totembar list |cffaaaaaa- show the active totems")
      DEFAULT_CHAT_FRAME:AddMessage("  /totembar scan |cffaaaaaa- rescan the spellbook")
      DEFAULT_CHAT_FRAME:AddMessage("  /totembar debug |cffaaaaaa- show totem tracking and range info")
      DEFAULT_CHAT_FRAME:AddMessage("  /totembar perf |cffaaaaaa- start / stop measuring this add-on's memory allocations (ducielperf)")
    end
  end

  -- [[ pfUI config GUI ]] --
  if pfUI.gui and pfUI.gui.CreateGUIEntry then
    local positions = {
      "TOP:" .. T["Top"],
      "BOTTOM:" .. T["Bottom"],
      "LEFT:" .. T["Left"],
      "RIGHT:" .. T["Right"],
    }

    local function TotemValues(el)
      return function()
        local values = {}
        for _, entry in pairs(known[el]) do
          table.insert(values, entry.name .. ":" .. entry.name)
        end
        table.insert(values, NONE .. ":" .. NONE_TEXT)
        return values
      end
    end

    local update = function() bar:UpdateConfig() end

    pfUI.gui.CreateGUIEntry(T["Thirdparty"], T["Totem Bar"], function()
      local CreateConfig = pfUI.gui.CreateConfig

      CreateConfig(update, T["Enable Totem Bar (hides pfUI Totem Icons)"], cfg, "enable", "checkbox")

      CreateConfig(nil, T["Active Totems"], nil, nil, "header")
      for _, el in pairs(ELEMENTS) do
        CreateConfig(update, LABEL[el] .. " " .. T["Totem"], cfg, el, "dropdown", TotemValues(el))
      end
      CreateConfig(update, T["Shield"], cfg, "shield", "dropdown", TotemValues("shield"))
      CreateConfig(update, T["Weapon Enchant"], cfg, "weapon", "dropdown", TotemValues("weapon"))
      CreateConfig(update, T["Totem Item"], cfg, "relic", "dropdown", TotemValues("relic"))

      CreateConfig(nil, T["Cast All (/totembar all)"], nil, nil, "header")
      for _, el in pairs(GROUPS) do
        CreateConfig(update, T["Include"] .. " " .. LABEL[el], cfg, "all_" .. el, "checkbox")
      end
      CreateConfig(update, T["Cast Order (also the bar order)"], cfg, "order", nil, nil, nil, nil, "STRING")
      CreateConfig(update, T["Skip Totems That Are Still Active"], cfg, "skipactive", "checkbox")
      CreateConfig(update, T["...Unless Less Than X Seconds Left (0 = only when gone)"], cfg, "skipremain")
      CreateConfig(update, T["...Or You Are Out Of Its Range (UnitXP)"], cfg, "rangecheck", "checkbox")

      CreateConfig(nil, T["Shield (/totembar shield)"], nil, nil, "header")
      CreateConfig(update, T["Enable Shield"], cfg, "enable_shield", "checkbox")
      CreateConfig(update, T["Refresh At X Charges Or Less (0 = only when gone)"], cfg, "shieldcharges")
      CreateConfig(update, T["Show Shield Button"], cfg, "showshield", "checkbox")

      CreateConfig(nil, T["Weapon Enchant (/totembar weapon)"], nil, nil, "header")
      CreateConfig(update, T["Enable Weapon Enchant"], cfg, "enable_weapon", "checkbox")
      CreateConfig(update, T["Refresh At X Minutes Or Less Left (0 = only when gone)"], cfg, "weaponremain")
      CreateConfig(update, T["Show Weapon Enchant Button"], cfg, "showweapon", "checkbox")

      CreateConfig(nil, T["Totem Item Swap (/totembar relic)"], nil, nil, "header")
      CreateConfig(update, T["Enable Totem Item Swap"], cfg, "enable_relic", "checkbox")
      CreateConfig(update, T["Show Totem Item Button"], cfg, "showrelic", "checkbox")

      CreateConfig(nil, T["Layout"], nil, nil, "header")
      CreateConfig(update, T["Button Size"], cfg, "size")
      CreateConfig(update, T["Spacing"], cfg, "spacing", "dropdown", pfUI.gui.dropdowns.spacing)
      CreateConfig(update, T["Bar Direction"], cfg, "direction", "dropdown", pfUI.gui.dropdowns.orientation)
      CreateConfig(update, T["Reverse Button Order"], cfg, "reverse", "checkbox")
      CreateConfig(update, T["Totem List Direction"], cfg, "flyout", "dropdown", positions)
      CreateConfig(update, T["Open Totem List On Mouseover"], cfg, "hover", "checkbox")
      CreateConfig(update, T["Show Totem Timers"], cfg, "timer", "checkbox")
      CreateConfig(update, T["Show Background"], cfg, "showbg", "checkbox")
    end)
  end
end)
