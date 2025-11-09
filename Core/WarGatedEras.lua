-- ============================================================
-- War-Gated Eras: Main Game Logic
-- ============================================================
-- This mod gates era progression through witnessing warfare
-- Each era requires specific military experiences to unlock
-- ============================================================

print("War-Gated Eras: Initializing...")

-- ============================================================
-- GLOBAL STATE TABLES
-- ============================================================
-- Store witnessed events per civilization
-- These tables persist through save/load

local witnessedWar = {}                -- Ancient->Classical: any warfare
local witnessedCourthouse = {}         -- Classical->Medieval: courthouse construction
local witnessedReligiousWar = {}       -- Medieval->Renaissance: religious conflict
local witnessedNavalWar = {}           -- Renaissance->Industrial: naval combat
local witnessedOceanicWar = {}         -- Renaissance->Industrial: trans-oceanic warfare
local witnessedIndustrialWar = {}      -- Industrial->Modern: industrial era warfare
local witnessedArmoredOrAirCombat = {} -- Modern->Atomic: air/armored warfare
local witnessedNuke = false            -- Atomic->Information: nuclear weapons (global)

-- Gate technology IDs (cached for performance)
local gateClassical = nil
local gateMedieval = nil
local gateRenaissance = nil
local gateIndustrial = nil
local gateModern = nil
local gateAtomic = nil
local gateInformation = nil

-- ============================================================
-- INITIALIZATION
-- ============================================================

function InitializeGateTechs()
    -- Cache gate technology IDs
    gateClassical = GameInfo.Technologies["TECH_GATE_CLASSICAL"]
    gateMedieval = GameInfo.Technologies["TECH_GATE_MEDIEVAL"]
    gateRenaissance = GameInfo.Technologies["TECH_GATE_RENAISSANCE"]
    gateIndustrial = GameInfo.Technologies["TECH_GATE_INDUSTRIAL"]
    gateModern = GameInfo.Technologies["TECH_GATE_MODERN"]
    gateAtomic = GameInfo.Technologies["TECH_GATE_ATOMIC"]
    gateInformation = GameInfo.Technologies["TECH_GATE_INFORMATION"]

    if not gateClassical then
        print("ERROR: War-Gated Eras gate technologies not found!")
        return false
    end

    print("War-Gated Eras: Gate technologies loaded successfully")
    return true
end

function InitializePlayerStates()
    -- Initialize state tables for all civilizations
    for playerID = 0, GameDefines.MAX_MAJOR_CIVS - 1 do
        local player = Players[playerID]
        if player and player:IsAlive() then
            witnessedWar[playerID] = witnessedWar[playerID] or false
            witnessedCourthouse[playerID] = witnessedCourthouse[playerID] or false
            witnessedReligiousWar[playerID] = witnessedReligiousWar[playerID] or false
            witnessedNavalWar[playerID] = witnessedNavalWar[playerID] or false
            witnessedOceanicWar[playerID] = witnessedOceanicWar[playerID] or false
            witnessedIndustrialWar[playerID] = witnessedIndustrialWar[playerID] or false
            witnessedArmoredOrAirCombat[playerID] = witnessedArmoredOrAirCombat[playerID] or false
        end
    end
    print("War-Gated Eras: Player states initialized")
end

-- ============================================================
-- HELPER FUNCTIONS: UNIT TYPE DETECTION
-- ============================================================

function IsUnitNaval(unit)
    if not unit then return false end

    local combatType = unit:GetUnitCombatType()
    local navalRanged = GameInfoTypes["UNITCOMBAT_NAVALRANGED"]
    local navalMelee = GameInfoTypes["UNITCOMBAT_NAVALMELEE"]

    return combatType == navalRanged or combatType == navalMelee
end

