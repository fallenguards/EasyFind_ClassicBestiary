-- Creature abilities as search rows: an ability's name finds it, a click
-- lists the creatures that use it, and a click on one of those finds the
-- creature in EasyFind. Read through the Bestiary's API, nothing copied.
local _, ns = ...
local API = EasyFind and EasyFind.API
if not (ns.KEY and API and API.RegisterSearchProvider and API.ShowRows and API.ShowScope and API.CreatureName) then return end

local L = ns.L
local KEY = "casts"   -- "abilities" is EasyFind's own scope: the player's
local LAST_NPC_ID = 300000   -- past the newest creature id of these clients
local STRIDE = 128           -- ids looked at between two time checks

local sformat, slower, tsort = string.format, string.lower, table.sort
local SpellName = C_Spell and C_Spell.GetSpellName or (GetSpellInfo and function(id) return (GetSpellInfo(id)) end)
local SpellIcon = C_Spell and C_Spell.GetSpellTexture or GetSpellTexture

-- One row per ability name, its ranks together: abilitySpell, casters (ids).
local rows
local function AbilityRows()
    if rows then return rows end
    local CB = _G.ClassicBestiary
    if not (ns.ready and CB and CB.IterateAbilities) then return {} end
    local byName, out = {}, {}
    local HasCreature, Checkpoint = API.HasCreature, API.SliceCheckpoint
    for npcID = 1, LAST_NPC_ID do
        if npcID % STRIDE == 0 and Checkpoint then Checkpoint() end
        if HasCreature(npcID) then
            for spellID in CB.IterateAbilities(npcID) do
                local name = SpellName(spellID)
                if name and name ~= "" then
                    local row = byName[name]
                    if not row then
                        row = { name = name, nameLower = slower(name), icon = SpellIcon and SpellIcon(spellID),
                                abilitySpell = spellID, casters = {}, noPin = true, keywords = { "ability", "bestiary" } }
                        byName[name], out[#out + 1] = row, row
                    end
                    local casters = row.casters
                    if casters[#casters] ~= npcID then casters[#casters + 1] = npcID end
                end
            end
        end
    end
    for i = 1, #out do
        local n = #out[i].casters
        out[i].searchCommandDesc = n == 1 and L["CASTER_ONE"] or sformat(L["CASTERS_FMT"], n)
    end
    tsort(out, function(a, b) return a.nameLower < b.nameLower end)
    rows = out
    return out
end

-- An ability's creatures, one row a name: many share one.
local function CasterRows(casters)
    local out, seen = {}, {}
    for i = 1, #casters do
        local name = API.CreatureName(casters[i])
        if name and not seen[name] then
            seen[name] = true
            out[#out + 1] = { name = name, npcID = casters[i], casterName = name, noPin = true, noLearn = true }
        end
    end
    tsort(out, function(a, b) return a.name < b.name end)
    return out
end

local function Select(row)
    if row.casterName then return API.ShowScope("map", row.casterName) end
    if row.casters then API.ShowRows(KEY, row.name, CasterRows(row.casters)) end
end

local function Tooltip(row, tooltip)
    if not row.abilitySpell then return false end
    tooltip:SetSpellByID(row.abilitySpell)
    return true
end

local function Hint(row)
    return row.casterName and L["HINT_FIND"] or L["HINT_CASTERS"]
end

API.RegisterSearchProvider({
    key = KEY, extension = ns.KEY, label = L["ABILITIES"], category = "Creature Ability",
    words = { "casts", "casters", "bestiary" }, aliases = { "casts", "bestiary" }, lowResults = true, catalog = true,
    rows = AbilityRows, select = Select, tooltip = Tooltip, hint = Hint,
})
