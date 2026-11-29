-- Ade Alts: localization.
-- Strings are written in English in the code and used as the lookup key: AA.T("Bank") returns
-- the Russian text when the language is Russian and the text itself otherwise.
-- Internal data (profession, recipe, class and cooldown names) stays English; only what is
-- shown on screen is translated.
local AA = AdeAlts

local RU = {
  -- main window
  ["Cooldowns"] = "Кулдауны",
  ["Settings"] = "Настройки",
  ["Search items:"] = "Поиск предметов:",
  ["name of an item in bags or bank of any alt"] = "название предмета в сумках или банке любого персонажа",
  ["Sort by:"] = "Сорт.:",
  ["Sort:"] = "Сорт.:",
  ["Level"] = "Ур.",
  ["Name"] = "Имя",
  ["never"] = "никогда",
  ["just now"] = "только что",
  ["%s ago"] = "%s назад",
  ["updated %s"] = "обновлено %s",
  ["Lv %s %s"] = "Ур. %s %s",
  ["Level %s %s"] = "Уровень %s %s",
  ["character data: %s"] = "данные персонажа: %s",
  ["%dd %dh"] = "%dд %dч",
  ["%dh %dm"] = "%dч %dм",
  ["%dm"] = "%dм",
  ["%ds"] = "%dс",
  ["Total gold of %d alts:  %s"] = "Всего золота у персонажей (%d):  %s",
  ["SuperWoW file sync: |cff40ff40on|r"] = "Синхронизация через файл SuperWoW: |cff40ff40вкл|r",
  ["SuperWoW file sync: |cffff6060off|r (data of other accounts will not update)"] =
    "Синхронизация через файл SuperWoW: |cffff6060выкл|r (данные других аккаунтов не обновятся)",

  -- tabs / boxes
  ["Bags & Bank"] = "Сумки и банк",
  ["Equipment"] = "Экипировка",
  ["Professions"] = "Профессии",
  ["Inventory"] = "Инвентарь",
  ["Bank"] = "Банк",
  ["Bags"] = "Сумки",
  ["Bag"] = "Сумка",
  ["Backpack"] = "Рюкзак",
  ["%d of %d slots used (%d free)"] = "Занято ячеек: %d из %d (свободно: %d)",
  ["Not cached yet.\nLog in on this character once."] = "Данных ещё нет.\nЗайдите один раз на этом персонаже.",
  ["Bank not cached yet.\nOpen the bank on this character once."] = "Банк ещё не сохранён.\nОткройте банк на этом персонаже один раз.",
  ["Equipment not cached yet.\nLog in on this character once."] = "Экипировка ещё не сохранена.\nЗайдите один раз на этом персонаже.",
  ["No professions cached yet.\nLog in on this character once."] = "Профессий ещё нет.\nЗайдите один раз на этом персонаже.",

  -- search
  ["No items matching \"%s\" in cached bags / banks."] = "Нет предметов по запросу \"%s\" в сохранённых сумках / банках.",
  ["%d stack group(s), %d item(s) on %d alt(s)   |cff808080(item   count   alt   location)|r"] =
    "Групп: %d, предметов: %d, персонажей: %d   |cff808080(предмет   кол-во   персонаж   где)|r",
  ["recipe"] = "рецепт",

  -- equipment
  ["Equipped gear"] = "Надетая экипировка",
  ["Head"] = "Голова", ["Neck"] = "Шея", ["Shoulders"] = "Плечи", ["Back"] = "Спина",
  ["Chest"] = "Грудь", ["Wrists"] = "Запястья", ["Hands"] = "Кисти рук", ["Waist"] = "Пояс",
  ["Legs"] = "Ноги", ["Feet"] = "Ступни", ["Ring 1"] = "Кольцо 1", ["Ring 2"] = "Кольцо 2",
  ["Trinket 1"] = "Аксессуар 1", ["Trinket 2"] = "Аксессуар 2", ["Main hand"] = "Правая рука",
  ["Off hand"] = "Левая рука", ["Ranged"] = "Дальний бой",

  -- professions
  ["professions: not scanned yet"] = "профессии: ещё не сканировались",
  ["no professions"] = "нет профессий",
  ["Known"] = "Знает",
  ["Missing"] = "Не знает",
  ["%d known, |cffff8040%d missing|r"] = "изучено: %d, |cffff8040не изучено: %d|r",
  ["%d recipes known"] = "изучено рецептов: %d",
  ["recipes not scanned yet"] = "рецепты ещё не сканировались",
  ["Missing recipes: %s"] = "Неизученные рецепты: %s",
  ["Known recipes: %s"] = "Изученные рецепты: %s",
  ["Recipes"] = "Рецепты",
  ["%s has no recipes to track."] = "У профессии «%s» нет отслеживаемых рецептов.",
  ["No recipe database for %s."] = "Нет базы рецептов для профессии «%s».",
  ["%d missing, updated %s"] = "не изучено: %d, обновлено %s",
  ["%d known, updated %s"] = "изучено: %d, обновлено %s",
  ["Nothing missing!"] = "Всё изучено!",
  ["Recipes not scanned yet.\nOpen the %s window on %s once\n(clear its filters first)."] =
    "Рецепты ещё не сканировались.\nОткройте окно «%s» на персонаже %s\n(предварительно сбросьте фильтры).",
  ["Requires %s (%d)  - skill %d"] = "Требуется %s (%d)  - навык %d",
  ["Requires %s (%d)"] = "Требуется %s (%d)",
  ["Requires character level %d"] = "Требуется уровень персонажа: %d",
  ["Source: %s"] = "Источник: %s",
  ["recipe item #%d"] = "предмет-рецепт #%d",
  ["%s  |cff40ff40knows it|r"] = "%s  |cff40ff40знает|r",
  ["%s  |cffff6060needs %d  (has %d)|r"] = "%s  |cffff6060нужно %d  (есть %d)|r",
  ["%s  |cffffd100can learn now|r"] = "%s  |cffffd100может выучить|r",

  -- recipe sources
  ["Learned automatically"] = "Изучается автоматически",
  ["Quest"] = "Задание",
  ["Trainer"] = "Тренер",
  ["World object"] = "Объект мира",
  ["Crafted by an engineer"] = "Создаётся инженером",
  ["Drop"] = "Добыча с монстров",
  ["Fishing"] = "Рыбная ловля",
  ["Gift"] = "Подарок",
  ["Pickpocketing"] = "Карманная кража",
  ["Vendor"] = "Торговец",
  ["Unknown"] = "Неизвестно",
  ["Treasure chest"] = "Сундук",

  -- profession names
  ["Alchemy"] = "Алхимия", ["Blacksmithing"] = "Кузнечное дело", ["Cooking"] = "Кулинария",
  ["Enchanting"] = "Наложение чар", ["Engineering"] = "Инженерное дело", ["First Aid"] = "Первая помощь",
  ["Leatherworking"] = "Кожевничество", ["Mining"] = "Горное дело", ["Tailoring"] = "Портняжное дело",
  ["Herbalism"] = "Травничество", ["Skinning"] = "Снятие шкур", ["Jewelcrafting"] = "Ювелирное дело",
  ["Poisons"] = "Яды", ["Survival"] = "Выживание", ["Lockpicking"] = "Взлом замков",

  -- classes
  ["Warrior"] = "Воин", ["Paladin"] = "Паладин", ["Hunter"] = "Охотник", ["Rogue"] = "Разбойник",
  ["Priest"] = "Жрец", ["Shaman"] = "Шаман", ["Mage"] = "Маг", ["Warlock"] = "Чернокнижник",
  ["Druid"] = "Друид",

  -- cooldowns / alert / minimap
  ["Profession Cooldowns"] = "Кулдауны профессий",
  ["No data yet. Open a profession window on each character."] = "Данных нет. Откройте окно профессии на каждом персонаже.",
  ["(no cooldowns recorded)"] = "(кулдаунов нет)",
  ["Ready"] = "Готово",
  ["Cooldowns ready!"] = "Кулдауны готовы!",
  ["Close"] = "Закрыть",
  ["Nothing is ready right now.\nOpen a profession window on each character\nto record its cooldowns."] =
    "Сейчас ничего не готово.\nОткройте окно профессии на каждом\nперсонаже, чтобы записать кулдауны.",
  ["Ade Alts - cooldowns"] = "Ade Alts - кулдауны",
  ["No cooldowns recorded yet"] = "Кулдаунов пока нет",
  ["Left: window   Right: sync   Drag: move"] = "ЛКМ: окно   ПКМ: синхронизация   Перетащить: двигать",
  ["synced."] = "синхронизировано.",
  ["%s is ready!"] = "%s: готово!",

  -- settings
  ["Ade Alts settings"] = "Настройки Ade Alts",
  ["Window scale"] = "Масштаб окна",
  ["Background opacity"] = "Непрозрачность фона",
  ["Window width"] = "Ширина окна",
  ["Window height"] = "Высота окна",
  ["Cooldowns window opacity"] = "Непрозрачность окна кулдаунов",
  ["%s: %d%%"] = "%s: %d%%",
  ["%s: %d px"] = "%s: %d пикс.",
  ["Background color"] = "Цвет фона",
  ["Window style"] = "Стиль окон",
  ["Auto: pfUI look if pfUI is installed, classic Blizzard look otherwise."] =
    "Авто: вид pfUI, если он установлен, иначе классический вид Blizzard.",
  ["Auto"] = "Авто",
  ["Language"] = "Язык",
  ["Reset"] = "Сброс",
  ["Import"] = "Импорт",
  ["Copy (Ctrl+C) to export, or paste (Ctrl+V) and press Import"] =
    "Скопируйте (Ctrl+C) для экспорта или вставьте (Ctrl+V) и нажмите «Импорт»",

  -- tooltips
  ["On alts:"] = "У альтов:",
  ["  ... and %d more"] = "  ... и ещё %d",
  ["bags %d"] = "сумки %d",
  ["bank %d"] = "банк %d",
  ["%s recipes not scanned"] = "рецепты «%s» не сканировались",
  ["already known"] = "уже знает",
  ["needs %s %d (has %d)"] = "нужно: %s %d (есть %d)",
  ["can learn now"] = "может выучить",

  -- chat messages
  ["synced (shared file: %s, chat sync %s)."] = "синхронизировано (общий файл: %s, синхронизация через чат: %s).",
  ["on"] = "вкл", ["off"] = "выкл",
  ["SuperWoW file sync: |cff40ff40ON|r (imports\\%s.txt, shared by all accounts in this game folder)"] =
    "Синхронизация через файл SuperWoW: |cff40ff40ВКЛ|r (imports\\%s.txt, общий для всех аккаунтов в этой папке игры)",
  ["SuperWoW file sync: |cffff6060OFF|r (SuperWoW not detected). Only guild/party/raid chat sync works."] =
    "Синхронизация через файл SuperWoW: |cffff6060ВЫКЛ|r (SuperWoW не найден). Работает только синхронизация через чат гильдии/группы/рейда.",
  ["%d character(s) known."] = "Известно персонажей: %d.",
  ["minimap button hidden."] = "кнопка у миникарты скрыта.",
  ["minimap button shown."] = "кнопка у миникарты показана.",
  ["login alert disabled."] = "оповещение при входе выключено.",
  ["login alert enabled."] = "оповещение при входе включено.",
  ["cooldowns of this character reset to Ready."] = "кулдауны этого персонажа сброшены на «Готово».",
  ["removed %d character(s); they will not come back from other accounts (a new character with the same name is fine)."] =
    "удалено персонажей: %d; из других аккаунтов они не вернутся (новый персонаж с тем же именем допускается).",
  ["no longer ignoring %d character(s)."] = "больше не игнорируется персонажей: %d.",
  ["window style: %s  -  use /ade style auto | blizz | pfui"] = "стиль окон: %s  -  /ade style auto | blizz | pfui",
  ["window style: %s (pfUI look)"] = "стиль окон: %s (вид pfUI)",
  ["window style: %s (Blizzard look)"] = "стиль окон: %s (вид Blizzard)",
  ["guild / party / raid sync |cff40ff40ON|r (cooldowns are sent to and accepted from guild / party / raid)."] =
    "синхронизация через чат гильдии / группы / рейда |cff40ff40ВКЛ|r (кулдауны отправляются и принимаются из гильдии / группы / рейда).",
  ["guild / party / raid sync |cffff6060OFF|r (default; nothing is sent or accepted from chat)."] =
    "синхронизация через чат гильдии / группы / рейда |cffff6060ВЫКЛ|r (по умолчанию; через чат ничего не отправляется и не принимается).",
  ["imported %d record(s)."] = "импортировано записей: %d.",
  ["language: %s"] = "язык: %s",
  ["HELP"] = "/ade - окно персонажей | cd (кулдауны) | find <предмет> | list | sync | scan | status | debug | bags | chat | lang | style | unignore <имя> | export | import | minimap | alert | reset | del <имя>",
}

