-- Open beta compatibility facade for existing entry points.
-- No guild lookup, character allowlist, delayed membership wait or revocation.
local G=Goblinomics
local A={enabled=false,allowed=true}
G.BetaAccess=A
function A:Read() return true end
function A:Refresh() self.allowed=true; return true end
function A:Require() return true end
function A:Message() return "" end
function A:EventAllowed(event) return true end
