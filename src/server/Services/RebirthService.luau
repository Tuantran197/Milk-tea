--!strict
-- Rebirth: đủ 250.000 $ thì người chơi bấm nút trên HUD (có hỏi xác nhận),
-- quán bị xóa về xe đẩy, đổi lại hệ số nhân tiền tăng 0,5 vĩnh viễn.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)

local RebirthService = {}

-- Chặn bấm liên tục / exploit gửi remote dồn dập
local REQUEST_COOLDOWN = 2
local lastRequest: { [Player]: number } = {}

-- Thực hiện rebirth, không kiểm tra tiền (tuần 4: Developer Product "Rebirth ngay" gọi hàm này)
function RebirthService.perform(player: Player)
	DataService.applyRebirth(player)
	PlotService.rebuild(player)
	local multiplier = Economy.rebirthMultiplier(DataService.getRebirths(player))
	Remotes.get("Notify")
		:FireClient(player, `Rebirth thành công! Thu nhập giờ là x{multiplier}`, "success")
end

local function onRequest(player: Player)
	local now = os.clock()
	if now - (lastRequest[player] or 0) < REQUEST_COOLDOWN then
		return
	end
	lastRequest[player] = now

	if DataService.getProfile(player) == nil or PlotService.getPlot(player) == nil then
		return
	end
	if DataService.getMoney(player) < Economy.RebirthCost then
		Remotes.get("Notify"):FireClient(player, "Chưa đủ tiền để rebirth!", "error")
		return
	end
	RebirthService.perform(player)
end

function RebirthService.init()
	Remotes.get("RequestRebirth").OnServerEvent:Connect(onRequest)
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
	end)
end

return RebirthService