-- Russian profession names -> English (in case the client reports them in Russian)
local PROFS = { "Alchemy", "Blacksmithing", "Cooking", "Enchanting", "Engineering", "First Aid",
  "Leatherworking", "Mining", "Tailoring", "Herbalism", "Skinning", "Jewelcrafting", "Poisons",
  "Survival", "Lockpicking", "Fishing" }
local RU2EN = {}
for _, en in ipairs(PROFS) do
  if RU[en] then RU2EN[RU[en]] = en end
end
function AA.CanonProf(name)
  return RU2EN[name] or name
end
AA.RU = RU

AA.LANGS = { "auto", "en", "ru" }

-- language in use: the saved choice, else the client locale
function AA.Lang()
  local l = AA.db and AA.db.lang
  if l == "en" or l == "ru" then return l end
  if GetLocale and GetLocale() == "ruRU" then return "ru" end
  return "en"
end

function AA.T(s)
  if AA.curLang == "ru" then
    local r = RU[s]
    if r then return r end
  end
  return s
end

-- formatted: AA.TF("Lv %s %s", 60, "Mage")
function AA.TF(s, a, b, c, d)
  return string.format(AA.T(s), a, b, c, d)
end

-- profession display name (data keeps the English name)
function AA.PN(name)
  return AA.T(name)
