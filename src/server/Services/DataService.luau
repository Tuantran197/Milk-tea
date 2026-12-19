--!strict
-- Dữ liệu người chơi: tiền, món đã mua, số lần rebirth. Lưu bằng DataStore.
--
-- - Tải khi vào game (thử lại tối đa 3 lần). Tải lỗi thì vẫn cho chơi nhưng KHÔNG lưu,
--   để không ghi đè dữ liệu cũ bằng dữ liệu trống.
-- - Tự lưu mỗi 60 giây, lưu khi thoát và khi server tắt.
-- - Trong Studio cần bật Game Settings > Security > Enable Studio Access to API Services,
--   nếu không sẽ chơi không lưu (có cảnh báo trong Output).

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Purchases = require(ReplicatedStorage.Shared.Config.Purchases)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)

-- Đổi tên store sẽ làm mọi người chơi về 0, chỉ đổi khi thật sự muốn xóa dữ liệu
local STORE_NAME = "PlayerData_v1"
local AUTOSAVE_INTERVAL = 60
local MAX_RETRIES = 3

export type Profile = {
	money: number,
	owned: { [string]: boolean },
	-- Cấp của từng máy đã mua (không có = cấp 1)
	levels: { [string]: number },
	rebirths: number,
	-- Tổng tiền kiếm được từ trước tới nay (không mất khi rebirth), dùng cho bảng xếp hạng
	totalEarned: number,
	-- Thời điểm (os.time) hết hiệu lực "Nhân viên tăng tốc"
	speedBoostUntil: number,
	-- Lần cuối online (os.time), dùng tính thu nhập offline; 0 = người mới
	lastOnline: number,
	-- Mã giao dịch Robux đã xử lý gần đây, để không cộng hai lần
	receipts: { string },
	-- false nếu tải lỗi: không được lưu đè
	canSave: boolean,
	dirty: boolean,
}

type SavedData = {
	v: number,
	money: number,
	owned: { string },
	levels: { [string]: number }?,
	rebirths: number,
	totalEarned: number?,
	speedBoostUntil: number?,
	lastOnline: number?,
	receipts: { string }?,
}

local DataService = {}

local profiles: { [Player]: Profile } = {}
local moneyChangedCallbacks: { (Player, number, number) -> () } = {}

local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[DataService] Không mở được DataStore, chơi không lưu:", result)
	end
end

local function keyFor(player: Player): string
	return "player_" .. player.UserId
end

local function withRetries<T>(action: () -> T): (boolean, T | string)
	local lastError: any = nil
	for attempt = 1, MAX_RETRIES do
		local ok, result = pcall(action)
		if ok then
			return true, result
		end
		lastError = result
		if attempt < MAX_RETRIES then
			task.wait(attempt * 2)
		end
	end
	return false, tostring(lastError)
end

local function startingOwned(): { [string]: boolean }
	local owned: { [string]: boolean } = {}
	-- Món miễn phí (giá 0) có sẵn
	for _, purchase in Purchases.List do
		if purchase.price == 0 and not purchase.vipOnly then
			owned[purchase.id] = true
		end
	end
	return owned
end

local function newProfile(): Profile
	return {
		money = Settings.StartingMoney,
		owned = startingOwned(),
		levels = {},
		rebirths = 0,
		totalEarned = 0,
		speedBoostUntil = 0,
		lastOnline = 0,
		receipts = {},
		canSave = true,
		dirty = false,
	}
end

local function applySaved(profile: Profile, saved: any)
	if type(saved) ~= "table" then
		return
	end
	if type(saved.money) == "number" and saved.money == saved.money then
		profile.money = math.max(0, saved.money)
	end
	if type(saved.rebirths) == "number" then
		profile.rebirths = math.max(0, math.floor(saved.rebirths))
	end
	if type(saved.totalEarned) == "number" and saved.totalEarned == saved.totalEarned then
		profile.totalEarned = math.max(0, saved.totalEarned)
	end
	if type(saved.speedBoostUntil) == "number" then
		profile.speedBoostUntil = saved.speedBoostUntil
	end
	if type(saved.lastOnline) == "number" then
		profile.lastOnline = saved.lastOnline
	end
	if type(saved.receipts) == "table" then
		for _, receipt in saved.receipts do
			if type(receipt) == "string" then
				table.insert(profile.receipts, receipt)
			end
		end
	end
	if type(saved.levels) == "table" then
		for id, level in saved.levels do
			if type(id) == "string" and Purchases.get(id) and type(level) == "number" then
				profile.levels[id] = math.clamp(math.floor(level), 1, Economy.MaxMachineLevel)
			end
		end
	end
	if type(saved.owned) == "table" then
		for _, id in saved.owned do
			-- Bỏ qua món đã bị xóa khỏi config
			if type(id) == "string" and Purchases.get(id) then
				profile.owned[id] = true
			end
		end
	end
