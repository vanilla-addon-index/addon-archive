local root = (arg[1] or ".") .. "/"
local env = dofile(root .. "tests/fixtures/module_mock.lua")()
local modules = {}
env.ShaguTweaks.register = function(_, module) modules[module.title] = module; return module end
env.ShaguTweaks.API.eventutils = true
env.C_EventUtils = { IsEventValid = function() return true end }
env.C_LootHistory = {
  GetNumItems = function() return 20 end,
  GetItem = function(index) return 100 + index, "item:123", 1, false end,
  GetPlayerInfo = function() return "Player", "MAGE", 1 end,
}
env.C_Item = { GetItemInfo = function() return "Loot Item", nil, 1 end }
env.UISpecialFrames, env.SlashCmdList = {}, {}
env.FauxScrollFrame_Update = function() end
env.FauxScrollFrame_GetOffset = function(scroll) return scroll.offset or 0 end
local createFrame = env.CreateFrame
local renderedPlayer, scrollbarValue, header, scrollTinted
env.ShaguTweaks.DarkenFrame = function(scroll) scrollTinted = scroll end
env.CreateFrame = function(kind, name, parent)
  local frame = createFrame(kind, name, parent)
  frame.SetBackdropBorderColor = function(self, r, g, b, a) self.borderColor = { r, g, b, a } end
  frame.CreateTexture = function(self)
    local region = createFrame("Texture", nil, self)
    region.SetTexture = function(_, path)
      if path == "Interface\\DialogFrame\\UI-DialogBox-Header" then header = region end
    end
    region.SetVertexColor = function(self, r, g, b, a) self.tint = { r, g, b, a } end
    return region
  end
  frame.CreateFontString = function(self)
    local region = createFrame("FontString", nil, self)
    region.SetText = function(_, text) if text == "Player" then renderedPlayer = true end end
    return region
  end
  frame.IsShown = frame.IsVisible
  if kind == "ScrollFrame" then
    env[name .. "ScrollBar"] = { SetValue = function(_, value) scrollbarValue = value end }
  end
  return frame
end

env.Load(root .. "mods/loot-history.lua")
assert(not modules["Loot History Auto-Open"].enabled)
modules["Loot History"]:enable()
assert(not env.ShaguTweaksLootHistory and table.getn(env.frames) == 0)
modules["Loot History Auto-Open"]:enable()
local listener = env.frames[1]
assert(listener.events.LOOT_HISTORY_AUTO_SHOW)
env.Invoke(listener, "OnEvent", "LOOT_HISTORY_AUTO_SHOW", 120)
assert(env.ShaguTweaksLootHistory:IsShown() and renderedPlayer and scrollbarValue == 100)
local history = env.ShaguTweaksLootHistory
assert(header and not header.tint and not history.borderColor and not scrollTinted)
history:Hide()
env.ShaguTweaks.UIBorder = { r = .8, g = .62, b = .32, a = 1 }
env.ShaguTweaks.UITint = { r = 1, g = .78, b = .4, a = 1 }
env.SlashCmdList.SHAGULOOTHISTORY()
assert(history:IsShown() and history.borderColor[2] == .62 and header.tint[2] == .78)
assert(scrollTinted == env.ShaguTweaksLootHistoryScroll)
history:Hide()
env.ShaguTweaks.UIBorder = { r = .24, g = .24, b = .24, a = .9 }
env.ShaguTweaks.UITint = { r = .3, g = .3, b = .3, a = .9 }
env.Invoke(listener, "OnEvent", "LOOT_HISTORY_AUTO_SHOW", 101)
assert(history:IsShown() and history.borderColor[1] == .24 and header.tint[1] == .3)
assert(header.tint[4] == .9 and history.borderColor[4] == .9)
env.SlashCmdList.PFLOOTHISTORY = function() end
env.ShaguTweaksLootHistory:Hide()
env.Invoke(listener, "OnEvent", "LOOT_HISTORY_AUTO_SHOW", 101)
assert(not env.ShaguTweaksLootHistory:IsShown())
print("Loot History Auto-Open: opt-in, opens and scrolls to the requested roll, and defers to pfUI")