end

-- text objects whose label must change when the language changes
AA.tregs = {}
function AA.SetT(obj, s)
  obj.tkey = s
  obj:SetText(AA.T(s))
  table.insert(AA.tregs, obj)
end

function AA.Relabel()
  AA.curLang = AA.Lang()
  if AA.ClearNameCache then AA.ClearNameCache() end
  for _, o in ipairs(AA.tregs) do
    if o.tkey then o:SetText(AA.T(o.tkey)) end
  end
  if AA.UpdateStyleBtn then AA.UpdateStyleBtn() end
  if AA.UpdateLangBtn then AA.UpdateLangBtn() end
  if AA.LoadConfigUI then AA.LoadConfigUI() end
  if AA.RefreshManager then AA.RefreshManager() end
  if AA.RefreshCD then AA.RefreshCD() end
end

function AA.SetLang(l)
  if l ~= "en" and l ~= "ru" then l = nil end
  if AA.db then AA.db.lang = l end
  AA.Relabel()
end

AA.curLang = AA.Lang()

----------------------------------------------------------------------
-- names as the client shows them (item / recipe / cooldown names by id)
-- Item and recipe names are stored in English; in Russian mode the real name is read from the
-- client's own tooltip for the same id, so it matches what the game shows. Falls back to English.
----------------------------------------------------------------------
local scan
local cache = {}
local RETRY = 30

