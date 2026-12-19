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

    VehicleDistributions.Bell206PoliceSeat = {
        rolls = 3,
        items ={
            "Vest_BulletPolice", 9,
            "556Clip", 3,
            "556Carton", 3,
            "Pistol", 5,
            "9mmClip", 3,
            "Bullets9mm", 3,
            "HolsterSimple", 3,
            "Base.WalkieTalkie3", 3,
            "AssaultRifle2", 10,
            "Shotgun", 10,
            "Shotgun", 3,
            "FirstAidKit", 3,
            "x2Scope", 0.7,
            "AmmoStraps", 10,
            "AmmoStrap_Bullets", 10,

        }
    }

    VehicleDistributions.Bell206NewsSeat = {
        rolls = 3,
        items ={
            "Pistol", 5,
            "9mmClip", 3,
            "Bullets9mm", 3,
            "FirstAidKit", 5,
            "Shotgun", 5,
            "ShotgunShellsCarton", 7,
            "ShotgunShellsCarton", 7,
            "CameraExpensive", 7,
        }
    }

    VehicleDistributions.Bell206SurvivalistSeat = {
        rolls = 3,
        items ={
            "Pistol", 5,
            "9mmClip", 3,
            "Bullets9mm", 3,
            "HuntingKnife", 3,
            "AmmoStraps", 10,
            "AmmoStrap_Bullets", 10,
            "AssaultRifle2", 7,
            "Shotgun", 7,
            "FirstAidKit", 5,
            "Bag_DuffelBag", 7,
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

    --Bell 206 tables
    VehicleDistributions.Bell206Police = { TruckBedOpen = VehicleDistributions.Bell206PoliceSeat; }
    VehicleDistributions.Bell206News = { TruckBedOpen = VehicleDistributions.Bell206NewsSeat; }
    VehicleDistributions.Bell206Survivalist = { TruckBedOpen = VehicleDistributions.Bell206SurvivalistSeat; }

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
    for v=1, 3 do
        distributionTable["SC_UH1HVariant"..v] = { Normal = VehicleDistributions.UH60Cargo; }
        distributionTable["SC_UH1HVariant"..v.."_Medevac"] = { Normal = VehicleDistributions.UH60MedevacCargo; }
        distributionTable["SC_UH1HVariant"..v.."_TennesseePolice"] = { Normal = VehicleDistributions.Bell206Police; }
    end
    distributionTable["Bell206Fuselage_N3KY"] = { Normal = VehicleDistributions.Bell206Police; }
    distributionTable["Bell206Fuselage_N177TV"] = { Normal = VehicleDistributions.Bell206News; }
    distributionTable["Bell206Fuselage_N720HP"] = { Normal = VehicleDistributions.Bell206Survivalist; }
    distributionTable["Bell206Fuselage_N95SP"] = { Normal = VehicleDistributions.Bell206Survivalist; }
    distributionTable["Bell206Fuselage_N574OA"] = { Normal = VehicleDistributions.Bell206Survivalist; }
    distributionTable["Bell206Fuselage_N120LH"] = { Normal = VehicleDistributions.Bell206Survivalist; }

    -- Supply Drops
    distributionTable["FEMASupplyDrop"] = { Normal = VehicleDistributions.FEMASupplyDrop; }
    distributionTable["SurvivorSupplyDrop"] = { Normal = VehicleDistributions.SurvivorSupplyDrop; }
    distributionTable["AirliftSupplyDrop"] = { Normal = VehicleDistributions.AirliftSupplyDrop; }

end

Events.OnPostDistributionMerge.Add(applyLootBoxLoot)