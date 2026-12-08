assert(BigWigs, "BigWigs not found!")

-- Areas plugin
--
-- Draws danger areas in the world through the DucielPerf DLL
-- (https://octowow.st/git/Hapto/DucielPerf/wiki/Area-drawings), replacing
-- the danger-zone decals of patch-O.mpq.
--
-- Three kinds of drawing:
--   * Ground areas: spell areas the server sends (Rain of Fire...). They are
--     listed here by spell id and drawn with their exact position and radius
--     while you are in one of their zones. No boss module code needed.
--   * Unit areas: a flat shape attached to a player or a mob, drawn by a boss
--     module when it detects the mechanic (Living Bomb, Inferno...).
--   * Spot areas: a shape laid over the ground at a fixed spot where a cast will
--     land (Flamestrike, Technician bombs), like the ground areas (DrawAt).
--
-- Nothing is drawn, and nothing errors, when the DLL (or its models module)
-- is missing: every DLL call is checked and protected.
--
-- Module API (see Core.lua):
--   self:DrawArea(key, unitOrGuidOrName, spec [, duration])
--   self:RemoveArea(key)
--   self:RemoveAreas()            -- every area this module drew (also done on disengage)
--   self:CanDrawAreas()
-- spec: { shape = "circle"|"cone"|"rect", radius, inner, angle, length, back, width,
--         r, g, b, fill, edge, turn, aura }   (turn: cones/rects turn with the unit)
--   aura = "Debuff Name": the area is around a player who has that debuff. It is not
--   removed with the module's other areas when the fight ends (boss or trash mob
--   killed, wipe) but when the debuff fades from that player, they die or go out of
--   sight, or its duration ends (see RemoveOwner).

local L = AceLibrary("AceLocale-2.2"):new("BigWigsAreas")

L:RegisterTranslations("enUS", function()
	return {
		["Areas"] = true,
		["areas"] = true,
		["Draw danger areas in the world (requires the DucielPerf DLL)."] = true,

		["draw"] = true,
		["Draw areas"] = true,
		["Let boss modules draw danger areas (bombs, novas...) around players and bosses."] = true,

		["ground"] = true,
		["Draw ground areas"] = true,
		["Draw spell areas on the ground (Rain of Fire...) with their exact size."] = true,

		["casts"] = true,
		["Draw breath cones"] = true,
		["Draw boss breaths (Shadow Flame, Wing Buffet, Flame Breath) in front of the boss while they are cast. Needs SuperWoW."] = true,
		["Draw cast areas"] = true,
		["Draw areas of spells while they are cast: breath cones (Shadow Flame, Wing Buffet, Flame Breath, Sand Breath), Blinding Sand, Temporal Dust's Whirlwind. Needs SuperWoW."] = true,

		["groundunits"] = true,
		["Lay unit areas on the ground"] = true,
		["Areas on players and mobs (bombs, cones, cleave range...) are laid over the ground and refitted as the unit moves, instead of lying flat at its feet where slopes and steps hide them. Needs a DucielPerf DLL with DP_AttachGroundShape; flat without it. Turn off if it costs frames; takes effect for areas drawn from then on."] = true,

		["cleaves"] = true,
		["Draw cleave range"] = true,
		["Draw a circle around the current target of mobs that cleave (Wyrmguards, Overseers, Onyxian Warders, Razorgore...): everyone inside it takes the cleave. Needs the DucielPerf DLL 0.9.28 or newer."] = true,

		["role"] = true,
		["Your role"] = true,
		["Some big ranges are only drawn for the players they matter to (Magmadar's fear for ranged and healers, Ragnaros' knockback for melee and tanks). Auto: from your class and the talent tree with the most points (a Feral druid counts as a tank in Bear Form, else melee). Set it by hand if that guess is wrong."] = true,
		["auto"] = true,
		["tank"] = true,
		["melee"] = true,
		["ranged"] = true,
		["healer"] = true,

		["test"] = true,
		["Test"] = true,
		["Draw a 10-yard circle around yourself for 5 seconds."] = true,

		["The DucielPerf DLL (with its models module) is not loaded: nothing will be drawn."] = true,
	}
end)

----------------------------------
--      Module Declaration      --
----------------------------------

BigWigsAreas = BigWigs:NewModule(L["Areas"])
BigWigsAreas.revision = 1
BigWigsAreas.defaultDB = {
	draw = true,
	ground = true,
	casts = true,
	cleaves = false,
	groundunits = true,
	role = "auto",
}
BigWigsAreas.consoleCmd = L["areas"]
BigWigsAreas.consoleOptions = {
	type = "group",
	name = L["Areas"],
	desc = L["Draw danger areas in the world (requires the DucielPerf DLL)."],
	args = {
		[L["draw"]] = {
			type = "toggle",
			name = L["Draw areas"],
			desc = L["Let boss modules draw danger areas (bombs, novas...) around players and bosses."],
			order = 1,
			get = function() return BigWigsAreas.db.profile.draw end,
			set = function(v)
				BigWigsAreas.db.profile.draw = v
				if not v then BigWigsAreas:RemoveAll() end
			end,
		},
		[L["ground"]] = {
			type = "toggle",
			name = L["Draw ground areas"],
			desc = L["Draw spell areas on the ground (Rain of Fire...) with their exact size."],
			order = 2,
			get = function() return BigWigsAreas.db.profile.ground end,
			set = function(v)
				BigWigsAreas.db.profile.ground = v
				if not v then BigWigsAreas:ClearGround() end
			end,
		},
		[L["casts"]] = {
			type = "toggle",
			name = L["Draw cast areas"],
			desc = L["Draw areas of spells while they are cast: breath cones (Shadow Flame, Wing Buffet, Flame Breath, Sand Breath), Blinding Sand, Temporal Dust's Whirlwind. Needs SuperWoW."],
			order = 3,
			get = function() return BigWigsAreas.db.profile.casts end,
			set = function(v) BigWigsAreas.db.profile.casts = v end,
		},
		[L["cleaves"]] = {
			type = "toggle",
			name = L["Draw cleave range"],
			desc = L["Draw a circle around the current target of mobs that cleave (Wyrmguards, Overseers, Onyxian Warders, Razorgore...): everyone inside it takes the cleave. Needs the DucielPerf DLL 0.9.28 or newer."],
			order = 4,
			get = function() return BigWigsAreas.db.profile.cleaves end,
			set = function(v)
				BigWigsAreas.db.profile.cleaves = v
				if not v then BigWigsAreas:ClearCleaves() end
			end,
		},
		[L["groundunits"]] = {
			type = "toggle",
			name = L["Lay unit areas on the ground"],
			desc = L["Areas on players and mobs (bombs, cones, cleave range...) are laid over the ground and refitted as the unit moves, instead of lying flat at its feet where slopes and steps hide them. Needs a DucielPerf DLL with DP_AttachGroundShape; flat without it. Turn off if it costs frames; takes effect for areas drawn from then on."],
			order = 4.5,
			get = function() return BigWigsAreas.db.profile.groundunits end,
			set = function(v) BigWigsAreas.db.profile.groundunits = v end,
		},
		[L["role"]] = {
			type = "text",
			name = L["Your role"],
			desc = L["Some big ranges are only drawn for the players they matter to (Magmadar's fear for ranged and healers, Ragnaros' knockback for melee and tanks). Auto: from your class and the talent tree with the most points (a Feral druid counts as a tank in Bear Form, else melee). Set it by hand if that guess is wrong."],
			order = 5,
			validate = { "auto", "tank", "melee", "ranged", "healer" },
			get = function() return BigWigsAreas.db.profile.role or "auto" end,
			set = function(v) BigWigsAreas.db.profile.role = v end,
		},
		[L["test"]] = {
			type = "execute",
			name = L["Test"],
			desc = L["Draw a 10-yard circle around yourself for 5 seconds."],
			order = 6,
			func = function() BigWigsAreas:Test() end,
		},
	}
}

------------------------------
--   Ground areas (server)  --
------------------------------
-- spellId -> colour and the zones where it is watched.
-- Radius and position come from the server (DP_GetAreaEffects).
-- the 10-player Karazhan halls (Moroes, Grizikil, Araxxna...): the client calls
-- them "Tower of Karazhan" (Chronicle logs); the other names as in the module pack
local K10_ZONES = { "Tower of Karazhan", "Karazhan", "Lower Karazhan Halls" }