end

local function serialize(profile: Profile): SavedData
	local owned = {}
	for id in profile.owned do
		table.insert(owned, id)
	end
	table.sort(owned)
	return {
		v = 1,
		money = profile.money,
		owned = owned,
		levels = table.clone(profile.levels),
		rebirths = profile.rebirths,
		totalEarned = profile.totalEarned,
		speedBoostUntil = profile.speedBoostUntil,
		lastOnline = os.time(),
		receipts = table.clone(profile.receipts),
	}
end

local function createLeaderstats(player: Player, profile: Profile)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"

	local money = Instance.new("NumberValue")
	money.Name = "Tiền"
	money.Value = profile.money
	money.Parent = leaderstats

	local rebirths = Instance.new("IntValue")
	rebirths.Name = "Rebirth"
	rebirths.Value = profile.rebirths
	rebirths.Parent = leaderstats

	leaderstats.Parent = player
end

-- Đẩy số tiền ra leaderstats và thuộc tính "Money" (HUD đọc thuộc tính này)
local function publishMoney(player: Player, profile: Profile)
	player:SetAttribute("Money", profile.money)
	local leaderstats = player:FindFirstChild("leaderstats")
	local money = leaderstats and leaderstats:FindFirstChild("Tiền")
	if money and money:IsA("NumberValue") then
		money.Value = profile.money
	end
end

local function save(player: Player, profile: Profile): boolean
	if not profile.canSave or not store then
		return false
	end
	local data = serialize(profile)
	local dataStore = store :: DataStore
	local ok, err = withRetries(function()
		dataStore:UpdateAsync(keyFor(player), function(_old)
			return data
		end)
		return true
	end)
	if ok then
		profile.dirty = false
	else
		warn(`[DataService] Lưu dữ liệu {player.Name} thất bại:`, err)
	end
	return ok
end

-- Lưu ngay (dùng sau khi mua bằng Robux). Trả về true nếu lưu thành công.
function DataService.saveNow(player: Player): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	return save(player, profile)
end

-- Tải dữ liệu (có thể chờ vài giây). Trả về false nếu người chơi đã thoát trong lúc tải.
function DataService.loadPlayer(player: Player): boolean
	if profiles[player] then
		return true
	end
	local profile = newProfile()

	if store then
		local dataStore = store :: DataStore
		local ok, result = withRetries(function()
			return dataStore:GetAsync(keyFor(player))
		end)
		if ok then
			applySaved(profile, result)
		else
			profile.canSave = false
			warn(
				`[DataService] Tải dữ liệu {player.Name} thất bại, phiên này không lưu:`,
				result
			)
		end
	else
		profile.canSave = false
	end

	if player.Parent ~= Players then
		return false
	end
	profiles[player] = profile
	createLeaderstats(player, profile)
	publishMoney(player, profile)
	player:SetAttribute("Rebirths", profile.rebirths)
	player:SetAttribute("Multiplier", Economy.rebirthMultiplier(profile.rebirths))
	player:SetAttribute("SpeedBoostUntil", profile.speedBoostUntil)
	return true
end