function IsUnitArmoredOrAir(unit)
    if not unit then return false end

    local combatType = unit:GetUnitCombatType()
    local armor = GameInfoTypes["UNITCOMBAT_ARMOR"]
    local fighter = GameInfoTypes["UNITCOMBAT_FIGHTER"]
    local bomber = GameInfoTypes["UNITCOMBAT_BOMBER"]
    local helicopter = GameInfoTypes["UNITCOMBAT_HELICOPTER"]

    return combatType == armor or combatType == fighter or combatType == bomber or combatType == helicopter
end

function GetUnitEra(unit)
    if not unit then return nil end
    local unitInfo = GameInfo.Units[unit:GetUnitType()]
    if not unitInfo then return nil end

    local prereqTech = unitInfo.PrereqTech
    if not prereqTech then return "ERA_ANCIENT" end

    local techInfo = GameInfo.Technologies[prereqTech]
    if not techInfo then return "ERA_ANCIENT" end

    return techInfo.Era
end

-- ============================================================
-- HELPER FUNCTIONS: GEOGRAPHICAL
-- ============================================================

function IsCrossOceanic(plot1, plot2)
    if not plot1 or not plot2 then return false end

    -- GetArea() returns the area ID directly (not an Area object)
    local areaID1 = plot1:GetArea()
    local areaID2 = plot2:GetArea()

    if not areaID1 or not areaID2 then return false end

    return areaID1 ~= areaID2 and areaID1 >= 0 and areaID2 >= 0
end

function CanUnitCrossOcean(unit)
    if not unit then return false end

    -- Check if unit has ocean impassability promotion
    local oceanImpassable = GameInfo.UnitPromotions["PROMOTION_OCEAN_IMPASSABLE"]
    if oceanImpassable then
        -- If unit has this promotion, it CANNOT cross oceans
        if unit:IsHasPromotion(oceanImpassable.ID) then
            return false
        end
    end

    -- Naval units without ocean impassability can cross oceans
    local unitInfo = GameInfo.Units[unit:GetUnitType()]
    if unitInfo and unitInfo.Domain == "DOMAIN_SEA" then
        return true
    end

    return false
end

-- ============================================================
-- HELPER FUNCTIONS: RELIGION
-- ============================================================

function GetCivReligion(playerID)
    local player = Players[playerID]
    if not player then return nil end

    -- Get capital city
    local capital = player:GetCapitalCity()
    if not capital then return nil end

    -- Get majority religion in capital
    return capital:GetReligiousMajority()
end

function IsReligiousWar(attackerID, defenderID)
    -- Check if attacker and defender have different religions
    local attackerReligion = GetCivReligion(attackerID)
    local defenderReligion = GetCivReligion(defenderID)

    -- Must have different religions and both must have a religion
    if attackerReligion and defenderReligion and attackerReligion > 0 and defenderReligion > 0 then
        return attackerReligion ~= defenderReligion
    end

    return false
end

-- ============================================================
-- HELPER FUNCTIONS: DIPLOMACY
-- ============================================================

function GetCivsAtWarWith(playerID)
    local civs = {}
    local player = Players[playerID]
    if not player then return civs end

    local team = Teams[player:GetTeam()]
    if not team then return civs end

    for otherPlayerID = 0, GameDefines.MAX_MAJOR_CIVS - 1 do
        local otherPlayer = Players[otherPlayerID]
        if otherPlayer and otherPlayer:IsAlive() and otherPlayerID ~= playerID then
            local otherTeam = Teams[otherPlayer:GetTeam()]
            if otherTeam and team:IsAtWar(otherPlayer:GetTeam()) then
                table.insert(civs, otherPlayerID)
            end
        end
    end

    return civs
end

function HasMetCiv(playerID, otherPlayerID)
    local player = Players[playerID]
    local otherPlayer = Players[otherPlayerID]
    if not player or not otherPlayer then return false end

    local team = Teams[player:GetTeam()]
    local otherTeam = Teams[otherPlayer:GetTeam()]
    if not team or not otherTeam then return false end

    return team:IsHasMet(otherPlayer:GetTeam())
