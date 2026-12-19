--!strict
-- Điểm khởi động của server: tạo remote, dựng lô, rồi lo người chơi vào/ra.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Services = script.Parent.Services
local DataService = require(Services.DataService)
local PlotService = require(Services.PlotService)

Remotes.createAll()
PlotService.init()

-- Thứ tự quan trọng: tải dữ liệu trước, rồi mới gán lô (lô cần biết người chơi có máy nào)
local function onPlayerAdded(player: Player)
	DataService.loadPlayer(player)
	PlotService.assign(player)
end

local function onPlayerRemoving(player: Player)
	PlotService.release(player)
	DataService.unloadPlayer(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

-- Người chơi vào trước khi script chạy xong (hay gặp khi bấm Play trong Studio)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

print("[Đế Chế Trà Sữa] Server đã sẵn sàng")
