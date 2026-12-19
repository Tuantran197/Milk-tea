--!strict
-- Dữ liệu người chơi: tiền và các máy đã sở hữu.
--
-- TUẦN 1: chỉ giữ trong bộ nhớ, thoát game là mất.
-- TUẦN 2: thêm lưu/tải DataStore và tự lưu mỗi 60 giây (giữ nguyên các hàm bên dưới).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Machines = require(ReplicatedStorage.Shared.Config.Machines)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)

export type Profile = {
	money: number,
	ownedMachines: { [string]: boolean },
}

local DataService = {}

local profiles: { [Player]: Profile } = {}

local function createLeaderstats(player: Player, profile: Profile)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"

	local money = Instance.new("NumberValue")
	money.Name = "Tiền"
	money.Value = profile.money
	money.Parent = leaderstats

	leaderstats.Parent = player
end

local function updateLeaderstats(player: Player, profile: Profile)
	local leaderstats = player:FindFirstChild("leaderstats")
	local money = leaderstats and leaderstats:FindFirstChild("Tiền")
	if money and money:IsA("NumberValue") then
		money.Value = profile.money
	end
end

local function newProfile(): Profile
	local owned: { [string]: boolean } = {}
	-- Máy miễn phí (giá 0) có sẵn khi vào game
	for _, machine in Machines.List do
		if machine.price == 0 then
			owned[machine.id] = true
		end
	end
	return {
		money = Settings.StartingMoney,
		ownedMachines = owned,
	}
end

-- Gọi khi người chơi vào game (Main.server gọi trước PlotService)
function DataService.loadPlayer(player: Player)
	if profiles[player] then
		return
	end
	local profile = newProfile()
	profiles[player] = profile
	createLeaderstats(player, profile)
end

-- Gọi khi người chơi thoát (tuần 2: lưu DataStore ở đây)
function DataService.unloadPlayer(player: Player)
	profiles[player] = nil
end

function DataService.getProfile(player: Player): Profile?
	return profiles[player]
end

function DataService.getMoney(player: Player): number
	local profile = profiles[player]
	return if profile then profile.money else 0
end

function DataService.addMoney(player: Player, amount: number)
	local profile = profiles[player]
	if not profile or amount ~= amount or amount == math.huge then
		return
	end
	profile.money = math.max(0, profile.money + amount)
	updateLeaderstats(player, profile)
end

function DataService.ownsMachine(player: Player, machineId: string): boolean
	local profile = profiles[player]
	return profile ~= nil and profile.ownedMachines[machineId] == true
end

function DataService.giveMachine(player: Player, machineId: string)
	local profile = profiles[player]
	if profile and Machines.get(machineId) then
		profile.ownedMachines[machineId] = true
	end
end

return DataService
