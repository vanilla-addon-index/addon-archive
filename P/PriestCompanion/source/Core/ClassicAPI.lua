-- Priest Companion
-- ClassicAPI Enhancements

local PC = PriestCompanion

--------------------------------------------------
-- Runtime Guard
--------------------------------------------------

-- A flavor TOC loads this file only when ClassicAPI redirects the
-- manifest. A manually selected TOC must still be safe without the DLL.
local CLASSIC_API_MIN_VERSION = 11100

local classicAPIVersion =
    tonumber(CLASSIC_API_VERSION)

if not classicAPIVersion
or classicAPIVersion < CLASSIC_API_MIN_VERSION then
    -- Keep the original Vanilla API implementations untouched.
    return
end

--------------------------------------------------
-- Environment
--------------------------------------------------

PC.Environment.flavor = "ClassicAPI"
PC.Environment.classicAPI = true
PC.Environment.classicAPIVersion =
    classicAPIVersion
