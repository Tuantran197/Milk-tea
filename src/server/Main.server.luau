--!strict
-- Điểm khởi động của server: tạo remote, dựng lô, rồi lo người chơi vào/ra.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Services = script.Parent.Services
local BuyPadService = require(Services.BuyPadService)
local DataService = require(Services.DataService)
local LeaderboardService = require(Services.LeaderboardService)
local OfflineIncomeService = require(Services.OfflineIncomeService)
local PassService = require(Services.PassService)
local PlotService = require(Services.PlotService)
local RebirthService = require(Services.RebirthService)
local ShopService = require(Services.ShopService)

Remotes.createAll()
DataService.init()
PlotService.init()
BuyPadService.init(PlotService.getPlot)
PassService.init()
RebirthService.init()
ShopService.init()
LeaderboardService.init()

-- Thứ tự quan trọng: tải dữ liệu trước, rồi mới gán lô (lô cần biết người chơi có máy nào)
local function onPlayerAdded(player: Player)
	-- loadPlayer có thể chờ DataStore vài giây; trả về false nếu người chơi đã thoát
	if not DataService.loadPlayer(player) then
		return
	end
	-- Hỏi Roblox các Game Pass (có thể chờ), rồi cộng thu nhập offline, rồi mới gán lô
	PassService.loadPlayer(player)
	if player.Parent ~= Players then
		return
	end
	OfflineIncomeService.grant(player)
	PlotService.assign(player)
end

local function onPlayerRemoving(player: Player)
	PlotService.release(player)
	-- Gửi điểm xếp hạng trước khi bỏ dữ liệu khỏi bộ nhớ (task.spawn để không chặn việc lưu)
	task.spawn(LeaderboardService.playerLeaving, player)
	DataService.unloadPlayer(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

-- Người chơi vào trước khi script chạy xong (hay gặp khi bấm Play trong Studio)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

print("[Đế Chế Trà Sữa] Server đã sẵn sàng")
