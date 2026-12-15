require("Vehicles/VehicleDistributions.lua")

local function applyLootBoxLoot()

    -- pull the vehicle distributions into a local table
    local distributionTable = VehicleDistributions[1]

    VehicleDistributions.UH60 = {
        rolls = 3,
        items ={
            "556Clip", 3,
            "556Carton", 3,
            "AssaultRifle", 7,
            "Pistol", 5,
            "9mmClip", 3,
            "9mmClip", 3,
            "9mmClip", 3,
            "Bullets9mm", 3,
            "Base.WalkieTalkie5", 3,
            "FirstAidKit_Military", 10,
            "CanteenMilitaryFull", 10,
            "FlashLight_AngleHead_Army", 10,
        }
    }

    VehicleDistributions.UH60Medevac = {
        rolls = 3,
        items ={
            "556Clip", 3,
            "556Carton", 3,
            "AssaultRifle", 7,
            "Pistol", 5,
            "9mmClip", 3,
            "9mmClip", 3,
            "9mmClip", 3,
            "Bullets9mm", 3,
            "Base.WalkieTalkie5", 3,
            "FirstAidKit_Military", 10,
            "CanteenMilitaryFull", 10,
        }
    }

    VehicleDistributions.FEMASupplyDrop = {
        rolls = 50,
        items ={
            "EHE.EmergencySupplyBox", 10,
        }
    }

    VehicleDistributions.AirliftSupplyDrop = {
        rolls = 50,
        items ={
            "EHE.AirliftSupplyBox", 10,
        }
    }

    VehicleDistributions.SurvivorSupplyDrop = {
        rolls = 50,
        items ={
            "EHE.SurvivorSupplyBox", 10,
        }
    }

    -- UH-60A tables
    VehicleDistributions.UH60Cargo = { TruckBedOpen = VehicleDistributions.UH60; }
    VehicleDistributions.UH60MedevacCargo = { TruckBedOpen =  VehicleDistributions.UH60Medevac; }

    --Supply Drop
    VehicleDistributions.FEMASupplyDrop = { TruckBed = VehicleDistributions.FEMASupplyDrop; }
    VehicleDistributions.SurvivorSupplyDrop = { TruckBed = VehicleDistributions.SurvivorSupplyDrop; }
    VehicleDistributions.AirliftSupplyDrop = { TruckBed = VehicleDistributions.AirliftSupplyDrop; }

    --Distribution
    distributionTable["UH60GreenFuselage"] = { Normal = VehicleDistributions.UH60Cargo; }
    distributionTable["UH60DesertFuselage"] = { Normal = VehicleDistributions.UH60Cargo; }
    distributionTable["UH60MedevacFuselage"] = { Normal = VehicleDistributions.UH60MedevacCargo; }
    distributionTable["UH60Green"] = { Normal = VehicleDistributions.UH60Cargo; }
    distributionTable["UH60Desert"] = { Normal = VehicleDistributions.UH60Cargo; }
    distributionTable["UH60Medevac"] = { Normal = VehicleDistributions.UH60MedevacCargo; }

    -- Supply Drops
    distributionTable["FEMASupplyDrop"] = { Normal = VehicleDistributions.FEMASupplyDrop; }
    distributionTable["SurvivorSupplyDrop"] = { Normal = VehicleDistributions.SurvivorSupplyDrop; }
    distributionTable["AirliftSupplyDrop"] = { Normal = VehicleDistributions.AirliftSupplyDrop; }

end

Events.OnPostDistributionMerge.Add(applyLootBoxLoot)