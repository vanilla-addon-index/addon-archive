pfQuest_Loc = setmetatable({}, {
  __index = function(tab, key)
    local value = tostring(key)
    rawset(tab, key, value)
    return value
  end,
})
