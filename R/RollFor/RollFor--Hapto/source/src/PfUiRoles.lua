RollFor = RollFor or {}
local m = RollFor

if m.PfUiRoles then return end

local M = m.Module.new( "PfUiRoles" )

---@alias PfUiRole
---| "banker"
---| "disenchanter"

---@class PfUiRoles
---@field get_banker fun(): string?
---@field get_disenchanter fun(): string?

-- Reads the loot roles (banker / disenchanter) set in pfUI (libs\libroles.lua).
-- pfUI defines GetRolePlayer inside its own environment (pfUI.env), not in _G,
-- so we look it up there. Everything is guarded: no pfUI, an older pfUI without
-- libroles, or an error inside pfUI simply means "no role set".
---@param api fun(): table
function M.new( api )
  local function find_get_role_player()
    local env = api()
    local pfui = env and env.pfUI

    if type( pfui ) ~= "table" then return nil end

    local pfui_env = type( pfui.env ) == "table" and pfui.env or nil
    local fn = pfui_env and rawget( pfui_env, "GetRolePlayer" )
    if type( fn ) == "function" then return fn end

    return nil
  end

  ---@param role PfUiRole
  ---@return string?
  local function get_role_player( role )
    local fn = find_get_role_player()
    if not fn then return nil end

    local ok, name = pcall( fn, role )
    if not ok then
      M.debug.add( string.format( "GetRolePlayer(%s) failed", role ) )
      return nil
    end

    if type( name ) ~= "string" or name == "" then return nil end

    return name
  end

  ---@type PfUiRoles
  return {
    get_banker = function() return get_role_player( "banker" ) end,
    get_disenchanter = function() return get_role_player( "disenchanter" ) end
  }
end

m.PfUiRoles = M
return M
