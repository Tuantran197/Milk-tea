--!strict
-- Điểm khởi động của client: HUD tiền, nút rebirth, cửa hàng, tag VIP và thông báo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ChatTagController = require(script.Parent.Controllers.ChatTagController)
local HudController = require(script.Parent.Controllers.HudController)
local RebirthController = require(script.Parent.Controllers.RebirthController)
local ShopController = require(script.Parent.Controllers.ShopController)
local ToastController = require(script.Parent.Controllers.ToastController)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui

ToastController.init(playerGui)
HudController.init(player, playerGui)
RebirthController.init(player, playerGui)
ShopController.init(player, playerGui)
ChatTagController.init()

Remotes.get("PlotAssigned").OnClientEvent:Connect(function(plotIndex: number)
	ToastController.show(`Chào mừng! Bạn nhận lô số {plotIndex}`, "info")
end)

Remotes.get("Notify").OnClientEvent:Connect(function(message: string, kind: string?)
	ToastController.show(message, kind)
end)