local groundSpells = {
	-- Blackwing Lair: Blackwing Warlock (patch-O "RoF Alert")
	-- and Onyxia's Lair: Onyxian Hatcher (patch-O "RoF Alert"; ~75 casts per run)
	[19717] = { name = "Rain of Fire", r = 1, g = 0.4, b = 0, zones = { "Blackwing Lair", "Onyxia's Lair" } },
	-- Molten Core: left where a Living Bomb went off (5 yd, 60 s)
	[44060] = { name = "Molten Ground", r = 1, g = 0.2, b = 0, zones = { "Molten Core" } },
	-- Black Morass: Echo of the Lich King during Time-Lord Epochronos (8 yd)
	[11433] = { name = "Death & Decay", r = 0.4, g = 1, b = 0.2, zones = { "The Black Morass" } },
	-- Blackwing Lair: Death Talon Hatcher and Blackwing Spellbinder; the fire left
	-- after the hit (5 yd, ticks every 2 s for 8 s)
	[22275] = { name = "Flamestrike", r = 1, g = 0.35, b = 0, zones = { "Blackwing Lair" } },
	-- Blackwing Lair: Ezzel Darkbrewer throws two at a time (10 yd, ticks every 1 s, ~5 s)
	[30195] = { name = "Acid Bomb", r = 0.4, g = 1, b = 0.1, zones = { "Blackwing Lair" } },
	-- Blackwing Lair: Ezzel Darkbrewer (10 yd)
	[37099] = { name = "Earthquake", r = 0.7, g = 0.5, b = 0.2, zones = { "Blackwing Lair" } },

	-- Zul'Gurub (8 yd unless noted; ids and casters from Chronicle logs)
	-- High Priest Venoxis
	[23861] = { name = "Poison Cloud", r = 0.4, g = 1, b = 0.1, zones = { "Zul'Gurub" } },
	-- Son of Hakkar, left where it dies
	[24320] = { name = "Poisonous Blood", r = 0.4, g = 1, b = 0.1, zones = { "Zul'Gurub" } },
	-- Hakkari Shadow Hunter trash (0.5 s cast, then 6 s)
	[22908] = { name = "Volley", r = 0.8, g = 0.8, b = 0.8, zones = { "Zul'Gurub" } },
	-- Voodoo Slave trash
	[24669] = { name = "Rain of Fire (Voodoo Slave)", r = 1, g = 0.4, b = 0, zones = { "Zul'Gurub" } },
	-- Mad Servant (Hazza'rah, Edge of Madness): the fire after the hit (5 yd)
	[24612] = { name = "Flamestrike (Mad Servant)", r = 1, g = 0.35, b = 0, zones = { "Zul'Gurub" } },

	-- Karazhan, 10-player halls
	-- Grizikil (3 s cast, 20 yd)
	[57093] = { name = "Grellkin Rain of Fire", r = 1, g = 0.4, b = 0, zones = K10_ZONES },
	-- Grellkin Primalist trash (3 s cast, then 16 s)
	[57088] = { name = "Lightning Storm", r = 0.3, g = 0.6, b = 1, zones = K10_ZONES },

	-- World bosses (Spell.dbc only: no combat log of these fights yet)
	-- Azuregos (Azshara): Manastorm, 8 yd
	[21097] = { name = "Manastorm", r = 0.5, g = 0.4, b = 1, zones = { "Azshara" } },
	-- Ostarius (Tanaris): the Blizzards patch-O drew for him, 10 yd
	[51180] = { name = "Blizzard (Ostarius)", r = 0.4, g = 0.7, b = 1, zones = { "Tanaris" } },
	[57657] = { name = "Blizzard (Ostarius)", r = 0.4, g = 0.7, b = 1, zones = { "Tanaris" } },
	-- Taerar (Emerald Dragons' zones): Poison Cloud, 10 yd
	[24840] = { name = "Poison Cloud (Taerar)", r = 0.4, g = 1, b = 0.1,
	            zones = { "Ashenvale", "Duskwood", "The Hinterlands", "Feralas" } },

	-- Molten Core: Sorcerer-Thane Thaurissan's Rune of Power on the ground (8 yd)
	[52724] = { name = "Rune of Power (Thaurissan)", r = 0.6, g = 0.4, b = 1, zones = { "Molten Core" } },
	[52729] = { name = "Rune of Power (Thaurissan)", r = 0.6, g = 0.4, b = 1, zones = { "Molten Core" } },
}

-- Onyxia's Deep Breath: at the instant she starts, the server places 12 "Heated
-- Ground" areas (22191-22202) along her whole flight line. They are drawn like the
-- other ground areas, and the line through them gives the breath's path: a band
-- is drawn along it for the sweep (logs: 2.6-3.1 s). Width: 16 breaths in the logs
-- hit players 15-35 yd either side of the line (none closer: they stand clear of it);
-- the Breath hits (18584-18595) of 4 more, measured against her own flight path with
-- positions interpolated, stay within 29 yd. So 36 yd either side (20 was too narrow
-- in game, 40 wider than any hit).
local breathPathSpells = {}
for id = 22191, 22202 do
	groundSpells[id] = { name = "Heated Ground", r = 1, g = 0.3, b = 0, zones = { "Onyxia's Lair" } }
	breathPathSpells[id] = true
end
local BREATH_HALF_WIDTH = 36
-- The fire carries on past the ends of the Heated Ground line (and of her hover spots
-- for the prediction). Behind where she starts: those 4 breaths hit players up to 15.5
-- yd back, so 18. Past the far end: seen going much further than the line in game,
-- not measurable (the logs follow her, not the fire), so 30. The DLL takes 100 at most.
local BREATH_BACK = 18
local BREATH_AHEAD = 30
-- From her "takes in a deep breath" emote (BigWigsAreas:DeepBreathCast, called by the
-- Onyxia module) the predicted band is drawn bright: the cast takes ~5 s before the
-- Heated Ground and the sweep, so it no longer turns bright only when the fire comes.
local BREATH_CAST = 7 -- covers the ~5 s cast; the real band takes over at the Heated Ground
local breathCastAt = nil
-- Diagonal warning stripes (DucielPerf 0.9.63; older DLLs ignore them and draw the
-- plain fill): 3 yd stripes every 10 yd, to pick the band out on the lair's floor.
local breathBand = { shape = "rect", r = 1, g = 0.15, b = 0, fill = 0.25, edge = 0.9,
                     stripes = 3, stripeGap = 7, stripeAngle = 45 }

-- Deep Breath prediction. In phase 2 Onyxia hovers at fixed spots, and from each
-- spot her breath always follows the same line (24 breaths in the Onyxia logs,
-- Oct 22 - Nov 19). While she hovers at a spot, a faint band shows where a breath
-- from there would go; it moves with her and turns bright when she really breathes.
-- Coordinates as logged by Chronicle; the DLL's x/y may be swapped, so both orders
-- are tried (see predictBreath).
local breathSpots = {
	{ 22.9, -217.2, -53.0, -214.3 },
	{ -31.5, -250.1, -33.6, -182.7 },
	{ -33.6, -182.7, -31.5, -250.1 },
	{ 6.9, -180.2, -51.6, -230.0 },
	{ -63.5, -240.1, -4.1, -189.6 },
	{ 10.2, -247.9, -48.2, -197.6 },
	{ -58.3, -189.0, -0.1, -239.0 },
	-- seen from the Nov 4-Dec 3 logs (13 breaths, ~750 hover samples): she hovers at
	-- (-65.8, -213.8), not at the (-55.8, -214.2) first inferred from the end of the
	-- first spot's line, 10 yd off and outside SPOT_RANGE: no band from this spot.
	-- She flies on to the first spot (22.9, -217.2); the line end is 13 yd short of
	-- it, like the 7 other lines end 13-16 yd short of her next spot.
	{ -65.8, -213.8, 10.1, -217.1 },
}
local SPOT_RANGE = 5          -- yards from a spot to count as hovering there
local FLYING_ABOVE = -75      -- her height: ~-86 on the ground, ~-65 hovering
local BREATH_FLOOR_Z = -86
-- the same stripes, faint, and a dashed edge to tell it from the real breath
local breathPredict = { shape = "rect", r = 1, g = 0.55, b = 0.1, fill = 0.07, edge = 0.35,
                        stripes = 3, stripeGap = 7, stripeAngle = 45, dash = 3, dashGap = 2 }

------------------------------
--   Cast areas (SuperWoW)  --
------------------------------
-- Frontal breaths drawn on the caster for exactly the cast, from SuperWoW's
-- UNIT_CASTEVENT. Cone width measured from Chronicle logs (Shadow Flame hits
-- up to ~60 deg off the boss's facing); size from Spell.dbc.
local castSpells = {
	-- Ebonroc, Flamegor, Firemaw, Nefarian (2 s cast)
	[22539] = { name = "Shadow Flame", zones = { "Blackwing Lair" },
	            spec = { shape = "cone", radius = 45, angle = 120, r = 0.6, g = 0.2, b = 1, fill = 0.2, turn = true } },
	-- Ebonroc, Flamegor, Firemaw (1 s cast, knockback)
	[23339] = { name = "Wing Buffet", zones = { "Blackwing Lair" },
	            spec = { shape = "cone", radius = 20, angle = 120, r = 0.3, g = 0.7, b = 1, fill = 0.2, turn = true } },
	-- Vaelastrasz (2 s cast)
	[23461] = { name = "Flame Breath", zones = { "Blackwing Lair" },
	            spec = { shape = "cone", radius = 45, angle = 120, r = 1, g = 0.3, b = 0, fill = 0.2, turn = true } },

	-- Black Morass: Time-Lord Epochronos (2 s cast, 20 yd)
	[20717] = { name = "Sand Breath", zones = { "The Black Morass" },
	            spec = { shape = "cone", radius = 20, angle = 120, r = 1, g = 0.85, b = 0.3, fill = 0.2, turn = true } },
	-- Black Morass: Drifting Avatar of Sand (2.5 s cast, 10 yd around it; hits measured up to ~10.8 yd)
	[57104] = { name = "Blinding Sand", zones = { "The Black Morass" },
	            spec = { shape = "circle", radius = 10, r = 1, g = 0.85, b = 0.3, fill = 0.2 } },
	-- Black Morass: Temporal Dust trash. Instant buff, one hit (15576, 8 yd) when it
	-- ends ~2 s later; hits measured up to ~8 yd. `instant`: drawn on CAST for that long.
	[17207] = { name = "Whirlwind", zones = { "The Black Morass" }, instant = 2.1,
	            spec = { shape = "circle", radius = 8, r = 1, g = 0.5, b = 0.2, fill = 0.2 } },
	-- Black Morass: Infinite Rift-Lord. Instant cast; the hit (15589, 8 yd) comes
	-- 2.1-3.0 s later in the logs, hits measured up to ~7 yd.
	[24236] = { name = "Whirlwind (Rift-Lord)", zones = { "The Black Morass" }, instant = 3.1,
	            spec = { shape = "circle", radius = 8, r = 1, g = 0.5, b = 0.2, fill = 0.2 } },

	-- Onyxia's Lair: Onyxia (2 s cast, 45 yd). Same targeting as Shadow Flame, whose
	-- width was measured (~120 deg); Onyxia's own logs have too few samples.
	-- `ground`: laid over her lair's uneven floor, which hid most of the flat cones.
	[18435] = { name = "Flame Breath (Onyxia)", zones = { "Onyxia's Lair" },
	            spec = { shape = "cone", radius = 45, angle = 120, r = 1, g = 0.3, b = 0, fill = 0.2, turn = true, ground = true } },
	-- Onyxia (1 s cast, 20 yd, knockback)
	[18500] = { name = "Wing Buffet (Onyxia)", zones = { "Onyxia's Lair" },
	            spec = { shape = "cone", radius = 20, angle = 120, r = 0.3, g = 0.7, b = 1, fill = 0.2, turn = true, ground = true } },
	-- Onyxia, phase 2 (3 s cast): 8 yd splash around her target. `onTarget`: drawn
	-- on the cast's target so that player and those near them can move apart.
	[18392] = { name = "Fireball (Onyxia)", zones = { "Onyxia's Lair" }, onTarget = true,
	            spec = { shape = "circle", radius = 8, r = 1, g = 0.45, b = 0, fill = 0.2 } },
	-- Onyxian Warder trash: instant Fire Nova, 20 yd. Logs: each Warder recasts it
	-- 14.0-15.9 s after its previous one (mostly ~14.2). `every`: after each cast,
	-- drawn from `every` s later for `window` s (until the next cast removes it).
	-- The first nova of each Warder can't be predicted and is not drawn.
	[20203] = { name = "Fire Nova (Onyxian Warder)", zones = { "Onyxia's Lair" }, every = 12.8, window = 4,
	            spec = { shape = "circle", radius = 20, r = 1, g = 0.35, b = 0, fill = 0.12 } },

	-- Blackwing Lair: Death Talon Hatcher and Blackwing Spellbinder (2 s cast). Aimed at
	-- where the caster's target stands when the cast starts: logs put the hits within
	-- ~5 yd of that spot. `atCasterTarget`: a fixed circle there for the cast; the
	-- 8 s fire that follows is drawn from the ground list.
	[22275] = { name = "Flamestrike", zones = { "Blackwing Lair" }, atCasterTarget = true,
	            spec = { shape = "circle", radius = 5, r = 1, g = 0.5, b = 0, fill = 0.2 } },
	-- Blackwing Lair: Blackwing Technician Bomb (1.5 s cast, 5 yd). Thrown at the spot
	-- where its target stood when the cast started, then flies there: hits come up to
	-- ~2 s after the cast ends. `landing`: the circle stays that long after the cast,
	-- one per throw (a Technician starts the next one right away).
	[22334] = { name = "Bomb (Blackwing Technician)", zones = { "Blackwing Lair" }, atCasterTarget = true, landing = 2.2,
	            spec = { shape = "circle", radius = 5, r = 1, g = 0.2, b = 0.2, fill = 0.25 } },
	-- Blackwing Lair: Death Talon Wyrmguard War Stomp, instant, 15 yd (hits up to ~15),
	-- recast every 8-14 s. Razorgore uses the same spell: `casters` keeps it to the Wyrmguards.
	-- The first one comes 7.8-8.0 s after the Wyrmguard's pull (94 in the BWL logs).
	[24375] = { name = "War Stomp (Wyrmguard)", zones = { "Blackwing Lair" }, every = 7.5, window = 7,
	            casters = { ["Death Talon Wyrmguard"] = true },
	            mob = "Death Talon Wyrmguard", firstFrom = 6.5, firstUntil = 8.5,
	            spec = { shape = "circle", radius = 15, r = 1, g = 0.75, b = 0.2, fill = 0.12 } },
	-- Blackwing Lair: Wyrmguard's Brood Power: Bronze on its target (the tank): stunned,
	-- it spins and hits everyone within 10 yd every second (22311, cast by the tank;
	-- hits stop at 10 yd), usually for 4.5-5 s. Drawn on the tank from the debuff,
	-- kept up by each spin hit and gone ~1.6 s after the last one.
	-- (cyan, so the spinning tank is not mistaken for the orange War Stomp range)
	[22291] = { name = "Brood Power: Bronze", zones = { "Blackwing Lair" }, instant = 5.2, onTarget = true,
	            group = "bronze", refresh = true,
	            spec = { shape = "circle", radius = 10, r = 0.2, g = 0.85, b = 1, fill = 0.2 } },
	[22311] = { name = "Brood Power: Bronze (spin)", zones = { "Blackwing Lair" }, instant = 1.6,
	            group = "bronze", refresh = true,
	            spec = { shape = "circle", radius = 10, r = 0.2, g = 0.85, b = 1, fill = 0.2 } },

	-- Blackwing Lair: Razorgore the Untamed (BWL logs, phase 2):
	-- Fireball Volley (22425, 2 s cast) hits everyone within 45 yd: drawn during the cast.
	-- The Death Talon Wyrmkin trash casts it too: only Razorgore's is drawn.
	[22425] = { name = "Fireball Volley (Razorgore)", zones = { "Blackwing Lair" },
	            casters = { ["Razorgore the Untamed"] = true },
	            spec = { shape = "circle", radius = 45, r = 1, g = 0.4, b = 0, fill = 0.05, edge = 0.7 } },
	-- Conflagration (23023, instant): a 30 yd cone in front (hits within 60 deg of his
	-- facing, up to ~32 yd = 120 deg), every 16-25 s (mostly 16-20): drawn 15-20 s
	-- after each. His War Stomp (24375, instant, 15 yd; hits stop at 15) comes exactly
	-- 10.0 s after a Conflagration (8 of 10 stomps): drawn 7.5-10.5 s after each one.
	-- His pull is minutes before he is free: the first Conflagration of phase 3 (2.1-6.1
	-- s after the 20th egg in the logs) is drawn from the Razorgore module (ExpectCast).
	[23023] = { name = "Conflagration (Razorgore)", zones = { "Blackwing Lair" }, every = 15, window = 5,
	            casters = { ["Razorgore the Untamed"] = true },
	            after = { delay = 7.5, length = 3,
	                      spec = { shape = "circle", radius = 15, r = 1, g = 0.75, b = 0.2, fill = 0.12 } },
	            spec = { shape = "cone", radius = 30, angle = 120, r = 1, g = 0.3, b = 0, fill = 0.15, turn = true } },

	-- (Razzashi Adder's Venom Spit, 24011, is not drawn: its cone was removed after the
	-- 24 Nov ZG, where it was in the way more than it helped.)
	-- Zul'Gurub: Gahz'ranka (2 s cast, 20 yd)
	[16099] = { name = "Frost Breath (Gahz'ranka)", zones = { "Zul'Gurub" },
	            spec = { shape = "cone", radius = 20, angle = 120, r = 0.3, g = 0.7, b = 1, fill = 0.2, turn = true } },
	-- Zul'Gurub: Mad Servant (2 s cast, 5 yd), aimed like the BWL Hatchers' (logs: hits
	-- within ~5 yd of where the target stood at the start); the fire after is a ground area
	[24612] = { name = "Flamestrike (Mad Servant)", zones = { "Zul'Gurub" }, atCasterTarget = true,
	            spec = { shape = "circle", radius = 5, r = 1, g = 0.5, b = 0, fill = 0.2 } },
	-- Zul'Gurub: Gurubashi Bat Rider (3 s cast, 10 yd). The bomb lands where the bat was
	-- when the cast started (logs: hits 0-10 yd from there, 13-34 yd from where it is at
	-- the end). `atCaster`: a fixed circle at the caster's start position for the cast.
	[24024] = { name = "Unstable Concoction (Bat Rider)", zones = { "Zul'Gurub" }, atCaster = true,
	            spec = { shape = "circle", radius = 10, r = 1, g = 0.3, b = 0.1, fill = 0.2 } },
	-- Karazhan halls: Lord Blackwald II and Dark Rider Champion (1.5 s cast, 8 yd around)
	[57066] = { name = "Reaver Storm", zones = K10_ZONES,
	            spec = { shape = "circle", radius = 8, r = 0.8, g = 0.2, b = 0.2, fill = 0.2 } },
	-- Azuregos (Azshara): Frost Breath, cast, 30 yd cone (Spell.dbc); width as the
	-- breaths measured in BWL (no log of this fight yet)
	[21099] = { name = "Frost Breath (Azuregos)", zones = { "Azshara" },
	            spec = { shape = "cone", radius = 30, angle = 120, r = 0.3, g = 0.7, b = 1, fill = 0.2, turn = true } },

	-- Molten Core: Magmadar's Lava Bomb (instant, at a player or a totem). The fire it
	-- leaves burns everyone in it (Conflagration 19428, 5 yd). MC logs (120 bombs):
	-- the burn is caught 0-5 yd from where the target stood, mostly in the first 2 s
	-- but up to ~15 s after the bomb. `atTargetFor`: a ground circle there that long.
	[19411] = { name = "Lava Bomb (Magmadar)", zones = { "Molten Core" }, atTargetFor = 15,
	            spec = { shape = "circle", radius = 5, r = 1, g = 0.35, b = 0, fill = 0.25 } },
	[20474] = { name = "Lava Bomb (Magmadar)", zones = { "Molten Core" }, atTargetFor = 15,
	            spec = { shape = "circle", radius = 5, r = 1, g = 0.35, b = 0, fill = 0.25 } },

	-- Molten Core: Lava Elemental's Pyroclast Barrage (instant cone, 20 yd). MC logs
	-- (129 casts): 12-15 s between two (mostly 12 or 14); 412 hits, most within 45 deg
	-- of its facing, tailing off to 60 (120 deg), up to 20 yd. Drawn 11-15 s after each.
	-- The first one came 6-11 s after the first combat event on the elemental in the
	-- logs (12-15 s after the pull in game): drawn from 6 s after each elemental's
	-- pull until it comes (at most 15 s), see `mob` / `firstFrom` / `firstUntil`.
	-- Measured again from UNIT_COMBAT (Dec logs): 4.7-9.7 s for most (a few 17-36 s),
	-- so from 4.5 s.
	[19641] = { name = "Pyroclast Barrage (Lava Elemental)", zones = { "Molten Core" }, every = 11, window = 4,
	            mob = "Lava Elemental", firstFrom = 4.5, firstUntil = 15,
	            spec = { shape = "cone", radius = 20, angle = 120, r = 1, g = 0.4, b = 0, fill = 0.15, turn = true } },
	-- Molten Core: Smoldaris' Gout of Flame, an 8 s channel of a frontal cone (47376,
	-- Spell.dbc 50 yd; hits seen up to 36 yd, within 60 deg of his facing = 120 deg).
	-- Logs: first 11-13 s after the pull, then every 11-15 s. Drawn while it lasts,
	-- 10-15 s after each, and for the first one 9-14.5 s after his pull (first casts
	-- 10.1-14.1 s after UNIT_COMBAT in the Dec logs: the window ended too soon).
	[47377] = { name = "Gout of Flame (Smoldaris)", zones = { "Molten Core" }, every = 10, window = 5, during = 8.5,
	            mob = "Smoldaris", firstFrom = 9, firstUntil = 14.5,
	            spec = { shape = "cone", radius = 50, angle = 120, r = 1, g = 0.3, b = 0, fill = 0.12, turn = true } },
	-- (Basalthar's Wide Backhand is kept behind him for the whole fight by the Twin
	-- Golems module: no one should stand there at any time.)

	-- Measured with tools/chronicle_areas.py on the Nov 2026 Chronicle logs (MC 10,
	-- BWL 10, Onyxia 11); "95%" = 95% of the hits on players within that distance.
	-- Molten Core: Molten Giant's Smash, instant, 10 yd (95% within 9.6, ~11 players a
	-- cast). First 7.5-8.1 s after its pull (41), then every 9.3-11.0 s (21).
	[18944] = { name = "Smash (Molten Giant)", zones = { "Molten Core" }, every = 9, window = 2.5,
	            mob = "Molten Giant", firstFrom = 6.5, firstUntil = 9,
	            spec = { shape = "circle", radius = 10, r = 0.85, g = 0.6, b = 0.2, fill = 0.15 } },
	-- Molten Core: Molten Destroyer's Massive Tremor, instant, 13 yd (95% within 12.0,
	-- ~14 players a cast). First 9.6-14.2 s after its pull (31), then every 10.8-12.8 s.
	[19129] = { name = "Massive Tremor (Molten Destroyer)", zones = { "Molten Core" }, every = 10.3, window = 3,
	            mob = "Molten Destroyer", firstFrom = 9, firstUntil = 14.5,
	            spec = { shape = "circle", radius = 13, r = 0.85, g = 0.6, b = 0.2, fill = 0.15 } },
	-- Molten Core: Flamewaker Healer's Shadow Shock, instant, 20 yd (95% within 18.8,
	-- ~17 players a cast). Every 10.9-15.9 s (82); the first (11-54 s in) can't be told.
	[20603] = { name = "Shadow Shock (Flamewaker Healer)", zones = { "Molten Core" }, every = 10.5, window = 5.5,
	            spec = { shape = "circle", radius = 20, r = 0.55, g = 0.25, b = 0.85, fill = 0.1 } },
	-- Molten Core: Blast Wave of the Flamewaker Elites and Majordomo, instant, 10 yd (95%
	-- within 9.5). Every 9.9-14.1 s (117; longer when crowd-controlled). The Elites' first
	-- can't be told (1-17 s after the pull); Majordomo's comes 9.9-10.0 s after his.
	[20229] = { name = "Blast Wave (Flamewaker Elite)", zones = { "Molten Core" }, every = 9.6, window = 5,
	            firsts = { ["Majordomo Executus"] = { 8.5, 10.5 } },
	            spec = { shape = "circle", radius = 10, r = 1, g = 0.4, b = 0, fill = 0.15 } },
	-- Molten Core: Cone of Fire of Flameguards and Ancient Core Hounds, instant 20 yd cone
	-- (95% within 18.0; hits 10+ yd out within 58 deg of the facing = 120 deg). Every
	-- 6.1-8.0 s (91). The first: 4.0-7.0 s after an Ancient Core Hound's pull (a few at
	-- 0.5-3), 11-14.3 s after a Flameguard's (a few later).
	[19630] = { name = "Cone of Fire", zones = { "Molten Core" }, every = 5.8, window = 2.5,
	            firsts = { ["Ancient Core Hound"] = { 3.5, 7.2 }, ["Flameguard"] = { 10.5, 14.5 } },
	            spec = { shape = "cone", radius = 20, angle = 120, r = 1, g = 0.35, b = 0, fill = 0.15, turn = true } },
	-- Molten Core: Sulfuron's Flame Spear, 0.5 s cast, 10 yd around its target (95% within
	-- 11.0 of where the target is when it lands, ~16 players a cast), landing 0.2-1.3 s
	-- after the cast. Drawn on the target from the cast until it has landed.
	[19781] = { name = "Flame Spear (Sulfuron)", zones = { "Molten Core" }, onTarget = true, instant = 1.9, refresh = true,
	            spec = { shape = "circle", radius = 10, r = 1, g = 0.5, b = 0, fill = 0.2 } },

	-- Blackwing Lair: Blackwing Alchemist's Intense Cold pulses every 2.0 s (126) around
	-- it, 8 yd (95% within 7.4, ~20 players a pulse): kept on it while it pulses.
	[36739] = { name = "Intense Cold (Blackwing Alchemist)", zones = { "Blackwing Lair" }, instant = 2.6, refresh = true,
	            spec = { shape = "circle", radius = 8, r = 0.4, g = 0.75, b = 1, fill = 0.15 } },
	-- Blackwing Lair: Death Talon Wyrmkin's Blast Wave, instant, 10 yd (95% within 9.1).
	-- Every 18.5-32.8 s (11 seen); the first (6-83 s in) can't be told.
	[22424] = { name = "Blast Wave (Death Talon Wyrmkin)", zones = { "Blackwing Lair" }, every = 18, window = 15,
	            spec = { shape = "circle", radius = 10, r = 1, g = 0.4, b = 0, fill = 0.12 } },

	-- Onyxia's Lair: Cindarion's Flame Breath, 2 s cast, 45 yd (hits up to 42), every
	-- 14.9-16.1 s. Width drawn as the other dragons' breaths (120 deg): its cast target
	-- isn't where it faces, so the logs can't measure it.
	[33439] = { name = "Flame Breath (Cindarion)", zones = { "Onyxia's Lair" },
	            spec = { shape = "cone", radius = 45, angle = 120, r = 1, g = 0.3, b = 0, fill = 0.2, turn = true } },
}