local function TipName(link)
  if not scan then
    scan = CreateFrame("GameTooltip", "AdeAltsScanTip", UIParent, "GameTooltipTemplate")
  end
  scan:SetOwner(UIParent, "ANCHOR_NONE")
  scan:ClearLines()
  local ok = pcall(scan.SetHyperlink, scan, link)
  local fs = getglobal("AdeAltsScanTipTextLeft1")
  local t = ok and fs and fs:GetText()
  scan:Hide()
  if t and t ~= "" and t ~= RETRIEVING_ITEM_INFO then return t end
  return nil
end

local function Cached(key, link)
  local e = cache[key]
  if e then
    if e.n then return e.n end
    if GetTime() - e.t < RETRY then return nil end
  end
  local n = TipName(link)
  cache[key] = { n = n, t = GetTime() }
  return n
end

function AA.ClearNameCache() cache = {} end

-- item name by id
function AA.LocItem(id, fallback)
  if AA.curLang ~= "ru" or not id then return fallback end
  return Cached("i" .. id, "item:" .. id) or fallback
end

-- craft record { spellId, name, skill, ..., resultItem }
function AA.LocCraft(cr, fallback)
  if AA.curLang ~= "ru" or not cr then return fallback end
  if cr[5] and cr[5] > 0 then
    local n = Cached("i" .. cr[5], "item:" .. cr[5])
    if n then return n end
  end
  return Cached("s" .. cr[1], "enchant:" .. cr[1]) or fallback
end

-- recipe entry from AA.RecipeList
function AA.RecName(e)
  return AA.LocCraft(e.cr, e.name)
end

-- tracked cooldown name (Salt Shaker, Mooncloth, Transmute ...)
function AA.CDName(key)
  if AA.curLang ~= "ru" then return key end
  for id, it in pairs(AA.ITEMS) do
    if it.key == key then return AA.LocItem(id, key) end
  end
  local hits = AA.RIndex and AA.RIndex().byAny[string.lower(key)]
  if hits and hits[1] then return AA.LocCraft(hits[1].c, key) end
  return key
end

-- lower case that also handles Cyrillic (UTF-8: string.lower leaves it untouched)
function AA.Lower(s)
  s = string.lower(s)
  s = string.gsub(s, "\208([\144-\159])", function(c) return "\208" .. string.char(string.byte(c) + 32) end)
  s = string.gsub(s, "\208([\160-\175])", function(c) return "\209" .. string.char(string.byte(c) - 32) end)
  s = string.gsub(s, "\208\129", "\209\145")
  return s
end