end

function GetCivsWhoKnowAboutWar(attackerID, defenderID)
    -- Returns list of all civs who know about this war
    local knownCivs = {}

    for playerID = 0, GameDefines.MAX_MAJOR_CIVS - 1 do
        local player = Players[playerID]
        if player and player:IsAlive() then
            -- Civ knows about war if they've met either participant
            if playerID == attackerID or playerID == defenderID or
               HasMetCiv(playerID, attackerID) or HasMetCiv(playerID, defenderID) then
                table.insert(knownCivs, playerID)
            end
        end
    end

    return knownCivs
end

-- ============================================================
-- WITNESSING SYSTEM
-- ============================================================

function MarkWarWitnessed(playerID)
    if not witnessedWar[playerID] then
        witnessedWar[playerID] = true
        print(string.format("War-Gated Eras: Player %d witnessed warfare", playerID))
    end
end

function MarkIndustrialWarWitnessed(playerID)
    if not witnessedIndustrialWar[playerID] then
        witnessedIndustrialWar[playerID] = true
        print(string.format("War-Gated Eras: Player %d witnessed industrial warfare", playerID))
    end
end

function MarkReligiousWarWitnessed(playerID)
    if not witnessedReligiousWar[playerID] then
        witnessedReligiousWar[playerID] = true
        print(string.format("War-Gated Eras: Player %d witnessed religious warfare", playerID))
    end
end

function MarkNavalWarWitnessed(playerID)
    if not witnessedNavalWar[playerID] then
        witnessedNavalWar[playerID] = true
        print(string.format("War-Gated Eras: Player %d witnessed naval warfare", playerID))
    end
end

function MarkOceanicWarWitnessed(playerID)
    if not witnessedOceanicWar[playerID] then
        witnessedOceanicWar[playerID] = true
        print(string.format("War-Gated Eras: Player %d witnessed oceanic warfare", playerID))
    end
end

function MarkArmoredOrAirCombatWitnessed(playerID)
    if not witnessedArmoredOrAirCombat[playerID] then
        witnessedArmoredOrAirCombat[playerID] = true
        print(string.format("War-Gated Eras: Player %d witnessed armored/air combat", playerID))
    end
end

function MarkNukeWitnessed()
    if not witnessedNuke then
        witnessedNuke = true
        print("War-Gated Eras: NUCLEAR WEAPON DETONATED - All civs can now progress to Information Era")
    end
end

-- ============================================================
-- WITNESSING PROPAGATION
-- ============================================================

function PropagateWitnessing(civ1ID, civ2ID)
    -- When two civs meet, share their witnessed events
    print(string.format("War-Gated Eras: Propagating witnessing between players %d and %d", civ1ID, civ2ID))

    -- Share war experiences
    if witnessedWar[civ1ID] or witnessedWar[civ2ID] then
        witnessedWar[civ1ID] = true
        witnessedWar[civ2ID] = true
    end

    if witnessedIndustrialWar[civ1ID] or witnessedIndustrialWar[civ2ID] then
        witnessedIndustrialWar[civ1ID] = true
        witnessedIndustrialWar[civ2ID] = true
    end

    if witnessedReligiousWar[civ1ID] or witnessedReligiousWar[civ2ID] then
        witnessedReligiousWar[civ1ID] = true
        witnessedReligiousWar[civ2ID] = true
    end

    if witnessedNavalWar[civ1ID] or witnessedNavalWar[civ2ID] then
        witnessedNavalWar[civ1ID] = true
        witnessedNavalWar[civ2ID] = true
    end

    if witnessedOceanicWar[civ1ID] or witnessedOceanicWar[civ2ID] then
        witnessedOceanicWar[civ1ID] = true
        witnessedOceanicWar[civ2ID] = true
    end

    if witnessedArmoredOrAirCombat[civ1ID] or witnessedArmoredOrAirCombat[civ2ID] then
        witnessedArmoredOrAirCombat[civ1ID] = true
        witnessedArmoredOrAirCombat[civ2ID] = true
    end