-- Spells whose first cast comes a fixed time after the mob's pull: mob name -> list
-- of { spell, info, from, untilT }. checkPulls() watches these mobs enter combat
-- (DucielPerf). An `every` spell is otherwise only drawn before its next cast, never
-- before the first one: `mob` + `firstFrom` / `firstUntil` give that window for one
-- caster, `firsts` = { [mob name] = { from, until } } for several (Cone of Fire).
local pullWatch = {}
local function watchPull(mob, spell, info, from, untilT)
	pullWatch[mob] = pullWatch[mob] or {}
	table.insert(pullWatch[mob], { spell = spell, info = info, from = from, untilT = untilT })
end
for spell, info in pairs(castSpells) do
	if info.mob and info.firstFrom then
		watchPull(info.mob, spell, info, info.firstFrom, info.firstUntil)
	end
	if info.firsts then
		for mob, w in pairs(info.firsts) do watchPull(mob, spell, info, w[1], w[2]) end
	end
end
-- mob name -> zone -> true: where each watched mob's spells are drawn (made once
-- instead of walking every entry's zone list on every scan)
local pullZones = {}
for name, entries in pairs(pullWatch) do
	pullZones[name] = {}
	for _, e in ipairs(entries) do
		for _, z in ipairs(e.info.zones) do pullZones[name][z] = true end
	end
end

-- GetRealZoneText(), read once per scan by the scanner (nil before its first scan)
local scanZone = nil
local function currentZone()
	return scanZone or GetRealZoneText()
end

local POLL = 0.25          -- seconds between scans
local RANGE = 100          -- yards
local defaultFill, defaultEdge = 0.2, 0.9

------------------------------
--      DLL access          --
------------------------------

local function hasDll()
	return type(DP_SpawnModel) == "function"
		and type(DP_ShapeModelPath) == "function"
		and type(DP_AttachModel) == "function"
		and type(DP_RemoveModel) == "function"
end

local function hasGroundDll()
	return type(DP_GetAreaEffects) == "function" and type(DP_SpawnGroundShape) == "function"
		and type(DP_RemoveModel) == "function"
end

-- call a DLL function, swallowing any error; returns its first result or nil
local function safe(fn, a1, a2, a3, a4, a5)
	local ok, result = pcall(fn, a1, a2, a3, a4, a5)
	if ok then return result end
	return nil
end

local function removeModel(id)
	if id and type(DP_RemoveModel) == "function" then
		pcall(DP_RemoveModel, id)
	end
end

-- Spawn budget. A ground-fitted shape costs the DLL 4-15 ms to build, and a boss pull
-- asks for several at once (kept cones, cleave circles, first casts, ground areas):
-- 110 ms in one frame on Onyxia's pull. Each frame spends at most SPAWN_BUDGET_MS on
-- spawning (SPAWN_MAX spawns without a clock); what is left waits for the next frame
-- (Draw/DrawAt keep it pending, the scans just see it again). The first spawn of a
-- frame always goes, so everything still gets drawn, a frame or a few later.
local clock = type(debugprofilestop) == "function" and debugprofilestop or nil
local SPAWN_BUDGET_MS = 8 -- per scanner frame (another OnUpdate earlier in the same frame may get a window of its own)
local SPAWN_MAX = 2
local frameSpent, frameSpawns = 0, 0 -- reset every frame by the scanner
local retrySoon = false -- something was put off: retry the pending draws next frame

local function spawnBusy()
	if frameSpawns == 0 then return false end
	if clock then
		if frameSpent < SPAWN_BUDGET_MS then return false end
	elseif frameSpawns < SPAWN_MAX then
		return false
	end
	retrySoon = true
	return true
end

-- pcall(fn, ...) for a spawning DLL call, counted against this frame's budget
local function spawnCall(fn, a1, a2, a3, a4, a5, a6)
	local start = clock and clock()
	local ok, r1, r2 = pcall(fn, a1, a2, a3, a4, a5, a6)
	if start then frameSpent = frameSpent + (clock() - start) end
	frameSpawns = frameSpawns + 1
	return ok, r1, r2
end

-- spawnCall's first result, or nil
local function spawnSafe(fn, a1, a2, a3, a4, a5, a6)
	local ok, r1 = spawnCall(fn, a1, a2, a3, a4, a5, a6)
	if ok then return r1 end
	return nil
end

local function makeSpec(spec)
	local s = {}
	for k, v in pairs(spec) do
		if k ~= "turn" and k ~= "roles" and k ~= "ground" and k ~= "aura" then s[k] = v end
	end
	s.shape = s.shape or "circle"
	if s.fill == nil then s.fill = defaultFill end
	if s.edge == nil then s.edge = defaultEdge end
	return s
end

-- Turn a unit token, GUID or name (player or mob) into something DP_AttachModel accepts.
-- GUIDs are preferred (SuperWoW): they stay valid when the raid roster changes.
local function unitExists(token)
	local ok, exists, guid = pcall(UnitExists, token)
	if ok and exists then return true, guid end
	return nil
end

-- guid (SuperWoW) of `token` if it is named `who`
-- unit tokens, made once: building "raid12target" on every lookup made garbage
-- several times a second while an area waited for its unit
local TARGET_TOKENS = { "target", "mouseover", "targettarget", "pettarget" }
local RAID_UNITS, RAID_TARGETS, PARTY_UNITS, PARTY_TARGETS = {}, {}, {}, {}
for i = 1, 40 do
	RAID_UNITS[i] = "raid" .. i
	RAID_TARGETS[i] = "raid" .. i .. "target"
end
for i = 1, 4 do
	PARTY_UNITS[i] = "party" .. i
	PARTY_TARGETS[i] = "party" .. i .. "target"
end

-- a hunter's Feign Death shows them dead to the other clients: not a death
local FEIGN_DEATH_ICON = "Interface\\Icons\\Ability_Rogue_FeignDeath"
local function feigning(unit)
	local ok, _, class = pcall(UnitClass, unit)
	if not ok or class ~= "HUNTER" then return false end
	for i = 1, 32 do
		local okBuff, icon = pcall(UnitBuff, unit, i)
		if not okBuff or not icon then return false end
		if icon == FEIGN_DEATH_ICON then return true end
	end
	return false
end

