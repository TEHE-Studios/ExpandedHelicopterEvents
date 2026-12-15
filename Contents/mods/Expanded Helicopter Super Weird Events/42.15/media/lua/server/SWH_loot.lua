require("Vehicles/VehicleDistributions.lua")

-- pull the vehicle distributions into a local table
local distributionTable = VehicleDistributions[1]

VehicleDistributions.UFOSeat = {
    rolls = 6,
    items ={
        "SWH.AlienBlaster", 4,
        "SWH.AlienBlaster", 3,
        "SWH.AlienPowerCells", 10,
        "SWH.AlienPowerCells", 10,
        "SWH.AlienPowerCells", 10,
        "SWH.AlienPowerCells", 10,
        "SWH.AlienPowerCells", 10,
        "SWH.AlienPowerCells", 10,
        "SWH.StrangeNewspaper", 5,
        "SWH.StrangeNewspaper", 5,
        "SWH.StrangeNewspaper", 5,
    }
}

VehicleDistributions.UFOTrunk = {
    rolls = 6,
    items ={
        "SWH.AlienBlaster", 7,
        "SWH.AlienPowerCells", 10,
        "SWH.AlienPowerCells", 10,
        "SWH.AlienPowerCells", 10,
        "SWH.AlienPowerCells", 10,
        "SWH.AlienPowerCells", 10,
        "SWH.AlienPowerCells", 10,
        "SWH.StrangeNewspaper", 5,
        "SWH.StrangeNewspaper", 5,
        "SWH.StrangeNewspaper", 5,
    }
}

VehicleDistributions.UFORedneckSeat = {
    rolls = 6,
    items ={
        "SWH.AlienBlaster", 4,
        "SWH.AlienBlaster", 3,
        "SWH.AlienPowerCells", 10,
        "SWH.AlienPowerCells", 10,
        "SWH.AlienPowerCells", 10,
        "SWH.AlienPowerCells", 10,
        "SWH.AlienPowerCells", 10,
        "SWH.AlienPowerCells", 10,
    }
}

VehicleDistributions.UFORedneckTrunk = {
    rolls = 10,
    items ={
        "BeerCan", 10,
        "BeerCan", 10,
        "BeerCan", 10,
        "BeerCan", 10,
        "BeerCan", 10,
        "BeerCan", 10,
        "BeerCan", 10,
        "BeerCan", 10,
        "BeerCan", 10,
        "BeerCan", 10,
        "BeerCan", 10,
        "BeerCan", 10,
        "BeerCan", 10,
        "BeerCan", 10,
        "BeerCan", 10,
        "BeerCan", 10,
        "BeerCan", 10,
        "BeerCan", 10,
        "BeerCan", 10,
        "BeerCan", 10,
        "BeerCan", 10,
        "BeerCan", 10,
        "BeerCan", 10,
        "BeerCan", 10,
        "BeerCan", 10,
        "BeerCan", 10,
        "BeerCan", 10,
        "BeerCan", 10,
    }
}

VehicleDistributions.TISTrunk = {
    rolls = 6,
    items ={
        "SWH.SWH_IceCreamBox", 10,
        "SWH.SWH_IceCreamBox", 10,
        "SWH.SWH_IceCreamBox", 10,
        "SWH.SWH_IceCreamBox", 10,
        "SWH.SWH_IceCreamBox", 10,
    }
}

VehicleDistributions.SpiffoBurger = {
    rolls = 18,
    items ={
        "SWH.SWH_SpiffoBox", 25,
    }
}

VehicleDistributions.MCSupplyDrop = {
    rolls = 64,
    items ={
        "Base.Dirtbag", 1000,
        "EHE.SurvivorSupplyBox", 1,
        "EHE.SurvivorSupplyBox", 2,
        "EHE.SurvivorSupplyBox", 1,
        "EHE.SurvivorSupplyBox", 1,
        "EHE.SurvivorSupplyBox", 1,
        "EHE.SurvivorSupplyBox", 1,
        "EHE.SurvivorSupplyBox", 1,
    }
}

VehicleDistributions.UFO = {
	
	SeatFrontLeft = VehicleDistributions.UFOSeat;
	SeatFrontRight =  VehicleDistributions.UFOSeat;
    TruckBed = VehicleDistributions.UFOTrunk;
}


VehicleDistributions.UFORedneck = {
	
	SeatFrontLeft = VehicleDistributions.UFORedneckSeat;
	SeatFrontRight =  VehicleDistributions.UFORedneckSeat;
    TruckBed = VehicleDistributions.UFORedneckTrunk;
}

VehicleDistributions.IceCreamTrunk = {
	
	SeatFrontLeft = VehicleDistributions.TISTrunk;
	SeatFrontRight =  VehicleDistributions.TISTrunk;
    TruckBed = VehicleDistributions.TISTrunk;
}

--Supply Drop
VehicleDistributions.SpiffoBurger = {

    TruckBed = VehicleDistributions.SpiffoBurger;
}

VehicleDistributions.MCSupplyDrop = {

    TruckBed = VehicleDistributions.MCSupplyDrop;
}

--Distribution

distributionTable["UFO"] = { Normal = VehicleDistributions.UFO; }
distributionTable["UFORedneck"] = { Normal = VehicleDistributions.UFORedneck; }
distributionTable["TISIceCreamTruck"] = { Normal = VehicleDistributions.IceCreamTrunk; }

-- Spiffo Supply Drop

distributionTable["SpiffoBurger"] = { Normal = VehicleDistributions.SpiffoBurger; }

distributionTable["MCSupplyDrop"] = { Normal = VehicleDistributions.MCSupplyDrop; }