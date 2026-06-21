local M = {}

M.SPELL_ID = {
  FIREBALL = 12345,
  FROSTBOLT = 222,
  BITE = 111,
  DASH = 333,
  PASSIVE = 223,
}

M.ITEM_ID = {
  HEALTHSTONE = 5512,
}

M.COOLDOWN = {
  START_TIME = 10,
  DURATION = 20,
  MOD_RATE = 1.25,
}

M.UI_CONFIG = {
  ICON_SIZE = 36,
  PADDING = 4,
  COLUMNS = 8,
}

function M.make_spell_cooldown(_, start, duration, enabled, mod_rate)
  return {
    startTime = start or M.COOLDOWN.START_TIME,
    duration = duration or M.COOLDOWN.DURATION,
    isEnabled = enabled ~= false,
    modRate = mod_rate or M.COOLDOWN.MOD_RATE,
  }
end

function M.make_spell_charges(current, max_charges, start, duration, mod_rate)
  return {
    currentCharges = current or 1,
    maxCharges = max_charges or 2,
    cooldownStartTime = start or 3,
    cooldownDuration = duration or 4,
    chargeModRate = mod_rate or 1,
  }
end

function M.make_item_cooldown(_, start, duration, enabled, mod_rate)
  return {
    startTime = start or 40,
    duration = duration or 50,
    isEnabled = enabled ~= false,
    modRate = mod_rate or 1,
  }
end

function M.make_spellbook_entry(spell_id, is_passive, action_id)
  return {
    itemType = 1,
    isPassive = is_passive or false,
    spellID = spell_id,
    actionID = action_id,
  }
end

return M