-- "dead" (dead or ghost), "gone" (despawned or out of sight), or nil (alive, or
-- the client can't tell: a GUID without SuperWoW)
local function unitState(unit)
	local ok, exists = pcall(UnitExists, unit)
	if not ok then return nil end
	if not exists then return "gone" end
	local okDead, dead = pcall(UnitIsDeadOrGhost, unit)
	if okDead and dead and not feigning(unit) then return "dead" end
	return nil
end

-- A mob on our side: enslaved by a warlock (ZG's Mad Servants, whose Flamestrike is
-- drawn) or mind-controlled. Its spells hit our enemies, so they are not drawn.
-- Creatures only (GUID 0xF13...): areas cast by players (the tank's Brood Power:
-- Bronze spin) still are. Friendly reaction, not "can't attack": hostile triggers
-- nobody can target (Shadowflame Jets) still count. Unknown (out of sight): false.
local function friendlyMob(guid)
	if type(guid) ~= "string" or string.sub(guid, 1, 5) ~= "0xF13" then return false end
	local okE, exists = pcall(UnitExists, guid)
	if not (okE and exists) then return false end
	local ok, friend = pcall(UnitIsFriend, "player", guid)
	return ok and friend and true or false
end

-- (a dead mob is skipped: another one of that name may be alive)
local function guidIfNamed(token, who)
	if UnitName(token) ~= who then return nil end
	local exists, guid = unitExists(token)
	if not exists or not guid or unitState(token) == "dead" then return nil end
	return guid
end

-- Turn a unit token, GUID or name (player or mob) into something DP_AttachModel accepts.
-- GUIDs are preferred (SuperWoW): they stay valid when the group changes.
-- Works in a raid or a 5-player party.
-- Returns nil, "dead" for a dead unit (nothing is drawn on it) and nil, "gone"
-- for a GUID out of sight (the draw waits for it).
local function groupUnit(unit)
	if unitState(unit) == "dead" then return nil, "dead" end
	local _, g = unitExists(unit)
	return g or unit
end

local function resolveTarget(who)
	if type(who) ~= "string" or who == "" then return nil end
	if string.sub(who, 1, 2) == "0x" then
		local state = unitState(who)
		if state then return nil, state end
		return who
	end

	-- a unit token ("player", "raid5", "target"...)
	local exists, guid = unitExists(who)
	if exists and UnitName(who) ~= who then
		if unitState(who) == "dead" then return nil, "dead" end
		return guid or who
	end

	-- a player name: find the group unit
	if UnitName("player") == who then
		return groupUnit("player")
	end
	for i = 1, GetNumRaidMembers() do
		local unit = RAID_UNITS[i]
		if UnitName(unit) == who then
			return groupUnit(unit)
		end
	end
	for i = 1, GetNumPartyMembers() do
		local unit = PARTY_UNITS[i]
		if UnitName(unit) == who then
			return groupUnit(unit)
		end
	end

	-- a mob name: someone in the group is targeting it. Only a GUID can follow a
	-- mob (a token like "party1target" changes with that player's target).
	for i = 1, table.getn(TARGET_TOKENS) do
		local g = guidIfNamed(TARGET_TOKENS[i], who)
		if g then return g end
	end
	for i = 1, GetNumPartyMembers() do
		local g = guidIfNamed(PARTY_TARGETS[i], who)
		if g then return g end
	end
	for i = 1, GetNumRaidMembers() do
		local g = guidIfNamed(RAID_TARGETS[i], who)
		if g then return g end
	end
	-- nobody targets it: DucielPerf lists the mobs around us
	return BigWigsAreas:FindNearbyCreature(who)
end

-- GUIDs of living mobs named `name` within `range` yards (DucielPerf), in the
-- DLL's order, or an empty table. Uses the DLL's name filter when it has one,
-- else DP_GetNearbyCreatures plus UnitName on each GUID (needs SuperWoW).
-- `prefix`: match names starting with `name` (Corrupted Totems).
-- Without DP_FindCreatures, every lookup used to fetch the DLL's list of all the
-- creatures around (a new table) and call UnitName on each: per name, several times
-- a second (10 cleaving mob names in BWL, pull watches, tracked mobs, and the boss
-- modules on pull). Now one snapshot, name -> guids, serves every lookup made within
-- SNAPSHOT_AGE s (the scanner's own once-a-second jobs accept SNAPSHOT_SLOW).
local SNAPSHOT_AGE = 0.1
local SNAPSHOT_SLOW = 0.9
local snapshotAt = nil
local snapshotNames = {} -- name -> { guid, ... } (tables reused)
local scanOutCreatures = {} -- filled by DP_ScanCreatures, entries reused

local function addToSnapshot(unitName, g)
	local list = snapshotNames[unitName]
	if not list then
		list = {}
		snapshotNames[unitName] = list
	end
	table.insert(list, g)
end

-- the creature lookups' DLL functions: DP_ScanCreatures (0.9.64), else DP_GetNearbyCreatures
local function hasCreatureList()
	return type(DP_ScanCreatures) == "function" or type(DP_GetNearbyCreatures) == "function"
end

local function creatureSnapshot(maxAge)
	local now = GetTime()
	if snapshotAt and now - snapshotAt < (maxAge or SNAPSHOT_AGE) then return snapshotNames end
	snapshotAt = now
	for _, list in pairs(snapshotNames) do
		for i = table.getn(list), 1, -1 do list[i] = nil end
		table.setn(list, 0)
	end
	-- DP_ScanCreatures (DucielPerf 0.9.64): guid and name of every creature in one
	-- call, into entries reused scan after scan: no new list, no UnitName per GUID.
	-- Unfiltered: the snapshot answers any name a boss module asks for.
	if type(DP_ScanCreatures) == "function" then
		local ok, n = pcall(DP_ScanCreatures, scanOutCreatures, 100)
		if ok and type(n) == "number" then
			for i = 1, n do
				local c = scanOutCreatures[i]
				if c and c.guid and c.name and c.name ~= "" then addToSnapshot(c.name, c.guid) end
			end
			return snapshotNames
		end
	end
	if type(DP_GetNearbyCreatures) ~= "function" then return snapshotNames end
	local ok, result = pcall(DP_GetNearbyCreatures, 100)
	if ok and type(result) == "table" then
		for i = 1, table.getn(result) do
			local g = result[i]
			local okName, unitName = pcall(UnitName, g)
			if okName and unitName then addToSnapshot(unitName, g) end
		end
	end
	return snapshotNames
end

local function forgetSnapshot()
	snapshotAt = nil
	for name in pairs(snapshotNames) do snapshotNames[name] = nil end
end

local function addLiving(found, list)
	if not list then return end
	for i = 1, table.getn(list) do
		local g = list[i]
		local okDead, dead = pcall(UnitIsDead, g)
		if not (okDead and dead) then table.insert(found, g) end
	end
end

-- `maxAge` (optional): how old the shared creature list may be (default 0.1 s)
function BigWigsAreas:FindNearbyCreatures(name, range, prefix, maxAge)
	local found = {}
	range = range or 100
	local list
	if range == 100 and type(DP_FindCreatures) ~= "function" and hasCreatureList() then
		local names = creatureSnapshot(maxAge)
		if prefix then
			local len = string.len(name)
			for unitName, guids in pairs(names) do
				if string.sub(unitName, 1, len) == name then addLiving(found, guids) end
			end
		else
			addLiving(found, names[name])
		end
		return found
	end
	if type(DP_FindCreatures) == "function" then
		local ok, result = pcall(DP_FindCreatures, name, range, prefix and true or false)
		if ok and type(result) == "table" then
			for _, g in ipairs(result) do
				local okDead, dead = pcall(UnitIsDead, g)
				if not (okDead and dead) then table.insert(found, g) end
			end
			return found
		end
	end
	if type(DP_GetNearbyCreatures) ~= "function" then return found end
	local ok, result = pcall(DP_GetNearbyCreatures, range)
	if not ok or type(result) ~= "table" then return found end
	for _, g in ipairs(result) do
		local okName, unitName = pcall(UnitName, g)
		if okName and unitName then
			local match
			if prefix then
				match = string.sub(unitName, 1, string.len(name)) == name
			else
				match = unitName == name
			end
			if match then
				local okDead, dead = pcall(UnitIsDead, g)
				if not (okDead and dead) then table.insert(found, g) end
			end
		end
	end
	return found
end

-- The first of them, or nil. Areas waiting for a mob nobody targets ask for it
-- 4 times a second, and each search gets the list of every mob around from the
-- DLL: the answer is kept for a second per name.
local NEARBY_CACHE = 1
local nearbyAt, nearbyGuid = {}, {}
function BigWigsAreas:FindNearbyCreature(name)
	local now = GetTime()
	local at = nearbyAt[name]
	if at and now - at < NEARBY_CACHE then
		local g = nearbyGuid[name]
		if not g then return nil end
		local ok, dead = pcall(UnitIsDead, g)
		local okExists, exists = pcall(UnitExists, g)
		if okExists and exists and not (ok and dead) then return g end
	end
	local g = self:FindNearbyCreatures(name, 100)[1]
	nearbyAt[name] = now
	nearbyGuid[name] = g or false
	return g
end

------------------------------
--      Unit areas          --
------------------------------

-- owner -> key -> model id
local unitAreas = {}
-- owner -> key -> the unit (GUID or token) an area is attached to or was laid
-- under: the area is removed as soon as that unit dies or despawns
local areaUnits = {}
-- owner -> key -> { aura, name, ends, orphan }: areas on a player that show one of
-- their debuffs (spec.aura = the debuff's name, as in "X fades from Y."; or true when
-- it can't be told). The debuff outlives the mob that put it: these areas are not
-- removed with the rest of their module's areas when its fight ends (boss killed,
-- trash mob dead, wipe) but kept, `orphan`, until the debuff fades from the player
-- (combat log), the player dies or goes out of sight, or `ends` (their duration).
local auraAreas = {}
-- areas kept that way with no duration of their own: removed after this many seconds
local ORPHAN_MAX = 30
-- the last areas kept after their fight and how they went, for /bwareasdebug
local orphanLog = {}
local ORPHAN_LOG_MAX = 12

local function timerId(owner, key)
	return "BigWigsArea" .. tostring(owner) .. key
end

function BigWigsAreas:CanDraw()
	return self.db.profile.draw and hasDll()
end

-- owner -> key -> { who, spec, expires (GetTime, or nil = no end) }: draws waiting for
-- their unit to be found (nobody targeting the boss yet), retried by the scanner
local pendingAreas = {}
local PENDING_NO_DURATION = 30 -- seconds to keep looking when the area has no end
-- owner -> key -> { who, spec }: areas kept drawn until removed (see Keep)
local keptAreas = {}
-- owner -> key -> { x, y, z, spec, unit, hasEnd, expires }: DrawAt calls put off by
-- the spawn budget, drawn by the scanner on a later frame
local pendingSpots = {}

local function spawnAttached(target, spec)
	local path = spawnSafe(DP_ShapeModelPath, makeSpec(spec))
	if not path then return nil end
	local id = safe(DP_SpawnModel, path, 0, 0, 0)
	if not id then return nil end
	local attached = pcall(DP_AttachModel, id, target, 0, spec.turn and true or false)
	if not attached then
		removeModel(id)
		return nil
	end
	return id
end

-- unit: the unit the area belongs to (removed when it dies or despawns), or nil
function BigWigsAreas:PlaceArea(owner, key, id, duration, unit)
	unitAreas[owner] = unitAreas[owner] or {}
	unitAreas[owner][key] = id
	if unit then
		areaUnits[owner] = areaUnits[owner] or {}
		areaUnits[owner][key] = unit
	end
	if type(duration) == "number" and duration > 0 then
		self:ScheduleEvent(timerId(owner, key), self.Remove, duration, self, owner, key)
	end
end

-- An area on a unit was just placed: note it if it shows a debuff on a player
-- (spec.aura). `who`: what the module passed (the player's name, for the combat
-- log, when the unit's name can't be read). `orphan`: its fight has already ended.
local function noteAura(owner, key, spec, target, duration, who, orphan)
	if not spec.aura or not target then return end
	local ok, name = pcall(UnitName, target)
	name = ok and name or nil
	if not name and type(who) == "string" and string.sub(who, 1, 2) ~= "0x" then name = who end
	auraAreas[owner] = auraAreas[owner] or {}
	auraAreas[owner][key] = { aura = spec.aura, name = name, orphan = orphan,
	                          ends = type(duration) == "number" and duration > 0 and GetTime() + duration or nil }
end

local function ownerName(owner)
	if type(owner) == "table" and type(owner.ToString) == "function" then
		local ok, s = pcall(owner.ToString, owner)
		if ok and s then return tostring(s) end
	end
	return tostring(owner)
end

local function logOrphan(msg)
	table.insert(orphanLog, string.format("%.1f %s", GetTime(), msg))
	if table.getn(orphanLog) > ORPHAN_LOG_MAX then table.remove(orphanLog, 1) end
end

------------------------------
--      Player role         --
------------------------------
-- spec.roles = { ranged = true, healer = true }: drawn only for players of those
-- roles (big ranges that only matter to some, e.g. Magmadar's fear). The role is
-- the "role" setting, or with "auto" guessed from the class and the talent tree
-- with the most points (talent tabs in their 1.12 order).
local talentRoles = {
	WARRIOR = { "melee", "melee", "tank" },            -- Arms, Fury, Protection
	PALADIN = { "healer", "tank", "melee" },           -- Holy, Protection, Retribution
	PRIEST  = { "healer", "healer", "ranged" },        -- Discipline, Holy, Shadow
	SHAMAN  = { "ranged", "melee", "healer" },         -- Elemental, Enhancement, Restoration
	DRUID   = { "ranged", "melee", "healer" },         -- Balance, Feral (tank in Bear Form), Restoration
}
local classRoles = { ROGUE = "melee", HUNTER = "ranged", MAGE = "ranged", WARLOCK = "ranged" }
local guessedRole, guessedAt = nil, nil

local function guessRole()
	local _, class = UnitClass("player")
	if classRoles[class] then return classRoles[class] end
	local roles = talentRoles[class]
	if not roles then return "melee" end
	local best, bestPoints = 1, -1
	for tab = 1, 3 do
		local ok, _, _, points = pcall(GetTalentTabInfo, tab)
		if ok and type(points) == "number" and points > bestPoints then best, bestPoints = tab, points end
	end
	local role = roles[best]
	if class == "DRUID" and best == 2 then
		local ok, form = pcall(GetShapeshiftForm)
		if ok and form == 1 then role = "tank" end -- Bear Form
	end
	return role
end

function BigWigsAreas:PlayerRole()
	local set = self.db and self.db.profile.role
	if set and set ~= "auto" then return set end
	local now = GetTime()
	if not guessedRole or now - guessedAt > 10 then -- talents or form may change
		guessedRole, guessedAt = guessRole(), now
	end
	return guessedRole
end

-- false when the spec is limited to roles the player doesn't have
local function forThisRole(spec)
	return not spec.roles or spec.roles[BigWigsAreas:PlayerRole()] and true or false
end

-- Ground shapes (DrawAt, and spec.ground on a unit) are laid over the ground like the
-- server's areas, so they match the spell's own visual on slopes and steps. The DLL builds each
-- ground-fitted shape once per spot (4-7 ms). DucielPerf 0.9.31+ frees a shape 10 s
-- after it is removed, so only the shapes up at once count toward its limit of 1024.
-- Older builds keep every shape for the session, shared with the server areas: there,
-- past GROUND_BUDGET of ours (a BWL run throws 700-900 Technician bombs), a flat
-- shape is drawn instead. Flat too whenever the DLL refuses a ground shape.
local GROUND_BUDGET = 900
local groundDrawn = 0
local shapesFreed = nil -- does this DLL free unused ground shapes (0.9.31+)?

local function groundShapeAllowed()
	if type(DP_SpawnGroundShape) ~= "function" then return false end
	if shapesFreed == nil then
		local stats = type(DP_GetModelStats) == "function" and safe(DP_GetModelStats)
		shapesFreed = type(stats) == "table" and stats.groundShapesFreed ~= nil
	end
	return shapesFreed or groundDrawn < GROUND_BUDGET
end

-- spec.ground: laid over the ground under the unit instead of lying flat at its feet,
-- where uneven floors hide most of a big shape (Onyxia's Lair).
-- With DP_AttachGroundShape (DucielPerf, Nov 23+) the DLL does it all: the shape
-- follows the unit and is fitted to the ground again after a yard of movement or 8
-- degrees of turn, every 100 ms at most, from cached rays (a few % of a first fit).
-- Older DLLs: a ground shape fits one spot and cannot turn, so it is laid again from
-- here when the unit has moved FOLLOW_MOVE yards or turned FOLLOW_TURN
-- (updateGroundFollowers), at most every FOLLOW_GAP s: each new spot casts up to 1089
-- rays (~5-15 ms for a 30-45 yd cone). Without ground shapes at all, the usual flat
-- shape attached to the unit.
local groundFollowers = {} -- owner -> key -> { unit, shape, turn, id, x, y, f, at }
local FOLLOW_MOVE = 2
local FOLLOW_TURN = 8 * 3.14159265 / 180
local FOLLOW_GAP = 0.3
local TWO_PI = 2 * 3.14159265

-- the shape laid over the ground under `unit` now: id, x, y, facing; or nil
local function layUnder(unit, shape, turn)
	if type(DP_UnitWorldPosition) ~= "function" or not groundShapeAllowed() then return nil end
	local ok, x, y, z, facing = pcall(DP_UnitWorldPosition, unit)
	if not (ok and x and y and z) then return nil end
	facing = turn and facing or 0
	local id = spawnSafe(DP_SpawnGroundShape, shape, x, y, z, facing)
	if not id then return nil end
	groundDrawn = groundDrawn + 1
	return id, x, y, facing
end

-- the model for an area on a unit: laid over the ground (spec.ground) or attached flat
-- Every area on a unit is laid over the ground when the DLL can follow it there
-- itself (DP_AttachGroundShape) and the "groundunits" option is on; spec.ground =
-- false keeps one flat. Refits: after GROUND_MOVE yards or 8 degrees, every
-- GROUND_INTERVAL ms at most (the DLL's defaults; it also caps them per frame).
local GROUND_INTERVAL = 100
local GROUND_MOVE = 1

-- returns the model id; or nil, "busy" when this frame's spawn budget is spent
local function spawnOnUnit(owner, key, target, spec)
	if spawnBusy() then return nil, "busy" end
	local native = type(DP_AttachGroundShape) == "function"
	local byDefault = spec.ground == nil and BigWigsAreas.db.profile.groundunits
	if spec.ground or (byDefault and native) then
		local shape = makeSpec(spec)
		if native then
			-- one model id for its whole life: removed and timed like any other area,
			-- and freed by the DLL when the unit is gone
			local ok, id = spawnCall(DP_AttachGroundShape, shape, target, spec.turn and true or false,
			                         GROUND_INTERVAL, GROUND_MOVE)
			if ok and id then
				groundDrawn = groundDrawn + 1
				return id
			end
			-- refused (pool full, no unit...): the older ways below
		end
		-- laid again from Lua (older DLLs): only for areas that ask for it, far too
		-- costly for every area on every moving player
		if spec.ground then
			local id, x, y, f = layUnder(target, shape, spec.turn)
			if id then
				groundFollowers[owner] = groundFollowers[owner] or {}
				groundFollowers[owner][key] = { unit = target, shape = shape, turn = spec.turn, id = id,
				                                x = x, y = y, f = f, at = GetTime() }
				return id
			end
		end
	end
	return spawnAttached(target, spec)
end

local function angleBetween(a, b)
	local d = math.mod(math.abs(a - b), TWO_PI)
	if d > TWO_PI / 2 then d = TWO_PI - d end
	return d
end

-- Every scan: ground shapes on units that moved or turned are laid again there.
local function updateGroundFollowers()
	if not next(groundFollowers) then return end
	local now = GetTime()
	for owner, list in pairs(groundFollowers) do
		for key, g in pairs(list) do
			local areas = unitAreas[owner]
			if not areas or areas[key] ~= g.id then
				list[key] = nil -- removed meanwhile
			elseif now - g.at >= FOLLOW_GAP then
				local ok, x, y, z, facing = pcall(DP_UnitWorldPosition, g.unit)
				if ok and x and y and z then
					facing = g.turn and facing or 0
					local dx, dy = x - g.x, y - g.y
					if (dx * dx + dy * dy >= FOLLOW_MOVE * FOLLOW_MOVE or angleBetween(facing, g.f) >= FOLLOW_TURN)
					   and not spawnBusy() then -- (budget spent: laid again next scan)
						g.at = now
						local id = groundShapeAllowed() and spawnSafe(DP_SpawnGroundShape, g.shape, x, y, z, facing)
						if id then
							groundDrawn = groundDrawn + 1
							removeModel(g.id) -- once the new one is up: no gap
							areas[key] = id
							g.id, g.x, g.y, g.f = id, x, y, facing
						end
					end
				end
			end
		end
		if not next(list) then groundFollowers[owner] = nil end
	end
end

-- Returns the model id, or nil. When the unit can't be found yet, the draw is kept
-- and retried until it is found or its duration has passed.
-- `trust`: `who` is a GUID the DLL's own creature scan just listed: it is used as is,
-- without asking UnitExists (false for summoned creatures such as Dream Fog, GUIDs
-- 0xF140..., which kept their draw waiting for a unit that "did not exist"). The
-- caller removes the area when the mob leaves its scan, not the dead-unit check.
function BigWigsAreas:Draw(owner, key, who, spec, duration, trust)
	if not key or not spec or not self:CanDraw() then return nil end
	if not forThisRole(spec) then return nil end
	self:RemoveDrawn(owner, key)

	local target, state
	if trust and type(who) == "string" then
		target = who
	else
		trust = nil
		target, state = resolveTarget(who)
	end
	local id, why
	if target then
		id, why = spawnOnUnit(owner, key, target, spec)
		if not id and why ~= "busy" then return nil end
	elseif state == "dead" then
		return nil -- nothing on a dead unit
	end
	if not id then
		-- unit not found yet, or this frame's spawn budget is spent: retried by the scanner
		local hasEnd = type(duration) == "number" and duration > 0
		pendingAreas[owner] = pendingAreas[owner] or {}
		pendingAreas[owner][key] = { who = who, spec = spec, hasEnd = hasEnd, trust = trust,
		                             expires = GetTime() + (hasEnd and duration or PENDING_NO_DURATION) }
		return nil
	end
	self:PlaceArea(owner, key, id, duration, not trust and target or nil)
	if not trust then noteAura(owner, key, spec, target, duration, who) end
	return id
end

-- unit (optional): the unit this spot belongs to; the shape goes when it dies or despawns
function BigWigsAreas:DrawAt(owner, key, x, y, z, spec, duration, unit)
	if not key or not spec or not self:CanDraw() then return nil end
	if not forThisRole(spec) then return nil end
	self:RemoveDrawn(owner, key)
	if spawnBusy() then
		-- this frame's spawn budget is spent: drawn by the scanner next frame
		local hasEnd = type(duration) == "number" and duration > 0
		pendingSpots[owner] = pendingSpots[owner] or {}
		pendingSpots[owner][key] = { x = x, y = y, z = z, spec = spec, unit = unit, hasEnd = hasEnd,
		                             expires = GetTime() + (hasEnd and duration or PENDING_NO_DURATION) }
		return nil
	end
	local shapeSpec = makeSpec(spec)
	local id = nil
	if groundShapeAllowed() then
		id = spawnSafe(DP_SpawnGroundShape, shapeSpec, x, y, z)
		if id then groundDrawn = groundDrawn + 1 end
	end
	if not id then
		local path = spawnSafe(DP_ShapeModelPath, shapeSpec)
		if not path then return nil end
		id = safe(DP_SpawnModel, path, x, y, z)
		if not id then return nil end
	end
	self:PlaceArea(owner, key, id, duration, unit)
	return id
end

-- Like Draw, but laid over the ground at the unit's position now, for a unit that
-- does not move (Ragnaros): it matches the floor instead of floating flat. If the
-- unit can't be found yet, the usual flat shape attached to it is drawn instead
-- (and it waits for the unit like Draw).
function BigWigsAreas:DrawOnGround(owner, key, who, spec, duration)
	if not key or not spec or not self:CanDraw() then return nil end
	local target = resolveTarget(who)
	if target and type(DP_UnitWorldPosition) == "function" then
		local ok, x, y, z = pcall(DP_UnitWorldPosition, target)
		if ok and x and y and z then
			return self:DrawAt(owner, key, x, y, z, spec, duration, target)
		end
	end
	return self:Draw(owner, key, who, spec, duration)
end

-- Push back the end of an area that is already drawn. Returns true if there was one.
function BigWigsAreas:Extend(owner, key, duration)
	local areas = unitAreas[owner]
	if not areas or not areas[key] then return false end
	self:CancelScheduledEvent(timerId(owner, key))
	local hasEnd = type(duration) == "number" and duration > 0
	if hasEnd then
		self:ScheduleEvent(timerId(owner, key), self.Remove, duration, self, owner, key)
	end
	local a = auraAreas[owner] and auraAreas[owner][key]
	if a then a.ends = hasEnd and GetTime() + duration or nil end
	return true
end

-- Keep an area drawn until removed (Tail Sweep cones for a whole fight): it is
-- drawn again whenever it is missing, e.g. while nobody targets the boss.
function BigWigsAreas:Keep(owner, key, who, spec)
	if not key or not spec then return nil end
	keptAreas[owner] = keptAreas[owner] or {}
	keptAreas[owner][key] = { who = who, spec = spec }
	return self:Draw(owner, key, who, spec)
end

function BigWigsAreas:RetryPending()
	if not next(pendingAreas) and not next(keptAreas) and not next(pendingSpots) then return end
	local now = GetTime()
	if self:CanDraw() then
		for owner, list in pairs(keptAreas) do
			for key, k in pairs(list) do
				local drawn = unitAreas[owner] and unitAreas[owner][key]
				local waiting = pendingAreas[owner] and pendingAreas[owner][key]
				if not drawn and not waiting then
					self:Draw(owner, key, k.who, k.spec)
				end
			end
		end
	end
	for owner, list in pairs(pendingAreas) do
		for key, p in pairs(list) do
			if now >= p.expires or not self:CanDraw() then
				list[key] = nil
			elseif not spawnBusy() then -- (budget spent: the rest wait for the next frame)
				local target, state
				if p.trust then
					target = p.who
				else
					target, state = resolveTarget(p.who)
				end
				if target then
					local id, why = spawnOnUnit(owner, key, target, p.spec)
					if why ~= "busy" then -- (busy: stays pending for the next frame)
						list[key] = nil
						if id then
							local duration = p.hasEnd and (p.expires - now) or nil
							self:PlaceArea(owner, key, id, duration, not p.trust and target or nil)
							if not p.trust then noteAura(owner, key, p.spec, target, duration, p.who, p.orphan) end
						end
					end
				elseif state == "dead" then
					list[key] = nil -- died before it was found
				end
			end
		end
		if not next(list) then pendingAreas[owner] = nil end
	end
	for owner, list in pairs(pendingSpots) do
		for key, p in pairs(list) do
			if now >= p.expires or not self:CanDraw() then
				list[key] = nil
			elseif spawnBusy() then
				break
			else
				list[key] = nil
				-- (not busy, so DrawAt draws it now instead of putting it back here)
				self:DrawAt(owner, key, p.x, p.y, p.z, p.spec, p.hasEnd and (p.expires - now) or nil, p.unit)
			end
		end
		if not next(list) then pendingSpots[owner] = nil end
	end
end

-- remove what is drawn (or waiting) for this key, but keep a Keep() request
function BigWigsAreas:RemoveDrawn(owner, key)
	if pendingAreas[owner] then pendingAreas[owner][key] = nil end
	if pendingSpots[owner] then pendingSpots[owner][key] = nil end
	if areaUnits[owner] then areaUnits[owner][key] = nil end
	if groundFollowers[owner] then groundFollowers[owner][key] = nil end
	local auras = auraAreas[owner]
	if auras then
		auras[key] = nil
		if not next(auras) then auraAreas[owner] = nil end -- (allowed while onAuraGone iterates)
	end
	local areas = unitAreas[owner]
	if not areas or not areas[key] then return end
	self:CancelScheduledEvent(timerId(owner, key))
	removeModel(areas[key])
	areas[key] = nil
end

function BigWigsAreas:Remove(owner, key)
	if keptAreas[owner] then keptAreas[owner][key] = nil end
	self:RemoveDrawn(owner, key)
end

-- Mobs followed by name (Dream Fog clouds): owner -> key -> { name, spec, guids }.
-- About once a second the mobs of that name around are listed (DucielPerf), each new
-- one gets the shape attached to it and the ones gone lose theirs. With `belowHp`
-- (Firesworn), only the mobs at or under that health % count, and the list is made
-- every scan (POLL) so the shape shows as soon as one gets there.
local trackedMobs = {}
local seenMobs = {} -- scratch: the mobs found this update

function BigWigsAreas:TrackMobs(owner, key, name, spec, belowHp)
	if not key or not name or not spec then return end
	trackedMobs[owner] = trackedMobs[owner] or {}
	self:UntrackMobs(owner, key)
	trackedMobs[owner][key] = { name = name, spec = spec, guids = {}, belowHp = belowHp }
end

-- the mob's health in %, or nil when it can't be read
local function healthPct(guid)
	local ok, hp = pcall(UnitHealth, guid)
	local okMax, maxHp = pcall(UnitHealthMax, guid)
	if not (ok and okMax and hp and maxHp and maxHp > 0) then return nil end
	return hp / maxHp * 100
end

function BigWigsAreas:UntrackMobs(owner, key)
	local list = trackedMobs[owner]
	local t = list and list[key]
	if not t then return end
	for guid in pairs(t.guids) do self:Remove(owner, t.guids[guid]) end
	list[key] = nil
end

-- is this area drawn, or waiting for its unit / for a frame with spawn budget left?
local function areaIsUp(owner, key)
	return (unitAreas[owner] and unitAreas[owner][key])
		or (pendingAreas[owner] and pendingAreas[owner][key])
end

-- `hpOnly`: the update of every scan, for the belowHp tracks only
local function updateTrackedMobs(hpOnly)
	local self = BigWigsAreas
	if not next(trackedMobs) or not self:CanDraw() then return end
	for owner, list in pairs(trackedMobs) do
		for key, t in pairs(list) do
			if t.belowHp or not hpOnly then
			local found = self:FindNearbyCreatures(t.name, 100, nil, SNAPSHOT_SLOW)
			for g in pairs(seenMobs) do seenMobs[g] = nil end
			local now = seenMobs
			for _, guid in ipairs(found) do
				local pct = t.belowHp and healthPct(guid)
				if not t.belowHp or (pct and pct <= t.belowHp and pct > 0) then
					now[guid] = true
				end
				if now[guid] then
					local areaKey = t.guids[guid]
					if not areaKey then
						areaKey = key .. guid -- the area's key, made once per mob
						t.guids[guid] = areaKey
					end
					-- Drawn when new, and again whenever its area is neither up nor
					-- waiting: the DLL refused the shape, the pending draw ran out, or
					-- removeAreasOfDeadUnits dropped it while the mob was out of sight for
					-- a moment. A moving cloud never got another shape once its first
					-- one was lost.
					if not areaIsUp(owner, areaKey) then
						self:Draw(owner, areaKey, guid, t.spec, nil, true)
					end
				end
			end
			for guid, areaKey in pairs(t.guids) do
				if not now[guid] then
					self:Remove(owner, areaKey)
					t.guids[guid] = nil
				end
			end
			end
		end
	end
end

-- /bwareasdebug: what the mob tracking sees (names, guids, drawn or not), to find out
-- why a followed mob (Dream Fog) gets no shape. Stand near a cloud and run it.
local function debugPrint(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cff00ccffAreas:|r " .. msg)
end

-- first casts a boss module said were coming (ExpectCast): spell -> { who, untilT,
-- asked, state, done, castAt }, kept after the fight for /bwareasdebug
local expected = {}

function BigWigsAreas:Debug()
	local self = BigWigsAreas
	debugPrint("CanDraw " .. tostring(self.db and self:CanDraw()) .. ", draw " .. tostring(self.db and self.db.profile.draw)
		.. ", DP_ScanCreatures " .. type(DP_ScanCreatures) .. ", DP_GetNearbyCreatures " .. type(DP_GetNearbyCreatures)
		.. ", DP_AttachGroundShape " .. type(DP_AttachGroundShape) .. ", groundunits " .. tostring(self.db and self.db.profile.groundunits))
	if type(DP_ScanCreatures) == "function" then
		local out = {}
		local ok, n = pcall(DP_ScanCreatures, out, 100)
		debugPrint("DP_ScanCreatures: ok " .. tostring(ok) .. ", n " .. tostring(n))
		if ok and type(n) == "number" and n > 0 and type(out[1]) == "table" then
			local fields = ""
			for k, v in pairs(out[1]) do fields = fields .. k .. "=" .. tostring(v) .. " " end
			debugPrint("first entry: " .. fields)
			local shown = 0
			for i = 1, n do
				local c = out[i]
				local name = c and (c.name or c.Name)
				if name and (string.find(string.lower(name), "fog") or string.find(string.lower(name), "dream") or string.find(string.lower(name), "cloud")) then
					debugPrint("  near: " .. tostring(name) .. " " .. tostring(c.guid))
					shown = shown + 1
				end
			end
			if shown == 0 then debugPrint("  no creature named like fog/dream/cloud in the " .. n .. " listed") end
		end
	end
	local now = GetTime()
	for spell, e in pairs(expected) do
		local name = castSpells[spell] and castSpells[spell].name or tostring(spell)
		debugPrint(string.format("expected %s on %s, asked %.1f s ago for %.1f s: %s%s", name, tostring(e.who),
			now - e.asked, e.untilT, tostring(e.state),
			e.castAt and string.format("; first cast %.1f s after the call", e.castAt - e.asked) or "; no cast seen since"))
	end
	-- areas showing a debuff on a player (spec.aura), and those kept after their fight
	local auraShown = false
	for owner, list in pairs(auraAreas) do
		for key, a in pairs(list) do
			auraShown = true
			debugPrint(string.format("debuff area %s on %s (%s, %s): %s, %s", tostring(a.aura), tostring(a.name), key,
				ownerName(owner), a.ends and string.format("ends in %.1f s", a.ends - now) or "no end",
				a.orphan and "kept after its fight" or "fight running"))
		end
	end
	for owner, list in pairs(pendingAreas) do
		for key, p in pairs(list) do
			if p.spec.aura then
				auraShown = true
				debugPrint(string.format("debuff area %s on %s (%s, %s): waiting for the player, gives up in %.1f s%s",
					tostring(p.spec.aura), tostring(p.who), key, ownerName(owner), p.expires - now,
					p.orphan and ", kept after its fight" or ""))
			end
		end
	end
	if not auraShown then debugPrint("no debuff area on a player") end
	for i = 1, table.getn(orphanLog) do
		debugPrint("  " .. orphanLog[i])
	end
	if not next(trackedMobs) then debugPrint("no mob tracked (no fight running, or the module's drawareas option is off)") end
	for owner, list in pairs(trackedMobs) do
		for key, t in pairs(list) do
			local found = self:FindNearbyCreatures(t.name, 100, nil, 0)
			debugPrint("tracking '" .. t.name .. "' (" .. key .. "): " .. table.getn(found) .. " found")
			for _, guid in ipairs(found) do
				local okE, exists = pcall(UnitExists, guid)
				local areaKey = t.guids[guid]
				debugPrint("  " .. guid .. " exists " .. tostring(okE and exists and true or false) .. ", area key " .. tostring(areaKey)
					.. ", up " .. tostring(areaKey and areaIsUp(owner, areaKey) and true or false))
			end
		end
	end
end

SLASH_BWAREASDEBUG1 = "/bwareasdebug"
SlashCmdList["BWAREASDEBUG"] = function() BigWigsAreas:Debug() end

------------------------------
--      Cleave range        --
------------------------------
-- A mob's cleave (Spell.dbc effect 58 with chain targets, range "combat range") does
-- not hit a cone in front of it: the server (vmangos/Tortoise Spell.cpp, chain
-- targets of a melee spell) hits its target plus the nearest units within the
-- spell's range of that target. So a circle is drawn around each cleaving mob's
-- current target. Radius per mob from the hits in the raid logs (MC, BWL, Onyxia):
-- 8 yd for the 5 yd "combat range" cleaves (hits stop at ~8: body sizes add), 10 for
-- the cleaves with a 10 yd radius (Razorgore, Flamewaker Elite, Onyxian Flamespawn).
local cleaveMobs = {
	["Molten Core"] = {
		["Flamewaker Elite"] = 10, ["Flamewaker Protector"] = 8, ["Lava Reaver"] = 8,
	},
	["Blackwing Lair"] = {
		["Death Talon Wyrmguard"] = 8, ["Death Talon Overseer"] = 8, ["Blackwing Legionnaire"] = 8,
		["Death Talon Dragonspawn"] = 8, ["Death Talon Captain"] = 8, ["Blackwing Guardsman"] = 8,
		["Broodlord Lashlayer"] = 8, ["Razorgore the Untamed"] = 10, ["Vaelastrasz the Corrupt"] = 8,
		["Nefarian"] = 8,
	},
	["Onyxia's Lair"] = {
		["Onyxia"] = 10, ["Onyxian Warder"] = 8, ["Onyxian Flamespawn"] = 10,
	},
}
local cleaveSpecs = {}  -- radius -> spec
local cleaveFound = {}  -- mob guid -> radius (the cleaving mobs around, refreshed every second)
local cleaveDrawn = {}  -- mob guid -> guid of the target its circle is on
local cleaveKeys = {}   -- mob guid -> area key (made once per mob)

local function cleaveSpec(radius)
	local spec = cleaveSpecs[radius]
	if not spec then
		spec = { shape = "circle", radius = radius, r = 1, g = 0.85, b = 0.2, fill = 0.1, edge = 0.8 }
		cleaveSpecs[radius] = spec
	end
	return spec
end

function BigWigsAreas:ClearCleaves()
	for mob in pairs(cleaveDrawn) do
		self:Remove(self, cleaveKeys[mob])
		cleaveDrawn[mob] = nil
	end
	for mob in pairs(cleaveFound) do cleaveFound[mob] = nil end
	for mob in pairs(cleaveKeys) do cleaveKeys[mob] = nil end
end

local function cleavesWanted()
	local self = BigWigsAreas
	return self.db and self.db.profile.cleaves and self:CanDraw()
		and type(DP_UnitTarget) == "function" and cleaveMobs[currentZone()]
end

-- every second: the cleaving mobs around (DucielPerf's mob list)
local function findCleavers()
	local self = BigWigsAreas
	local list = cleavesWanted()
	for mob in pairs(cleaveFound) do cleaveFound[mob] = nil end
	if not list then return end
	for name, radius in pairs(list) do
		local found = self:FindNearbyCreatures(name, 100, nil, SNAPSHOT_SLOW)
		for i = 1, table.getn(found) do cleaveFound[found[i]] = radius end
	end
end

-- every scan (0.25 s): a circle on each cleaving mob's current target, moved when the
-- target changes (taunt, tank swap), gone when it has none or the mob is gone
-- First casts after a pull (castSpells `mob` + `firstFrom` / `firstUntil`, or `firsts`): every scan
-- the watched mobs around (listed about once a second) are checked; when one enters
-- combat, its spell is drawn on it from firstFrom s after that until firstUntil
-- (removed earlier when the cast comes, see onCastEvent). Leaving combat resets it.
local pulledMobs = {}   -- mob guid -> true while in combat
local pullMobs = {}     -- name -> guids around (refreshed once a second)

------------------------------
--   Game object areas      --
------------------------------
-- Traps and devices with a fixed area while they are armed (DucielPerf 0.9.59+,
-- DP_ScanGameObjects). entry -> { zone, radius, armed state, colour }.
-- Blackwing Lair's Suppression Devices (server script go_engin_suppression):
-- armed = GO_STATE_READY (1); every 6 s an armed device slows every player within
-- 15 yd of it (the script's own distance, not the spell's 20 yd radius). A rogue's
-- disarm sets GO_STATE_ACTIVE (0); it re-arms with a 1 in 5 chance every 6 s, and
-- they all stay off once Broodlord Lashlayer is dead. A light circle while armed.
local goAreas = {
	[179784] = { zone = "Blackwing Lair", radius = 15, armed = 1,
	             spec = { shape = "circle", radius = 15, r = 0.6, g = 0.4, b = 1, fill = 0.07, edge = 0.5 } },
}
local goFilter = {}
for entry in pairs(goAreas) do goFilter[entry] = true end
local goScanOut = {}   -- filled by DP_ScanGameObjects, entries reused
local goDrawn = {}     -- object guid -> model id
local goSeen = {}      -- scratch: armed objects this scan

local function clearGameObjectAreas()
	for guid, id in pairs(goDrawn) do
		removeModel(id)
		goDrawn[guid] = nil
	end
end

local function scanGameObjects()
	local self = BigWigsAreas
	if type(DP_ScanGameObjects) ~= "function" or type(DP_SpawnGroundShape) ~= "function" then return end
	local zone = currentZone()
	local wanted = self.db and self.db.profile.draw and self.db.profile.ground and self:CanDraw()
	if wanted then
		wanted = false
		for _, info in pairs(goAreas) do
			if info.zone == zone then wanted = true end
		end
	end
	if not wanted then
		if next(goDrawn) then clearGameObjectAreas() end
		return
	end
	local ok, n = pcall(DP_ScanGameObjects, goScanOut, 100, goFilter)
	if not ok or type(n) ~= "number" then return end
	for g in pairs(goSeen) do goSeen[g] = nil end
	for i = 1, n do
		local o = goScanOut[i]
		local info = o and goAreas[o.entry]
		if info and info.zone == zone and o.state == info.armed and o.guid then
			goSeen[o.guid] = true
			if not goDrawn[o.guid] and not spawnBusy() then -- (busy: next scan)
				goDrawn[o.guid] = spawnSafe(DP_SpawnGroundShape, info.spec, o.x, o.y, o.z) or false
			end
		end
	end
	for guid, id in pairs(goDrawn) do
		if not goSeen[guid] then
			if id then removeModel(id) end
			goDrawn[guid] = nil
		end
	end
end

-- refresh: list the watched mobs around again (once a second)
local function checkPulls(refresh)
	local self = BigWigsAreas
	if not next(pullWatch) or not (self.db and self.db.profile.casts) or not self:CanDraw() then return end
	if not hasCreatureList() then return end
	local zone = currentZone()
	for name, entries in pairs(pullWatch) do
		if pullZones[name][zone] then
			if refresh or not pullMobs[name] then
				pullMobs[name] = self:FindNearbyCreatures(name, 100, nil, SNAPSHOT_SLOW)
			end
			for _, guid in ipairs(pullMobs[name]) do
				local ok, inCombat = pcall(UnitAffectingCombat, guid)
				if ok and inCombat and not pulledMobs[guid] and not friendlyMob(guid) then
					pulledMobs[guid] = true
					for _, e in ipairs(entries) do
						local key = "cast" .. e.spell .. guid
						local spec, length = e.info.spec, e.untilT - e.from
						self:ScheduleEvent("BigWigsAreaFirst" .. key, function()
							self:Draw(self, key, guid, spec, length)
						end, e.from)
					end
				elseif ok and not inCombat and pulledMobs[guid] then
					pulledMobs[guid] = nil
				end
			end
		end
	end
end

local function updateCleaves()
	local self = BigWigsAreas
	if not cleavesWanted() then
		if next(cleaveDrawn) then self:ClearCleaves() end
		return
	end
	for mob, radius in pairs(cleaveFound) do
		local ok, target = pcall(DP_UnitTarget, mob)
		if not ok or type(target) ~= "string" or target == "" or target == "0x0000000000000000" then
			target = nil
		end
		if target ~= cleaveDrawn[mob] then
			if cleaveDrawn[mob] then self:Remove(self, cleaveKeys[mob]) end
			cleaveDrawn[mob] = target
			if target then
				if not cleaveKeys[mob] then cleaveKeys[mob] = "cleave" .. mob end
				self:Draw(self, cleaveKeys[mob], target, cleaveSpec(radius))
			end
		end
	end
	for mob in pairs(cleaveDrawn) do
		if not cleaveFound[mob] then
			self:Remove(self, cleaveKeys[mob])
			cleaveDrawn[mob] = nil
			cleaveKeys[mob] = nil
		end
	end
end

-- Every area of `owner` goes. With `keepAuras` (the end of its fight, from the
-- module's Disengage: boss killed, trash mob dead, wipe, module turned off), the
-- areas that show a debuff on a player (spec.aura) stay: the debuff, and the danger
-- around the player, outlive the mob that put it (Alchemist's Fire when the Blackwing
-- Alchemists die, Living Bomb when Geddon dies). They go when the debuff fades
-- (onAuraGone), the player dies or goes out of sight (removeAreasOfDeadUnits), or
-- their duration ends (ORPHAN_MAX s when they had none). Everything else (shapes on
-- the boss, Keep, followed mobs, spots) goes at once, as before.
function BigWigsAreas:RemoveOwner(owner, keepAuras)
	keptAreas[owner] = nil
	pendingSpots[owner] = nil
	trackedMobs[owner] = nil
	-- debuff draws still waiting for their player (out of sight, or no spawn budget
	-- left this frame) keep waiting
	local pending = pendingAreas[owner]
	if pending then
		for key, p in pairs(pending) do
			if keepAuras and p.spec.aura and p.hasEnd and not p.trust then
				p.orphan = true
			else
				pending[key] = nil
			end
		end
		if not next(pending) then pendingAreas[owner] = nil end
	end
	local areas = unitAreas[owner]
	if not areas then return end
	local auras = auraAreas[owner]
	local now = GetTime()
	for key in pairs(areas) do
		local a = keepAuras and auras and auras[key]
		if a then
			if not a.orphan then
				a.orphan = true
				if not a.ends then
					a.ends = now + ORPHAN_MAX
					self:ScheduleEvent(timerId(owner, key), self.Remove, ORPHAN_MAX, self, owner, key)
				end
				logOrphan(string.format("kept %s (%s) of %s on %s at its fight's end, %.1f s left",
					tostring(a.aura), key, ownerName(owner), tostring(a.name), a.ends - now))
			end
		else
			self:Remove(owner, key) -- (clears areas[key]: allowed while iterating)
		end
	end
	if not next(areas) then
		unitAreas[owner] = nil
		areaUnits[owner] = nil
		groundFollowers[owner] = nil
		auraAreas[owner] = nil
	end
end

-- "X fades from Y." / "X fades from you.": the client's own strings when they are
-- plain "%s" ones, else the English ones
local function fadePattern(fmt, fallback)
	if type(fmt) ~= "string" or string.find(fmt, "%%%d") then fmt = fallback end
	fmt = string.gsub(fmt, "([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
	fmt = string.gsub(fmt, "%%s", "(.+)")
	return "^" .. fmt .. "$"
end
local FADE_SELF = fadePattern(AURAREMOVEDSELF, "%s fades from you.")
local FADE_OTHER = fadePattern(AURAREMOVEDOTHER, "%s fades from %s.")

-- A debuff faded: the areas kept after their fight for it on that player go. (While
-- its fight runs, a module removes its own areas: only the kept ones are looked at.)
local function onAuraGone(msg)
	if type(msg) ~= "string" or (not next(auraAreas) and not next(pendingAreas)) then return end
	local _, _, aura = string.find(msg, FADE_SELF)
	local name
	if aura then
		name = UnitName("player")
	else
		_, _, aura, name = string.find(msg, FADE_OTHER)
		if not aura then return end
	end
	local self = BigWigsAreas
	for owner, list in pairs(auraAreas) do
		for key, a in pairs(list) do
			if a.orphan and a.aura == aura and a.name == name then
				logOrphan(string.format("removed %s (%s) of %s on %s: faded", aura, key, ownerName(owner), tostring(name)))
				self:Remove(owner, key) -- (clears list[key]: allowed while iterating)
			end
		end
	end
	for owner, list in pairs(pendingAreas) do
		for key, p in pairs(list) do
			if p.orphan and p.spec.aura == aura and p.who == name then
				list[key] = nil
			end
		end
	end
end

local fadeWatcher = CreateFrame("Frame")
fadeWatcher:RegisterEvent("CHAT_MSG_SPELL_AURA_GONE_SELF")
fadeWatcher:RegisterEvent("CHAT_MSG_SPELL_AURA_GONE_PARTY")
fadeWatcher:RegisterEvent("CHAT_MSG_SPELL_AURA_GONE_OTHER")
fadeWatcher:SetScript("OnEvent", function() onAuraGone(arg1) end)

-- Every scan: an area whose unit died or despawned goes at once. A Keep() area
-- comes back when its unit is alive and in sight again.
local function removeAreasOfDeadUnits()
	if not next(areaUnits) then return end
	local self = BigWigsAreas
	for owner, list in pairs(areaUnits) do
		for key, unit in pairs(list) do
			local state = unitState(unit)
			if state then
				local a = auraAreas[owner] and auraAreas[owner][key]
				if a and a.orphan then
					logOrphan(string.format("removed %s (%s) of %s on %s: %s", tostring(a.aura), key,
						ownerName(owner), tostring(a.name), state))
				end
				self:RemoveDrawn(owner, key) -- clears list[key] (allowed while iterating)
			end
		end
		if not next(list) then areaUnits[owner] = nil end
	end
end

function BigWigsAreas:RemoveAll()
	for owner in pairs(keptAreas) do
		keptAreas[owner] = nil
	end
	for owner in pairs(pendingAreas) do
		pendingAreas[owner] = nil
	end
	for owner in pairs(pendingSpots) do
		pendingSpots[owner] = nil
	end
	for owner in pairs(trackedMobs) do
		trackedMobs[owner] = nil
	end
	self:ClearCleaves()
	for owner in pairs(unitAreas) do
		self:RemoveOwner(owner) -- (no keepAuras: the areas kept after their fight go too)
	end
	for owner in pairs(auraAreas) do
		auraAreas[owner] = nil
	end
	self:ClearGround()
end

------------------------------
--      Ground scanner      --
------------------------------

local drawnGround = {} -- area guid -> model id (false: spawn failed, don't retry)
local watchedZones = {}
for _, info in pairs(groundSpells) do
	for _, zone in ipairs(info.zones) do watchedZones[zone] = true end
end

-- Deep Breath bands: caster -> { id = model id or nil, t = GetTime() when drawn }
local breathBands = {}

local function clearBreathBands()
	for caster, b in pairs(breathBands) do
		if b.id then removeModel(b.id) end
		breathBands[caster] = nil
	end
end

-- faint predicted Deep Breath band: which spot it is drawn for, and its model
local predicted = { spot = nil, id = nil }

local function clearPrediction()
	if predicted.id then removeModel(predicted.id) end
	predicted.id = nil
	predicted.spot = nil
end

function BigWigsAreas:ClearGround()
	for guid, id in pairs(drawnGround) do
		if id then removeModel(id) end
		drawnGround[guid] = nil
	end
	clearBreathBands()
	clearPrediction()
	clearGameObjectAreas()
end

-- Onyxia starts casting Deep Breath (her emote): the predicted band turns bright now
function BigWigsAreas:DeepBreathCast()
	breathCastAt = GetTime()
end

-- Called every scan in Onyxia's Lair. breathing: a real breath band is up.
local function predictBreath(breathing)
	if breathing or type(DP_UnitWorldPosition) ~= "function" then
		clearPrediction()
		return
	end
	local onyxia = resolveTarget("Onyxia")
	if not onyxia then return end -- nobody targets her right now: keep what is drawn
	local ok, x, y, z = pcall(DP_UnitWorldPosition, onyxia)
	if not ok or not x or not y or not z or z < FLYING_ABOVE then
		clearPrediction() -- on the ground (phases 1 and 3)
		return
	end
	for i, s in ipairs(breathSpots) do
		for swap = 0, 1 do
			local sx, sy, ex, ey = s[1], s[2], s[3], s[4]
			if swap == 1 then sx, sy, ex, ey = s[2], s[1], s[4], s[3] end
			local dx, dy = x - sx, y - sy
			if dx * dx + dy * dy <= SPOT_RANGE * SPOT_RANGE then
				-- bright during the cast, faint otherwise
				local casting = breathCastAt and GetTime() - breathCastAt < BREATH_CAST
				local key = (i * 2 + swap) * 2 + (casting and 1 or 0)
				if predicted.spot ~= key then
					clearPrediction()
					local spec = {}
					for k, v in pairs(casting and breathBand or breathPredict) do spec[k] = v end
					spec.length = math.min(math.sqrt((ex - sx) * (ex - sx) + (ey - sy) * (ey - sy)) + BREATH_AHEAD, 100)
					spec.back = BREATH_BACK
					spec.width = BREATH_HALF_WIDTH * 2
					predicted.id = spawnSafe(DP_SpawnGroundShape, spec, sx, sy, BREATH_FLOOR_Z, math.atan2(ey - sy, ex - sx))
					predicted.spot = key
				end
				return
			end
		end
	end
	clearPrediction() -- flying between spots
end

-- points: caster -> list of Heated Ground areas seen this scan
local function updateBreathBands(points)
	local now = GetTime()
	for caster, list in pairs(points) do
		if not breathBands[caster] and table.getn(list) >= 2 then
			-- the two areas farthest apart are the ends of the flight line
			local a1, a2, best = nil, nil, -1
			for i = 1, table.getn(list) do
				for j = i + 1, table.getn(list) do
					local dx, dy = list[j].x - list[i].x, list[j].y - list[i].y
					local d = dx * dx + dy * dy
					if d > best then best, a1, a2 = d, list[i], list[j] end
				end
			end
			local length = math.sqrt(best)
			local id = nil
			if length > 1 then
				-- she is at the end she breathes from when the Heated Ground appears:
				-- start the band there (less behind her, more past the far end)
				if type(DP_UnitWorldPosition) == "function" then
					local ok, ox, oy = pcall(DP_UnitWorldPosition, caster)
					if ok and ox and oy then
						local d1 = (ox - a1.x) * (ox - a1.x) + (oy - a1.y) * (oy - a1.y)
						local d2 = (ox - a2.x) * (ox - a2.x) + (oy - a2.y) * (oy - a2.y)
						if d2 < d1 then a1, a2 = a2, a1 end
					end
				end
				local spec = {}
				for k, v in pairs(breathBand) do spec[k] = v end
				spec.length = math.min(length + BREATH_AHEAD, 100)
				spec.back = BREATH_BACK
				spec.width = BREATH_HALF_WIDTH * 2
				local facing = math.atan2(a2.y - a1.y, a2.x - a1.x)
				id = spawnSafe(DP_SpawnGroundShape, spec, a1.x, a1.y, a1.z, facing)
			end
			breathBands[caster] = { id = id, t = now }
			breathCastAt = nil -- this breath's cast is over: the prediction comes back faint
		end
	end
	for caster, b in pairs(breathBands) do
		-- the band stays where the breath went until its Heated Ground is gone (it
		-- does not follow her to the next spot); while it is up there is no
		-- prediction. Then the next breath can be drawn.
		local list = points[caster]
		if not list or table.getn(list) == 0 then
			if b.id then removeModel(b.id) end
			breathBands[caster] = nil
		end
	end
end

local scanSerial = 0
local seenGround = {}   -- area guid -> scanSerial of the last scan that saw it
local breathPoints = {} -- caster -> Heated Ground areas of one Deep Breath (this scan)
local scanOut = {}      -- filled by DP_ScanAreaEffects, entries reused scan after scan
local groundFilter = nil -- spell id -> true, the ground spells watched (made at the first scan)

-- spell id -> radius -> spec: made once, not for every new area
local groundSpecs = {}
local function groundSpec(spellId, info, radius)
	local byRadius = groundSpecs[spellId]
	if not byRadius then
		byRadius = {}
		groundSpecs[spellId] = byRadius
	end
	local spec = byRadius[radius]
	if not spec then
		spec = { shape = "circle", radius = radius, r = info.r, g = info.g, b = info.b,
		         fill = info.fill or defaultFill, edge = info.edge or defaultEdge }
		byRadius[radius] = spec
	end
	return spec
end

local function scanGround()
	local self = BigWigsAreas
	if not (self.db and self.db.profile.draw and self.db.profile.ground) or not hasGroundDll() then
		if next(drawnGround) then self:ClearGround() end
		return
	end
	local zone = currentZone()
	if not watchedZones[zone] then
		if next(drawnGround) then self:ClearGround() end
		return
	end

	-- DP_ScanAreaEffects (newer DucielPerf) fills our own table, reusing its
	-- entries, with only the spells we watch; DP_GetAreaEffects builds a new
	-- table for every spell area around, 4 times a second
	local list, n
	if type(DP_ScanAreaEffects) == "function" then
		if not groundFilter then
			groundFilter = {}
			for id in pairs(groundSpells) do groundFilter[id] = true end
		end
		local ok, count = pcall(DP_ScanAreaEffects, scanOut, RANGE, groundFilter)
		if not ok or type(count) ~= "number" then return end
		list, n = scanOut, count
	else
		list = safe(DP_GetAreaEffects, RANGE)
		if type(list) ~= "table" then return end
		n = table.getn(list)
	end

	-- runs 4 times a second: reuses its tables instead of making new ones
	scanSerial = scanSerial + 1
	for _, points in pairs(breathPoints) do
		for i = table.getn(points), 1, -1 do points[i] = nil end
		table.setn(points, 0)
	end
	for i = 1, n do
		local a = list[i]
		local info = a and groundSpells[a.spellId]
		if info and a.guid then
			seenGround[a.guid] = scanSerial
			if breathPathSpells[a.spellId] and a.caster and a.x and a.y then
				local points = breathPoints[a.caster]
				if not points then
					points = {}
					breathPoints[a.caster] = points
				end
				table.insert(points, a)
			end
			if drawnGround[a.guid] == nil then
				if friendlyMob(a.caster) then
					-- left by an enslaved mob (a Mad Servant's Flamestrike): not drawn
					drawnGround[a.guid] = false
				elseif not spawnBusy() then -- (budget spent: drawn at the next scan)
					drawnGround[a.guid] = spawnSafe(DP_SpawnGroundShape, groundSpec(a.spellId, info, a.radius or 5),
					                                a.x, a.y, a.z) or false
				end
			end
		end
	end
	for guid, id in pairs(drawnGround) do
		if seenGround[guid] ~= scanSerial then
			if id then removeModel(id) end
			drawnGround[guid] = nil
		end
	end
	-- forget areas gone since (also those dropped by ClearGround)
	for guid, serial in pairs(seenGround) do
		if serial ~= scanSerial then seenGround[guid] = nil end
	end

	updateBreathBands(breathPoints)

	if zone == "Onyxia's Lair" then
		local breathing = false
		for _, b in pairs(breathBands) do
			breathing = true -- a breath's fire is still up (drawn or not): no prediction yet
		end
		predictBreath(breathing)
	end
end

-- Every POLL s, one scan. The once-a-second jobs take turns (scan phase 0-3) instead
-- of all landing on the same frame: phase 0 lists the mobs around (one shared
-- snapshot, see creatureSnapshot) for the tracked mobs and the cleavers, phase 1
-- re-lists the pull watches (same snapshot), phase 2 scans the game objects.
-- Every frame: the spawn budget starts again, and draws put off by it are retried.
local scanner = CreateFrame("Frame")
scanner.elapsed = 0
scanner.phase = 0
scanner:SetScript("OnUpdate", function()
	frameSpent, frameSpawns = 0, 0
	this.elapsed = this.elapsed + arg1
	if this.elapsed >= POLL then
		this.elapsed = 0
		this.phase = math.mod(this.phase + 1, 4)
		local phase = this.phase
		scanZone = GetRealZoneText()
		retrySoon = false
		scanGround()
		if BigWigsAreas.db then
			removeAreasOfDeadUnits()
			updateGroundFollowers()
			BigWigsAreas:RetryPending()
			if phase == 0 then
				updateTrackedMobs()
				findCleavers()
			else
				updateTrackedMobs(true)
			end
			updateCleaves()
			checkPulls(phase == 1)
			if phase == 2 then scanGameObjects() end
		end
	elseif retrySoon and BigWigsAreas.db then
		-- draws put off by the spawn budget: next frame, not next scan
		retrySoon = false
		BigWigsAreas:RetryPending()
	end
end)
------------------------------
--      Cast watcher        --
------------------------------

local castZones = {}
for _, info in pairs(castSpells) do
	for _, zone in ipairs(info.zones) do castZones[zone] = true end
end

local instantDrawn = {} -- key -> GetTime() of the last draw (one draw per cast)

-- a unit token ("target", "raid3target"...) currently showing this GUID, or nil
local function tokenIs(token, guid)
	local ok, exists, g = pcall(UnitExists, token)
	return ok and exists and g == guid
end

local function tokenForGuid(guid)
	for i = 1, table.getn(TARGET_TOKENS) do
		if tokenIs(TARGET_TOKENS[i], guid) then return TARGET_TOKENS[i] end
	end
	for i = 1, GetNumRaidMembers() do
		if tokenIs(RAID_TARGETS[i], guid) then return RAID_TARGETS[i] end
	end
	for i = 1, GetNumPartyMembers() do
		if tokenIs(PARTY_TARGETS[i], guid) then return PARTY_TARGETS[i] end
	end
	return nil
end

local throwCount = 0 -- unique keys for thrown spells (several can be in the air)

-- world position of the caster's current target (who a "cast at a position" spell
-- such as Flamestrike or a Technician's Bomb is aimed at), or nil. The caster has to
-- be someone's target or mouseover so that its own target can be read.
local function casterTargetPosition(caster)
	if type(DP_UnitWorldPosition) ~= "function" then return nil end
	-- DucielPerf DP_UnitTarget (if present): any visible unit's target, without
	-- anyone having the caster targeted
	if type(DP_UnitTarget) == "function" then
		local ok, tguid = pcall(DP_UnitTarget, caster)
		if ok and type(tguid) == "string" and tguid ~= "" and tguid ~= "0x0000000000000000" then
			local ok2, x, y, z = pcall(DP_UnitWorldPosition, tguid)
			if ok2 and x and y then return x, y, z end
		end
	end
	local token = tokenForGuid(caster)
	if not token then return nil end
	local ok, exists, tguid = pcall(UnitExists, token .. "target")
	if not (ok and exists) then return nil end
	local ok2, x, y, z = pcall(DP_UnitWorldPosition, tguid or (token .. "target"))
	if ok2 and x and y then return x, y, z end
	return nil
end

local function onCastEvent(caster, target, action, spell, castTime)
	local info = castSpells[spell]
	if not info or not caster then return end
	local self = BigWigsAreas
	if not (self.db and self.db.profile.casts) then return end
	if info.casters then
		local ok, name = pcall(UnitName, caster)
		if not ok or not info.casters[name] then return end
	end
	local key = "cast" .. spell .. caster
	if friendlyMob(caster) then
		-- enslaved / mind-controlled: nothing of it is drawn, and what was is dropped
		self:CancelScheduledEvent("BigWigsAreaEvery" .. key)
		self:CancelScheduledEvent("BigWigsAreaFirst" .. key)
		self:Remove(self, key)
		return
	end
	if info.atTargetFor then
		-- instant, leaves something on the ground where its target stands now
		-- (Magmadar's Lava Bomb): one ground circle per throw, for atTargetFor s
		if action ~= "START" and action ~= "CAST" then return end
		if not target or target == "" or target == "0x0000000000000000" then return end
		if not castZones[GetRealZoneText()] then return end
		if type(DP_UnitWorldPosition) ~= "function" then return end
		local now = GetTime()
		local once = key .. target
		if instantDrawn[once] and now - instantDrawn[once] < 1 then return end -- START then CAST
		instantDrawn[once] = now
		local ok, x, y, z = pcall(DP_UnitWorldPosition, target)
		if not (ok and x and y) then return end
		throwCount = throwCount + 1
		self:DrawAt(self, key .. ":" .. throwCount, x, y, z, info.spec, info.atTargetFor)
		return
	end
	if info.every then
		-- instant spell recast on a fixed timer by each mob: draw it before the next one
		if action ~= "START" and action ~= "CAST" then return end
		if not castZones[GetRealZoneText()] then return end
		local now = GetTime()
		if instantDrawn[key] and now - instantDrawn[key] < 1 then return end
		instantDrawn[key] = now
		local e = expected[spell]
		if e and not e.castAt and now >= e.asked then e.castAt = now end -- (for /bwareasdebug)
		self:CancelScheduledEvent("BigWigsAreaFirst" .. key) -- the first cast came before its drawing
		self:Remove(self, key) -- this cast is the one the circle was warning about
		-- `during`: also drawn now, for as long as the spell hits (a channel)
		if info.during then self:Draw(self, key, caster, info.spec, info.during) end
		self:ScheduleEvent("BigWigsAreaEvery" .. key, function()
			local ok, dead = pcall(UnitIsDead, caster)
			if ok and dead then return end
			if friendlyMob(caster) then return end -- enslaved meanwhile
			self:Draw(self, key, caster, info.spec, info.window)
		end, info.every)
		-- `after`: another spell this one is followed by at a fixed time (Razorgore's
		-- War Stomp 10 s after his Conflagration), drawn on the caster before it
		if info.after then
			local a = info.after
			local afterKey = "after" .. spell .. caster
			self:ScheduleEvent("BigWigsAreaAfter" .. afterKey, function()
				local ok, dead = pcall(UnitIsDead, caster)
				if ok and dead then return end
				self:Draw(self, afterKey, caster, a.spec, a.length)
			end, a.delay)
		end
	elseif info.instant then
		-- instant or channeled spell whose hit comes later. Whirlwind is channeled:
		-- SuperWoW sends START (cast time 0) then CHANNEL (with the channel length),
		-- not CAST, so draw on whichever comes first and don't redraw for the others.
		if action ~= "START" and action ~= "CHANNEL" and action ~= "CAST" then return end
		if not castZones[GetRealZoneText()] then return end
		-- on the caster, or on the unit the spell was cast on (a debuff)
		local who = caster
		if info.onTarget then
			who = target
			if not who or who == "" or who == "0x0000000000000000" then return end
		end
		-- spells sharing a `group` share one drawing per unit (Brood Power: Bronze
		-- on the tank and its spin hits, cast by the tank itself every second)
		if info.group then key = "cast" .. info.group .. who end
		local now = GetTime()
		if instantDrawn[key .. spell] and now - instantDrawn[key .. spell] < 0.5 then return end
		instantDrawn[key .. spell] = now
		local duration = info.instant
		if action == "CHANNEL" and castTime and castTime > 0 then
			duration = castTime / 1000 + 0.2
		end
		-- `refresh`: already drawn, only push its end back (no flicker)
		if info.refresh and self:Extend(self, key, duration) then return end
		self:Draw(self, key, who, info.spec, duration)
	elseif action == "START" then
		if not castZones[GetRealZoneText()] then return end
		if info.atCasterTarget then
			-- cast at the spot where the caster's target stands now; the circle stays
			-- there even if that player moves (Flamestrike)
			local x, y, z = casterTargetPosition(caster)
			if x then
				if info.landing then
					-- one circle per throw, left to land after the cast ends
					throwCount = throwCount + 1
					key = key .. ":" .. throwCount
					self:DrawAt(self, key, x, y, z, info.spec, (castTime or 1500) / 1000 + info.landing)
				else
					-- the cast dies with its caster: so does the circle
					self:DrawAt(self, key, x, y, z, info.spec, (castTime or 2000) / 1000 + 0.3, caster)
				end
			end
			return
		end
		if info.atCaster then
			-- dropped where the caster is now, even if it moves on (Bat Rider bombs)
			if type(DP_UnitWorldPosition) ~= "function" then return end
			local ok, x, y, z = pcall(DP_UnitWorldPosition, caster)
			if ok and x and y then
				-- the caster may fly (bats): draw on the ground below it
				if type(DP_GroundHeight) == "function" then
					local ok2, gz = pcall(DP_GroundHeight, x, y, z)
					if ok2 and type(gz) == "number" then z = gz end
				end
				self:DrawAt(self, key, x, y, z, info.spec, (castTime or 3000) / 1000 + 0.3, caster)
			end
			return
		end
		-- on the caster, or on the cast's target (Fireball splash)
		local who = caster
		if info.onTarget then
			who = target
			if not who or who == "" or who == "0x0000000000000000" then return end
		end
		-- drawn until the cast ends; removed early on CAST/FAIL
		self:Draw(self, key, who, info.spec, (castTime or 2000) / 1000 + 0.3)
	elseif (action == "CAST" or action == "FAIL") and not info.landing then
		-- (thrown spells keep their circle until they land; removed by their timer)
		self:Remove(self, key)
	end
end

-- A boss module knows when the first cast of an `every` spell is due, which the
-- cast watcher can't (it only predicts a cast from the one before): Razorgore's
-- first Conflagration after he is freed. Draws the spell's area on `who` (a name,
-- unit or GUID) from `from` s from now until `untilT` s from now, under the same key
-- as the cast watcher's own drawings: the cast removes it when it comes.
-- Nothing is drawn if that mob cast it since the call, or within `every` s before
-- (the usual prediction already covers its next one). While the mob can't be found,
-- or still shows friendly (Razorgore is let go by his controller at that very moment,
-- and his faction may change a moment after the emote), it is tried again every
-- EXPECT_RETRY s. A second call while one is running is ignored (phase 3 seen from the
-- 20th egg, then from the emote). /bwareasdebug shows what happened.
local EXPECT_RETRY = 0.25

local function tryExpected(spell)
	local self = BigWigsAreas
	local e = expected[spell]
	local info = castSpells[spell]
	if not e or e.done or not info then return end
	local left = e.asked + e.untilT - GetTime()
	if left <= 0.2 then
		e.done = true
		e.state = "gave up (" .. e.state .. ")"
		return
	end
	local guid = resolveTarget(e.who)
	if type(guid) ~= "string" or string.sub(guid, 1, 2) ~= "0x" then
		e.state = "waiting: " .. tostring(e.who) .. " not found"
	elseif friendlyMob(guid) then
		e.state = "waiting: " .. tostring(e.who) .. " still friendly"
	else
		e.done = true
		local key = "cast" .. spell .. guid
		local last = instantDrawn[key]
		if last and (last >= e.asked or e.asked - last < info.every) then
			e.state = string.format("not drawn: cast %.1f s after the call", last - e.asked)
			return
		end
		local id = self:Draw(self, key, guid, info.spec, left)
		e.state = string.format("drawn on %s for %.1f s%s", guid, left, id and "" or " (waiting to spawn)")
		return
	end
	self:ScheduleEvent("BigWigsAreaExpect" .. spell, tryExpected, EXPECT_RETRY, spell)
end

function BigWigsAreas:ExpectCast(spell, who, from, untilT)
	local info = castSpells[spell]
	if not info or not info.every or not who or not untilT then return end
	if not (self.db and self.db.profile.casts) or not castZones[GetRealZoneText()] then return end
	local now = GetTime()
	local e = expected[spell]
	if e and now - e.asked < e.untilT then return end
	expected[spell] = { who = who, untilT = untilT, asked = now, state = "scheduled" }
	self:ScheduleEvent("BigWigsAreaExpect" .. spell, tryExpected, from or 0, spell)
end

local castWatcher = CreateFrame("Frame")
if SUPERWOW_VERSION or SetAutoloot then
	castWatcher:RegisterEvent("UNIT_CASTEVENT")
	castWatcher:SetScript("OnEvent", function()
		onCastEvent(arg1, arg2, arg3, arg4, arg5)
	end)
end

-- loading screen (zoning, reload): drop everything. After a reload the DLL has
-- already removed the models; removing an id that no longer exists is harmless.
scanner:RegisterEvent("PLAYER_ENTERING_WORLD")
scanner:SetScript("OnEvent", function()
	forgetSnapshot()
	scanZone = nil
	if BigWigsAreas.db then
		BigWigsAreas:RemoveAll()
	end
end)

------------------------------
--      Test                --
------------------------------

function BigWigsAreas:Test()
	if not hasDll() then
		BigWigs:Print(L["The DucielPerf DLL (with its models module) is not loaded: nothing will be drawn."])
		return
	end
	self:Draw(self, "test", "player", { shape = "circle", radius = 10, r = 1, g = 0.5, b = 0 }, 5)
end