end

-- ============================================================
-- ERA LEAP MECHANIC
-- ============================================================

function HandleEraLeap(behindCivID, aheadCivID)
    -- When a behind civ meets an advanced civ, unlock intermediate gates
    local behindPlayer = Players[behindCivID]
    local aheadPlayer = Players[aheadCivID]

    if not behindPlayer or not aheadPlayer then return end

    local behindTeam = Teams[behindPlayer:GetTeam()]
    local aheadTeam = Teams[aheadPlayer:GetTeam()]

    if not behindTeam or not aheadTeam then return end

    -- Compare eras by checking which gate techs each has
    local eraGap = 0

    -- Count how many gates ahead the advanced civ is
    local gatesToCheck = {
        {gateClassical, "Classical"},
        {gateMedieval, "Medieval"},
        {gateRenaissance, "Renaissance"},
        {gateIndustrial, "Industrial"},
        {gateModern, "Modern"},
        {gateAtomic, "Atomic"},
        {gateInformation, "Information"}
    }

    for i, gateData in ipairs(gatesToCheck) do
        local gate = gateData[1]
        local gateName = gateData[2]

        if gate then
            local behindHas = behindTeam:IsHasTech(gate.ID)
            local aheadHas = aheadTeam:IsHasTech(gate.ID)

            -- If ahead civ has a gate that behind civ doesn't, unlock it for behind civ
            if aheadHas and not behindHas then
                print(string.format("War-Gated Eras: ERA LEAP - Unlocking %s gate for player %d", gateName, behindCivID))
                behindTeam:SetHasTech(gate.ID, true)
                eraGap = eraGap + 1
            end
        end
    end

    if eraGap > 0 then
        print(string.format("War-Gated Eras: Player %d leaped %d eras by meeting player %d", behindCivID, eraGap, aheadCivID))
    end
end

-- ============================================================
-- GATE UNLOCK LOGIC
-- ============================================================

