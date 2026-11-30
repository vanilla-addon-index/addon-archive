-- pfUI-Clique: binds left / right / middle click and mouse wheel up / down
-- on every pfUI unit frame (player, target, party, raid, pet, focus ...) to
-- a spell from the player's spellbook, optionally behind a modifier key.
--
-- Clicks use the same secure attributes pfUI's own click casting writes
-- ([mod-]typeN = "spell", [mod-]spellN = name, cast at the frame's "unit").
-- pfUI rewrites those attributes in EnableScripts whenever a frame's config
-- updates, so the module wraps that method and lays its bindings over
-- pfUI's afterwards. A binding with a modifier only sets the modified
-- attributes, so the plain click keeps pfUI's target / menu.
-- The wheel has no attribute path, so it casts from an OnMouseWheel script.

pfUI:RegisterModule("clickspells", "vanilla", function()
  local KEYS = { "left", "right", "middle", "wheelup", "wheeldown" }
  local LABELS = {
    left = "Left Click", right = "Right Click", middle = "Middle Click",
    wheelup = "Mouse Wheel Up", wheeldown = "Mouse Wheel Down",
  }

  for _, key in ipairs(KEYS) do
    pfUI:UpdateConfig("clickspells", nil, key, "")
    pfUI:UpdateConfig("clickspells", nil, key .. "_mod", "")
  end

  local config = C.clickspells
  local BOOK = BOOKTYPE_SPELL or "spell"

  -- config key -> mouse button id of the secure attributes
  local buttons = { left = 1, right = 2, middle = 3 }

  local modDown = { shift = IsShiftKeyDown, alt = IsAltKeyDown, ctrl = IsControlKeyDown }
  local MODIFIERS = { ":" .. NONE, "shift:Shift", "alt:Alt", "ctrl:Ctrl" }

  local function Modifier(key)
    local mod = config[key .. "_mod"]
    return modDown[mod] and mod or ""
  end

  local function ModifierHeld(mod)
    return mod == "" or modDown[mod]()
  end

  -- Clique drives pfUI's frames through its own OnClick, which ignores the
  -- attributes; leave the clicks to it and only add the wheel.
  local clique = IsAddOnLoaded("Clique")

  local function CastOnUnit(spell, unit)
    if C_Spell and C_Spell.CastAtUnit then
      C_Spell.CastAtUnit(spell, unit)
    else
      CastSpellByName(spell, unit)
    end
  end

  -- [ mouse wheel ]
  local function OnMouseWheel()
    local key = (arg1 or 0) > 0 and "wheelup" or "wheeldown"
    local spell = config[key]
    if not spell or spell == "" or not ModifierHeld(Modifier(key)) then return end

    local unit = this:GetAttribute("unit") or ((this.label or "") .. (this.id or ""))
    if unit == "" or not UnitExists(unit) then return end

    CastOnUnit(spell, unit)
  end

  local function HasWheel()
    return config.wheelup ~= "" or config.wheeldown ~= ""
  end

  -- Whether the frames should take the wheel now: a frame that takes it
  -- stops the camera from zooming while the cursor is over it, so a wheel
  -- binding behind a modifier only takes it while the modifier is held.
  local function WheelWanted()
    for _, key in ipairs({ "wheelup", "wheeldown" }) do
      if config[key] ~= "" and ModifierHeld(Modifier(key)) then return true end
    end
    return false
  end

  local wheelOn = false

  local function SetWheel(frame)
    if not frame:GetName() then return end
    if HasWheel() then
      frame:SetScript("OnMouseWheel", OnMouseWheel)
      frame:EnableMouseWheel(wheelOn)
    elseif frame:GetScript("OnMouseWheel") == OnMouseWheel then
      frame:SetScript("OnMouseWheel", nil)
      frame:EnableMouseWheel(false)
    end
  end

  -- watches the modifiers while a wheel binding needs one
  local poll = CreateFrame("Frame")
  local function PollWheel()
    local wanted = WheelWanted()
    if wanted == wheelOn then return end
    wheelOn = wanted
    for _, frame in pairs(pfUI.uf.frames) do SetWheel(frame) end
  end

  -- [ clicks ]
  -- removes the attributes this module set on a frame last time, so pfUI
  -- (which only ever sets, never clears) starts from a clean frame
  local function Clear(frame)
    if not frame.clickspells then return end
    for _, attribute in pairs(frame.clickspells) do
      frame:SetAttribute(attribute, nil)
    end
    frame.clickspells = nil
  end

  local function Set(frame, attribute, value)
    frame:SetAttribute(attribute, value)
    frame.clickspells = frame.clickspells or {}
    table.insert(frame.clickspells, attribute)
  end

  local function Apply(frame)
    -- the config window's preview frames have no name and take no input
    if not frame:GetName() then return end

    if not clique then
      for key, bid in pairs(buttons) do
        local spell = config[key]
        if spell and spell ~= "" then
          local mod = Modifier(key)
          local prefix = mod ~= "" and (mod .. "-") or ""
          Set(frame, prefix .. "type" .. bid, "spell")
          Set(frame, prefix .. "spell" .. bid, spell)
        end
      end
    end

    SetWheel(frame)
  end

  -- Every frame has its own copy of pfUI.uf.EnableScripts: wrap the copies
  -- of the frames that are there, and the original for frames made later.
  local EnableScripts = pfUI.uf.EnableScripts
  local function Wrapped(self)
    Clear(self)
    EnableScripts(self)
    Apply(self)
  end
  pfUI.uf.EnableScripts = Wrapped

  -- Re-binds the frames that are there. This redoes only the click part of
  -- EnableScripts: calling it would also turn on the scripts of frames that
  -- are switched off in pfUI.
  local function ApplyAll()
    wheelOn = WheelWanted()

    local polling = false
    for _, key in ipairs({ "wheelup", "wheeldown" }) do
      if config[key] ~= "" and Modifier(key) ~= "" then polling = true end
    end
    poll:SetScript("OnUpdate", polling and PollWheel or nil)

    for _, frame in pairs(pfUI.uf.frames) do
      if frame.EnableScripts ~= Wrapped then frame.EnableScripts = Wrapped end
      Clear(frame)
      if not clique then
        frame:SetAttribute("type1", "target")
        frame:SetAttribute("type2", "menu")
        frame:EnableClickCast()
      end
      Apply(frame)
    end
  end

  ApplyAll()

  -- stores a binding, applies it, and shows it on the config page
  local function Store(key, value)
    config[key] = value
    ApplyAll()
    if pfUI.events then pfUI.events:TriggerEvent("config:changed", config) end
  end

  -- [ spellbook ]
  -- the active spells of the spellbook, one entry per name (highest rank)
  local function GetSpells()
    local spells, seen = {}, {}
    local i = 1
    while true do
      local name = GetSpellName(i, BOOK)
      if not name then break end

      local passive = IsSpellPassive and IsSpellPassive(i, BOOK)
      if not passive and not seen[name] then
        seen[name] = true
        table.insert(spells, { name = name, icon = GetSpellTexture(i, BOOK) })
      end
      i = i + 1
    end
    table.sort(spells, function(a, b) return a.name < b.name end)
    return spells
  end

  -- [ spell picker ]
  -- A popup with a search box over a list of the spellbook's spells, which
  -- the mouse wheel scrolls. Enter picks the first match.
  local ROWS, ROWH = 14, 20
  local picker

  local function SetColor(texture, r, g, b, a)
    if texture.SetColorTexture then
      texture:SetColorTexture(r, g, b, a)
    else
      texture:SetTexture(r, g, b, a)
    end
  end

  local function CreatePicker()
    picker = CreateFrame("Frame", "pfUICliquePicker", UIParent)
    picker:SetFrameStrata("FULLSCREEN_DIALOG")
    picker:SetToplevel(true)
    picker:SetWidth(280)
    picker:SetHeight(ROWS * ROWH + 84)
    picker:SetPoint("CENTER", 0, 0)
    picker:SetClampedToScreen(true)
    picker:EnableMouse(true)
    picker:SetMovable(true)
    picker:RegisterForDrag("LeftButton")
    picker:SetScript("OnDragStart", function() this:StartMoving() end)
    picker:SetScript("OnDragStop", function() this:StopMovingOrSizing() end)
    picker:Hide()
    pfUI.api.CreateBackdrop(picker, nil, true, .85)

    local font, size = pfUI.font_default, C.global.font_size or 12

    picker.title = picker:CreateFontString(nil, "OVERLAY")
    picker.title:SetFont(font, size + 1, "OUTLINE")
    picker.title:SetPoint("TOPLEFT", 8, -8)

    local close = CreateFrame("Button", nil, picker)
    close:SetWidth(18)
    close:SetHeight(18)
    close:SetPoint("TOPRIGHT", -6, -5)
    close.text = close:CreateFontString(nil, "OVERLAY")
    close.text:SetFont(font, size, "OUTLINE")
    close.text:SetPoint("CENTER", 0, 0)
    close.text:SetText("x")
    pfUI.api.SkinButton(close, 1, .25, .25)
    close:SetScript("OnClick", function() picker:Hide() end)

    local search = pfUI.api.CreateTextBox("pfUICliquePickerSearch", picker)
    search:SetHeight(20)
    search:SetPoint("TOPLEFT", 8, -28)
    search:SetPoint("TOPRIGHT", -8, -28)
    search:SetFont(font, size)
    search:SetScript("OnEscapePressed", function() picker:Hide() end)
    search:SetScript("OnTextChanged", function()
      picker.offset = 0
      picker:Filter()
    end)
    search:SetScript("OnEnterPressed", function()
      local first = picker.filtered[1]
      if first then picker:Pick(first.name) end
    end)
    picker.search = search

    search.hint = search:CreateFontString(nil, "OVERLAY")
    search.hint:SetFont(font, size)
    search.hint:SetPoint("LEFT", 6, 0)
    search.hint:SetTextColor(.5, .5, .5)
    search.hint:SetText(SEARCH or "Search")

    picker.rows = {}
    for i = 1, ROWS do
      local row = CreateFrame("Button", nil, picker)
      row:SetHeight(ROWH)
      row:SetPoint("TOPLEFT", 8, -54 - (i - 1) * ROWH)
      row:SetPoint("TOPRIGHT", -8, -54 - (i - 1) * ROWH)

      row.highlight = row:CreateTexture(nil, "HIGHLIGHT")
      row.highlight:SetAllPoints()
      SetColor(row.highlight, 1, 1, 1, .12)

      row.icon = row:CreateTexture(nil, "ARTWORK")
      row.icon:SetWidth(ROWH - 4)
      row.icon:SetHeight(ROWH - 4)
      row.icon:SetPoint("LEFT", 2, 0)
      row.icon:SetTexCoord(.08, .92, .08, .92)

      row.text = row:CreateFontString(nil, "OVERLAY")
      row.text:SetFont(font, size)
      row.text:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
      row.text:SetPoint("RIGHT", -2, 0)
      row.text:SetJustifyH("LEFT")

      row:SetScript("OnClick", function() picker:Pick(this.spell) end)
      picker.rows[i] = row
    end

    picker.count = picker:CreateFontString(nil, "OVERLAY")
    picker.count:SetFont(font, size - 1)
    picker.count:SetPoint("BOTTOMLEFT", 8, 8)
    picker.count:SetTextColor(.6, .6, .6)

    picker:EnableMouseWheel(true)
    picker:SetScript("OnMouseWheel", function()
      local max = math.max(0, table.getn(picker.filtered) - ROWS)
      picker.offset = math.min(max, math.max(0, picker.offset - (arg1 or 0) * 3))
      picker:Refresh()
    end)

    picker.offset = 0
    picker.filtered = {}

    function picker:Filter()
      local text = strlower(self.search:GetText() or "")
      if text == "" then self.search.hint:Show() else self.search.hint:Hide() end

      self.filtered = {}
      if text == "" then
        table.insert(self.filtered, { name = "", label = NONE })
      end
      for _, spell in ipairs(self.spells) do
        if text == "" or strfind(strlower(spell.name), text, 1, true) then
          table.insert(self.filtered, spell)
        end
      end
      self:Refresh()
    end

    function picker:Refresh()
      local current = config[self.key]
      local total = table.getn(self.filtered)
      for i, row in ipairs(self.rows) do
        local entry = self.filtered[self.offset + i]
        if entry then
          row.spell = entry.name
          row.icon:SetTexture(entry.icon)
          row.text:SetText(entry.label or entry.name)
          if entry.name == current then
            row.text:SetTextColor(.2, 1, .8)
          elseif entry.name == "" then
            row.text:SetTextColor(.6, .6, .6)
          else
            row.text:SetTextColor(1, 1, 1)
          end
          row:Show()
        else
          row:Hide()
        end
      end

      if total > ROWS then
        self.count:SetText(string.format("%d-%d / %d", self.offset + 1, math.min(total, self.offset + ROWS), total))
      else
        self.count:SetText(total == 0 and "|cffff5555No match|r" or "")
      end
    end

    function picker:Pick(spell)
      Store(self.key, spell or "")
      self:Hide()
    end

    -- the picker closes with pfUI's config window
    if pfUI.gui and pfUI.gui.HookScript then
      pfUI.gui:HookScript("OnHide", function() picker:Hide() end)
    end
  end

  local function OpenPicker(key)
    if not picker then CreatePicker() end
    picker.key = key
    picker.spells = GetSpells()
    picker.offset = 0
    picker.title:SetText(LABELS[key])
    picker.search:SetText("")
    picker:Filter()
    picker:Show()
    picker.search:SetFocus()
  end

  -- [ config page ]
  if pfUI.gui and pfUI.gui.AddPage then
    pfUI.gui:AddPage("thirdparty.clickspells", T["Thirdparty"], "Click Spells", function(p)
      for _, key in ipairs(KEYS) do
        local k = key
        p:Header(LABELS[k])
        p:Text("Spell", config, k, ApplyAll)
        p:Dropdown("Modifier", config, k .. "_mod", MODIFIERS, ApplyAll)
        p:Buttons({ "Choose Spell", function() OpenPicker(k) end }, { "Clear", function() Store(k, "") end })
      end
    end)
  end

  -- [ chat ]
  --   /clickspells                         list the bindings
  --   /clickspells left Flash Heal(Rank 3) set a spell
  --   /clickspells left shift              set a modifier (shift, alt, ctrl, none)
  --   /clickspells wheelup clear           remove the spell
  pfUI.api.RegisterSlashCommand("PFCLICKSPELLS", { "/clickspells", "/pfcs" }, function(msg)
    local _, _, key, value = strfind(msg or "", "^%s*(%S*)%s*(.-)%s*$")
    key = key and strlower(key) or ""
    local lower = strlower(value or "")

    if LABELS[key] then
      if lower == "clear" then
        config[key] = ""
      elseif modDown[lower] or lower == "none" then
        config[key .. "_mod"] = lower == "none" and "" or lower
      elseif value ~= "" then
        config[key] = value
      end
      ApplyAll()
    end

    DEFAULT_CHAT_FRAME:AddMessage("|cff33ffccpf|cffffffffUI Clique:")
    for _, k in ipairs(KEYS) do
      local spell = config[k] ~= "" and config[k] or "|cff888888-|r"
      local mod = Modifier(k)
      DEFAULT_CHAT_FRAME:AddMessage("  " .. k .. ": " .. (mod ~= "" and (mod .. " + ") or "") .. spell)
    end
    if clique then
      DEFAULT_CHAT_FRAME:AddMessage("  |cffffcc00Clique is loaded: clicks are left to Clique, only the wheel is bound.|r")
    end
  end, true)
end)
