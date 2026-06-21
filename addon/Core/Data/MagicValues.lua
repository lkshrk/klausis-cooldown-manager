local MagicValues = KCDM.Module("MagicValues")

MagicValues.SPEC_ABBREVIATIONS = {
    ["Blood"] = "Blood",
    ["Frost"] = "Frost",
    ["Unholy"] = "Unholy",
    ["Havoc"] = "Havoc",
    ["Vengeance"] = "Veng",
    ["Balance"] = "Balance",
    ["Feral"] = "Feral",
    ["Guardian"] = "Guard",
    ["Restoration"] = "Resto",
    ["Devastation"] = "Devas",
    ["Preservation"] = "Pres",
    ["Augmentation"] = "Aug",
    ["Beast Mastery"] = "BM",
    ["Marksmanship"] = "MM",
    ["Survival"] = "Surv",
    ["Arcane"] = "Arcane",
    ["Fire"] = "Fire",
    ["Brewmaster"] = "Brew",
    ["Mistweaver"] = "Mist",
    ["Windwalker"] = "WW",
    ["Holy"] = "Holy",
    ["Protection"] = "Prot",
    ["Retribution"] = "Ret",
    ["Discipline"] = "Disc",
    ["Shadow"] = "Shadow",
    ["Assassination"] = "Sin",
    ["Outlaw"] = "Outlaw",
    ["Subtlety"] = "Sub",
    ["Elemental"] = "Ele",
    ["Enhancement"] = "Enh",
    ["Affliction"] = "Aff",
    ["Demonology"] = "Demo",
    ["Destruction"] = "Destro",
    ["Arms"] = "Arms",
    ["Fury"] = "Fury",
}

function MagicValues.GetSpecAbbreviation(specName)
    if type(specName) ~= "string" then
        return "Spec"
    end
    return MagicValues.SPEC_ABBREVIATIONS[specName] or specName
end

MagicValues.CAST_COUNT_SPELLS = {
    [196277] = true, -- Implosion (Demo Lock)
    [386256] = true, -- Tormented Souls (Destro Lock)
    [322101] = true, -- Expel Harm (Monk)
    [399491] = true, -- Sheilun's Gift (MW Monk)
    [5176] = true, -- Wrath (Balance Druid)
    [197628] = true, -- Starfire (Balance Druid)
}

-- Cooldown Manager Viewer frame names for aura scanning
MagicValues.CDM_VIEWERS = {
    "BuffIconCooldownViewer",
    "BuffBarCooldownViewer",
    "CooldownIconCooldownViewer",
    "CooldownBarCooldownViewer",
    "EssentialCooldownViewer",
    "UtilityCooldownViewer",
}

-- Special resource detection spell IDs
MagicValues.SOUL_FRAGMENTS = 203981

-- Specialization IDs for resource detection
MagicValues.SPEC = {
    ARCANE = 62,
    WINDWALKER = 269,
    BREWMASTER = 268,
    VENGEANCE = 581,
    ENHANCEMENT = 263,
}

-- Spells that get overridden/transformed by Spec Spells and should be hidden
MagicValues.HIDE_FOR_OVERRIDE = {
    [686] = true,
}

-- Spells that should remain visible even when temporarily overridden
MagicValues.SHOW_ON_OVERRIDE = {
    [116] = true,
}


-- Known cast→aura spell ID pairs where the debuff/buff spell ID differs from the cast spell ID.
-- Pre-seeded into AuraMapping on login so first-cast discovery is not required.
-- Source: WoW community (DRList-1.0, Details-Framework, wardz/DRList-1.0).
MagicValues.KNOWN_AURA_MAPPINGS = {
    -- Warlock
    [5782]   = 118699, -- Fear → Frightened
    -- Warrior
    [107570] = 132169, -- Storm Bolt → Storm Bolt stun
    [46968]  = 132168, -- Shockwave → Shockwave stun
    -- Priest
    [88625]  = 200196, -- Holy Word: Chastise → Chastised (incap)
    -- Demon Hunter
    [205630] = 208618, -- Illidan's Grasp → stun
    [207684] = 207685, -- Sigil of Misery → disorient
    [202137] = 204490, -- Sigil of Silence → silence
    -- Hunter
    [187650] = 3355,   -- Freezing Trap → incap
    [109248] = 117526, -- Binding Shot → stun
    [19577]  = 24394,  -- Intimidation → stun
    [162488] = 162480, -- Steel Trap → root
    -- Shaman
    [192058] = 118905, -- Capacitor Totem → Static Charge stun
    -- Druid
    [1822]   = 163505, -- Rake (from stealth) → stun
    -- Paladin
    [255937] = 255941, -- Wake of Ashes → stun (Demons/Undead)
}

-- Self-buff spells that are maintenance (need constant uptime).
-- CooldownViewer classifies these as selfAura=true, but they should be
-- treated as maintenance like DoTs. Used by DataStore.ClassifyDisplayMode.
MagicValues.MAINTENANCE_SELF_BUFFS = {}

function MagicValues.IsMaintenanceSelfBuff(spellID)
    return spellID and MagicValues.MAINTENANCE_SELF_BUFFS[spellID] == true
end

function MagicValues.IsCastCountSpell(spellID)
    return spellID and MagicValues.CAST_COUNT_SPELLS[spellID] == true
end

function MagicValues.IsCDMViewer(frameName)
    if not frameName then
        return false
    end
    for _, viewer in ipairs(MagicValues.CDM_VIEWERS) do
        if frameName:match(viewer) then
            return true
        end
    end
    return false
end

function MagicValues.HasCooldownOverride(spellID)
    return spellID and MagicValues.HIDE_FOR_OVERRIDE[spellID] == true
end

function MagicValues.ShowOnOverride(spellID)
    return spellID and MagicValues.SHOW_ON_OVERRIDE[spellID] == true
end

KCDM.MagicValues = MagicValues