function CheckAndUnlockNextGate(playerID)
    -- This function only unlocks ONE gate per call to prevent chain unlocking
    -- It checks gates in sequential order and returns immediately after unlocking
    local player = Players[playerID]
    if not player or not player:IsAlive() then return end

    local team = Teams[player:GetTeam()]
    if not team then return end

    -- Ancient -> Classical: Witnessed any warfare
    if gateClassical and not team:IsHasTech(gateClassical.ID) then
        if witnessedWar[playerID] then
            print(string.format("War-Gated Eras: Unlocking Classical gate for player %d", playerID))
            team:SetHasTech(gateClassical.ID, true)
            return -- Exit immediately after unlocking
        end
        -- Condition not met - cannot proceed to next gate
        return
    end

    -- Classical -> Medieval: Built courthouse
    if gateMedieval and not team:IsHasTech(gateMedieval.ID) then
        if witnessedCourthouse[playerID] then
            print(string.format("War-Gated Eras: Unlocking Medieval gate for player %d", playerID))
            team:SetHasTech(gateMedieval.ID, true)
            return -- Exit immediately (Renaissance won't check!)
        end
        -- Condition not met - cannot proceed to next gate
        return
    end

    -- Medieval -> Renaissance: Witnessed religious warfare
    if gateRenaissance and not team:IsHasTech(gateRenaissance.ID) then
        -- Player has Medieval gate (or we would have returned above), check conditions
        if witnessedReligiousWar[playerID] then
            print(string.format("War-Gated Eras: Unlocking Renaissance gate for player %d", playerID))
            team:SetHasTech(gateRenaissance.ID, true)
            return -- Exit immediately after unlocking
        end
        -- Condition not met - cannot proceed to next gate
        return
    end

    -- Renaissance -> Industrial: Witnessed naval warfare OR oceanic warfare
    if gateIndustrial and not team:IsHasTech(gateIndustrial.ID) then
        if witnessedNavalWar[playerID] or witnessedOceanicWar[playerID] then
            print(string.format("War-Gated Eras: Unlocking Industrial gate for player %d", playerID))
            team:SetHasTech(gateIndustrial.ID, true)
            return -- Exit immediately after unlocking
        end
        -- Condition not met - cannot proceed to next gate
        return
    end

    -- Industrial -> Modern: Witnessed industrial era warfare
    if gateModern and not team:IsHasTech(gateModern.ID) then
        if witnessedIndustrialWar[playerID] then
            print(string.format("War-Gated Eras: Unlocking Modern gate for player %d", playerID))
            team:SetHasTech(gateModern.ID, true)
            return -- Exit immediately after unlocking
        end
        -- Condition not met - cannot proceed to next gate
        return
    end

    -- Modern -> Atomic: Witnessed armored/air combat
    if gateAtomic and not team:IsHasTech(gateAtomic.ID) then
        if witnessedArmoredOrAirCombat[playerID] then
            print(string.format("War-Gated Eras: Unlocking Atomic gate for player %d", playerID))
            team:SetHasTech(gateAtomic.ID, true)
            return -- Exit immediately after unlocking
        end
        -- Condition not met - cannot proceed to next gate
        return
    end

    -- Atomic -> Information: Any civ witnessed nuclear weapon (global condition)
    if gateInformation and not team:IsHasTech(gateInformation.ID) then
        if witnessedNuke then
            print(string.format("War-Gated Eras: Unlocking Information gate for player %d", playerID))
            team:SetHasTech(gateInformation.ID, true)
            return -- Exit immediately after unlocking
        end
        -- Condition not met (final gate)
        return
    end
end

-- ============================================================
-- EVENT HANDLERS
-- ============================================================

function OnWarStateChanged(teamID1, teamID2, isWar)
    -- Get players on each team
    local team1Players = {}
    local team2Players = {}

    for playerID = 0, GameDefines.MAX_MAJOR_CIVS - 1 do
        local player = Players[playerID]
        if player and player:IsAlive() then
            if player:GetTeam() == teamID1 then
                table.insert(team1Players, playerID)
            elseif player:GetTeam() == teamID2 then
                table.insert(team2Players, playerID)
            end
        end
    end

    if isWar then
        -- War declared - unlock Classical gate
        print(string.format("War-Gated Eras: War declared between teams %d and %d", teamID1, teamID2))

        -- Mark warfare witnessed for both sides and all civs who know them
        for _, playerID in ipairs(team1Players) do
            for _, otherPlayerID in ipairs(team2Players) do
                local witnesses = GetCivsWhoKnowAboutWar(playerID, otherPlayerID)

                for _, witnessID in ipairs(witnesses) do
                    MarkWarWitnessed(witnessID)

                    -- Check if this is religious warfare
                    if IsReligiousWar(playerID, otherPlayerID) then
                        MarkReligiousWarWitnessed(witnessID)
                    end
                end
            end
        end

        -- Check for gate unlocks (will only unlock Classical gate, won't chain)
        for playerID = 0, GameDefines.MAX_MAJOR_CIVS - 1 do
            CheckAndUnlockNextGate(playerID)
        end
    else
        -- WAR ENDED (peace treaty) - no action needed
        print(string.format("War-Gated Eras: Peace between teams %d and %d", teamID1, teamID2))
    end
end

function OnCombat(attackingPlayer, attackingUnit, attackingUnitDamage, attackingUnitFinalDamage, attackingUnitMaxHP,
                  defendingPlayer, defendingUnit, defendingUnitDamage, defendingUnitFinalDamage, defendingUnitMaxHP)
    print(string.format("War-Gated Eras: Combat between players %d and %d (attacker unit ID: %s, defender unit ID: %s)",
        attackingPlayer, defendingPlayer, tostring(attackingUnit), tostring(defendingUnit)))

    local attackerPlayer = Players[attackingPlayer]
    local defenderPlayer = Players[defendingPlayer]

    if not attackerPlayer or not defenderPlayer then
        print("War-Gated Eras: Combat - players not found")
        return
    end

    local attackerUnit = attackerPlayer:GetUnitByID(attackingUnit)
    local defenderUnit = defenderPlayer:GetUnitByID(defendingUnit)

    if not attackerUnit or not defenderUnit then
        print(string.format("War-Gated Eras: Combat - units not found (attackerUnit: %s, defenderUnit: %s)",
            tostring(attackerUnit), tostring(defenderUnit)))
        return
    end

    print("War-Gated Eras: Combat detected, checking unit types...")

    -- Get civs who witness this combat
    local witnesses = GetCivsWhoKnowAboutWar(attackingPlayer, defendingPlayer)

    -- Check for naval warfare
    if IsUnitNaval(attackerUnit) or IsUnitNaval(defenderUnit) then
        -- Only count if either unit can cross oceans (ocean-going vessel)
        if CanUnitCrossOcean(attackerUnit) or CanUnitCrossOcean(defenderUnit) then
            for _, witnessID in ipairs(witnesses) do
                MarkNavalWarWitnessed(witnessID)
            end

            -- Check if it's oceanic (cross-continent)
            local attackerPlot = attackerUnit:GetPlot()
            local defenderPlot = defenderUnit:GetPlot()
            if IsCrossOceanic(attackerPlot, defenderPlot) then
                for _, witnessID in ipairs(witnesses) do
                    MarkOceanicWarWitnessed(witnessID)
                end
            end
        else
            print("War-Gated Eras: Naval combat ignored - units cannot cross deep ocean")
        end
    end

    -- Check for armored/air combat (Modern -> Atomic gate)
    if IsUnitArmoredOrAir(attackerUnit) or IsUnitArmoredOrAir(defenderUnit) then
        for _, witnessID in ipairs(witnesses) do
            MarkArmoredOrAirCombatWitnessed(witnessID)
        end
    end

    -- Check for industrial era warfare
    local attackerEra = GetUnitEra(attackerUnit)
    local defenderEra = GetUnitEra(defenderUnit)
    if attackerEra == "ERA_INDUSTRIAL" or defenderEra == "ERA_INDUSTRIAL" then
        for _, witnessID in ipairs(witnesses) do
            MarkIndustrialWarWitnessed(witnessID)
        end
    end

    -- Check for gate unlocks
    for _, witnessID in ipairs(witnesses) do
        CheckAndUnlockNextGate(witnessID)
    end
end

function OnCityCapture(playerID, isCaptured, cityX, cityY, newPlayerID, oldPopulation, isConquest)
    if not isConquest then return end

    print(string.format("War-Gated Eras: City captured - player %d took city from player %d", newPlayerID, playerID))

    -- Get civs who witness this capture
    local witnesses = GetCivsWhoKnowAboutWar(newPlayerID, playerID)

    -- Check if capturing cities across ocean (for Industrial gate)
    local newPlayer = Players[newPlayerID]
    local oldPlayer = Players[playerID]

    if newPlayer and oldPlayer then
        local newCapital = newPlayer:GetCapitalCity()
        local capturedPlot = Map.GetPlot(cityX, cityY)

        if newCapital and capturedPlot then
            local capitalPlot = Map.GetPlot(newCapital:GetX(), newCapital:GetY())
            if IsCrossOceanic(capitalPlot, capturedPlot) then
                for _, witnessID in ipairs(witnesses) do
                    MarkOceanicWarWitnessed(witnessID)
                end
            end
        end
    end

    -- Check for gate unlocks
    for _, witnessID in ipairs(witnesses) do
        CheckAndUnlockNextGate(witnessID)
    end
end

function OnNuclearDetonation(playerID, iX, iY)
    print(string.format("War-Gated Eras: NUCLEAR DETONATION by player %d at (%d, %d)", playerID, iX, iY))

    -- This is a global event - all civs witness
    MarkNukeWitnessed()

    -- Unlock Information gate for ALL civilizations
    for checkPlayerID = 0, GameDefines.MAX_MAJOR_CIVS - 1 do
        CheckAndUnlockNextGate(checkPlayerID)
    end
end

function OnTeamMeet(teamID1, teamID2)
    print(string.format("War-Gated Eras: Teams %d and %d have met", teamID1, teamID2))

    -- Get all players on each team
    local team1Players = {}
    local team2Players = {}

    for playerID = 0, GameDefines.MAX_MAJOR_CIVS - 1 do
        local player = Players[playerID]
        if player and player:IsAlive() then
            if player:GetTeam() == teamID1 then
                table.insert(team1Players, playerID)
            elseif player:GetTeam() == teamID2 then
                table.insert(team2Players, playerID)
            end
        end
    end

    -- Propagate witnessing and check for era leaps between all pairs
    for _, player1ID in ipairs(team1Players) do
        for _, player2ID in ipairs(team2Players) do
            PropagateWitnessing(player1ID, player2ID)
            HandleEraLeap(player1ID, player2ID)
            HandleEraLeap(player2ID, player1ID)
        end
    end

    -- Check for gate unlocks after propagation
    for _, playerID in ipairs(team1Players) do
        CheckAndUnlockNextGate(playerID)
    end
    for _, playerID in ipairs(team2Players) do
        CheckAndUnlockNextGate(playerID)
    end
end

function OnPlayerTurn(playerID)
    -- Check gates every turn to catch any edge cases
    CheckAndUnlockNextGate(playerID)
end

function OnCityConstructed(playerID, cityID, buildingID)
    -- Get the building info
    local buildingInfo = GameInfo.Buildings[buildingID]
    if not buildingInfo then return end

    -- Check if it's a Courthouse
    if buildingInfo.BuildingClass == "BUILDINGCLASS_COURTHOUSE" then
        print(string.format("War-Gated Eras: Player %d built a Courthouse", playerID))

        -- All civs who have met this player witness the courthouse construction
        for checkPlayerID = 0, GameDefines.MAX_MAJOR_CIVS - 1 do
            local checkPlayer = Players[checkPlayerID]
            if checkPlayer and checkPlayer:IsAlive() then
                -- Witness if they ARE the builder OR have met the builder
                if checkPlayerID == playerID or HasMetCiv(checkPlayerID, playerID) then
                    if not witnessedCourthouse[checkPlayerID] then
                        witnessedCourthouse[checkPlayerID] = true
                        print(string.format("War-Gated Eras: Player %d witnessed courthouse construction", checkPlayerID))
                    end
                    -- Check for Medieval gate unlock
                    CheckAndUnlockNextGate(checkPlayerID)
                end
            end
        end
    end
end

-- ============================================================
-- GAME EVENT REGISTRATION
-- ============================================================

function Initialize()
    print("War-Gated Eras: Setting up event handlers...")

    if not InitializeGateTechs() then
        print("ERROR: War-Gated Eras failed to initialize!")
        return
    end

    InitializePlayerStates()

    -- Register event handlers
    Events.WarStateChanged.Add(OnWarStateChanged)
    Events.EndCombatSim.Add(OnCombat)
    GameEvents.CityCaptureComplete.Add(OnCityCapture)
    GameEvents.CityConstructed.Add(OnCityConstructed)
    GameEvents.NuclearDetonation.Add(OnNuclearDetonation)
    GameEvents.TeamMeet.Add(OnTeamMeet)
    GameEvents.PlayerDoTurn.Add(OnPlayerTurn)

    print("War-Gated Eras: Initialization complete!")
end

-- Start the mod
Initialize()

print("War-Gated Eras: Loaded successfully")