-- Gọi khi người chơi thoát: lưu lần cuối rồi bỏ khỏi bộ nhớ
function DataService.unloadPlayer(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	profiles[player] = nil
	save(player, profile)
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
	if not profile or amount ~= amount or math.abs(amount) == math.huge then
		return
	end
	local before = profile.money
	profile.money = math.max(0, profile.money + amount)
	profile.dirty = true
	publishMoney(player, profile)
	for _, callback in moneyChangedCallbacks do
		task.spawn(callback, player, profile.money, before)
	end
end

-- Trừ tiền nếu đủ. Trả về true nếu đã trừ.
function DataService.trySpend(player: Player, amount: number): boolean
	local profile = profiles[player]
	if not profile or amount < 0 or profile.money < amount then
		return false
	end
	DataService.addMoney(player, -amount)
	return true
end

function DataService.owns(player: Player, id: string): boolean
	local profile = profiles[player]
	return profile ~= nil and profile.owned[id] == true
end

function DataService.give(player: Player, id: string)
	local profile = profiles[player]
	if profile and Purchases.get(id) then
		profile.owned[id] = true
		profile.dirty = true
	end
end

-- Tiền bán ly: cộng tiền và tính vào tổng tiền kiếm được
function DataService.addEarnings(player: Player, amount: number)
	local profile = profiles[player]
	if not profile or amount <= 0 or amount ~= amount or amount == math.huge then
		return
	end
	profile.totalEarned += amount
	DataService.addMoney(player, amount)
end

function DataService.getLevel(player: Player, id: string): number
	local profile = profiles[player]
	return if profile then profile.levels[id] or 1 else 1
end

function DataService.setLevel(player: Player, id: string, level: number)
	local profile = profiles[player]
	if profile and Purchases.get(id) then
		profile.levels[id] = math.clamp(level, 1, Economy.MaxMachineLevel)
		profile.dirty = true
	end
end

function DataService.getRebirths(player: Player): number
	local profile = profiles[player]
	return if profile then profile.rebirths else 0
end

-- Rebirth: xóa tiền, món đã mua và cấp máy; cộng 1 lần rebirth. Không kiểm tra tiền.
function DataService.applyRebirth(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	profile.rebirths += 1
	profile.owned = startingOwned()
	profile.levels = {}
	profile.dirty = true
	DataService.addMoney(player, Settings.StartingMoney - profile.money)

	player:SetAttribute("Rebirths", profile.rebirths)
	player:SetAttribute("Multiplier", Economy.rebirthMultiplier(profile.rebirths))
	local leaderstats = player:FindFirstChild("leaderstats")
	local value = leaderstats and leaderstats:FindFirstChild("Rebirth")
	if value and value:IsA("IntValue") then
		value.Value = profile.rebirths
	end
	-- Lưu ngay để không mất lần rebirth nếu server sập
	task.spawn(save, player, profile)
end

local MAX_RECEIPTS = 50

function DataService.hasReceipt(player: Player, purchaseId: string): boolean
	local profile = profiles[player]
	return profile ~= nil and table.find(profile.receipts, purchaseId) ~= nil
end

function DataService.addReceipt(player: Player, purchaseId: string)
	local profile = profiles[player]
	if not profile then
		return
	end
	table.insert(profile.receipts, purchaseId)
	while #profile.receipts > MAX_RECEIPTS do
		table.remove(profile.receipts, 1)
	end
	profile.dirty = true
end

function DataService.getSpeedBoostUntil(player: Player): number
	local profile = profiles[player]
	return if profile then profile.speedBoostUntil else 0
end

-- Cộng thêm thời gian tăng tốc (mua lúc đang còn hiệu lực thì cộng dồn)
function DataService.extendSpeedBoost(player: Player, seconds: number)
	local profile = profiles[player]
	if not profile then
		return
	end
	profile.speedBoostUntil = math.max(profile.speedBoostUntil, os.time()) + seconds
	profile.dirty = true
	player:SetAttribute("SpeedBoostUntil", profile.speedBoostUntil)
end

function DataService.getLastOnline(player: Player): number
	local profile = profiles[player]
	return if profile then profile.lastOnline else 0
end

function DataService.getTotalEarned(player: Player): number
	local profile = profiles[player]
	return if profile then profile.totalEarned else 0
end

function DataService.onMoneyChanged(callback: (player: Player, money: number, before: number) -> ())
	table.insert(moneyChangedCallbacks, callback)
end

function DataService.init()
	-- Tự lưu định kỳ
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_INTERVAL)
			for player, profile in profiles do
				if profile.dirty then
					task.spawn(save, player, profile)
				end
			end
		end
	end)

	-- Server tắt: lưu tất cả trước khi đóng (Roblox cho tối đa 30 giây)
	game:BindToClose(function()
		if RunService:IsStudio() and not store then
			return
		end
		local pending = 0
		for player, profile in profiles do
			pending += 1
			task.spawn(function()
				save(player, profile)
				pending -= 1
			end)
		end
		local deadline = os.clock() + 25
		while pending > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return DataService
