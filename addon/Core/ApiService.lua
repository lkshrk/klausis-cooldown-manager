local ApiService = KCDM.Module("ApiService")

function ApiService.GetSpellCooldown(spellID) return KCDM.Spell.GetCooldown(spellID) end
function ApiService.GetSpellCharges(spellID) return KCDM.Spell.GetCharges(spellID) end
function ApiService.GetSpellInfo(spellID) return KCDM.Spell.GetInfo(spellID) end
function ApiService.GetSpellName(spellID) return KCDM.Spell.GetName(spellID) end
function ApiService.GetSpellTexture(spellID) return KCDM.Spell.GetTexture(spellID) end
function ApiService.GetOriginalSpellTexture(spellID) return KCDM.Spell.GetOriginalSpellTexture(spellID) end
function ApiService.RequestLoadSpellData(spellID) return KCDM.Spell.RequestLoadSpellData(spellID) end
function ApiService.IsSpellInRange(spellID, targetUnit) return KCDM.Spell.IsInRange(spellID, targetUnit) end
function ApiService.IsSpellUsable(spellID) return KCDM.Spell.IsUsable(spellID) end
function ApiService.GetSpellAutoCast(spellID) return KCDM.Spell.GetAutoCast(spellID) end
function ApiService.GetSpellIDForSpellIdentifier(input) return KCDM.Spell.GetIDForSpellIdentifier(input) end
function ApiService.IsSpellKnown(spellID, bank) return KCDM.Spell.IsKnown(spellID, bank) end
function ApiService.FindBaseSpellByID(spellID) return KCDM.Spell.FindBaseSpellByID(spellID) end
function ApiService.FindSpellOverrideByID(spellID) return KCDM.Spell.FindOverrideByID(spellID) end
function ApiService.GetOverrideSpell(spellID) return KCDM.Spell.GetOverrideSpell(spellID) end

function ApiService.GetItemCooldown(itemID) return KCDM.Item.GetCooldown(itemID) end
function ApiService.GetItemInfo(itemID) return KCDM.Item.GetInfo(itemID) end
function ApiService.GetItemIconByID(itemID) return KCDM.Item.GetIconByID(itemID) end
function ApiService.GetItemNameByID(itemID) return KCDM.Item.GetNameByID(itemID) end
function ApiService.GetItemSpell(itemID) return KCDM.Item.GetSpell(itemID) end
function ApiService.GetItemMaxStack(itemID) return KCDM.Item.GetMaxStack(itemID) end
function ApiService.IsItemStackable(itemID) return KCDM.Item.IsStackable(itemID) end
function ApiService.ItemUsesChargesCount(itemID) return KCDM.Item.UsesChargesCount(itemID) end
function ApiService.ShouldShowItemDisplayCount(itemID, count) return KCDM.Item.ShouldShowDisplayCount(itemID, count) end
function ApiService.RequestLoadItemDataByID(itemID) return KCDM.Item.RequestLoadItemDataByID(itemID) end
function ApiService.IsItemUsable(itemID) return KCDM.Item.IsUsable(itemID) end
function ApiService.GetItemCount(itemID) return KCDM.Item.GetCount(itemID) end

function ApiService.ResolveSpellBookSpellID(api, info) return KCDM.Spellbook.ResolveSpellBookSpellID(api, info) end
function ApiService.GetNumSpellBookSkillLines() return KCDM.Spellbook.GetNumSkillLines() end
function ApiService.GetSpellBookSkillLineInfo(index) return KCDM.Spellbook.GetSkillLineInfo(index) end
function ApiService.GetSpellBookItemInfo(index, bank) return KCDM.Spellbook.GetItemInfo(index, bank) end
function ApiService.HasPetSpells() return KCDM.Spellbook.HasPetSpells() end
function ApiService.GetPetSpellBookItemInfo(index) return KCDM.Spellbook.GetPetSpellBookItemInfo(index) end
function ApiService.GetPetSpellAutoCastBySpellID(spellID)
    return KCDM.Spellbook.GetPetSpellAutoCastBySpellID(spellID)
end

function ApiService.GetContainerNumSlots(bagID) return KCDM.Container.GetNumSlots(bagID) end
function ApiService.GetContainerItemInfo(bagID, slotIndex) return KCDM.Container.GetItemInfo(bagID, slotIndex) end
function ApiService.GetInventoryItemID(unit, slotID) return KCDM.Container.GetInventoryItemID(unit, slotID) end
function ApiService.UnitExists(unit)
    local fn = _G.UnitExists
    if type(fn) ~= "function" then return false end
    local ok, exists = pcall(fn, unit or "target")
    if not ok then return false end
    return exists == true
end

KCDM.ApiService = ApiService
