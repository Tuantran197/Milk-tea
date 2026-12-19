--!strict
-- Gán lô đất cho người chơi: vào game nhận 1 trong 6 lô trống, thoát thì trả lô.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlotsConfig = require(ReplicatedStorage.Shared.Config.Plots)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local BuyPadService = require(script.Parent.BuyPadService)
local PassService = require(script.Parent.PassService)
local PlotBuilder = require(script.Parent.PlotBuilder)
local TycoonService = require(script.Parent.TycoonService)

local PlotService = {}

local plots: { TycoonService.Plot } = {}
local plotByPlayer: { [Player]: TycoonService.Plot } = {}
local characterConnections: { [Player]: RBXScriptConnection } = {}

local EMPTY_SIGN_TEXT = "Lô trống"
local NORMAL_SIGN_COLOR = Color3.new(1, 1, 1)
local VIP_SIGN_COLOR = Color3.fromRGB(255, 210, 60)

-- Biển tên: chủ quán VIP có biển vàng
local function updateSign(plot: TycoonService.Plot)
	local label = plot.parts.ownerLabel
	local owner = plot.owner
	if not owner then
		label.Text = EMPTY_SIGN_TEXT
		label.TextColor3 = NORMAL_SIGN_COLOR
	elseif PassService.has(owner, "VIP") then
		label.Text = `⭐ Quán VIP của {owner.DisplayName} ⭐`
		label.TextColor3 = VIP_SIGN_COLOR
	else
		label.Text = `Quán của {owner.DisplayName}`
		label.TextColor3 = NORMAL_SIGN_COLOR
	end
end

local function teleportToPlot(character: Model, plot: TycoonService.Plot)
	-- Đợi nhân vật vào Workspace hẳn rồi mới dời chỗ
	task.defer(function()
		if character.Parent then
			character:PivotTo(plot.parts.spawn.CFrame * CFrame.new(0, 4, 0))
		end
	end)
end

function PlotService.getPlot(player: Player): TycoonService.Plot?
	return plotByPlayer[player]
end

function PlotService.assign(player: Player)
	if plotByPlayer[player] then
		return
	end
	local free: TycoonService.Plot? = nil
	for _, plot in plots do
		if plot.owner == nil then
			free = plot
			break
		end
	end
	if not free then
		-- Không nên xảy ra nếu server giới hạn 6 người (cài trong Game Settings)
		warn(`[PlotService] Hết lô trống cho {player.Name}`)
		Remotes.get("Notify")
			:FireClient(player, "Server đã đầy lô, hãy vào server khác nhé!", "error")
		return
	end
	local plot = free :: TycoonService.Plot

	plot.owner = player
	plotByPlayer[player] = plot
	player:SetAttribute("PlotIndex", plot.index)
	updateSign(plot)

	TycoonService.startPlot(plot, Settings.isDebugUnlockAll())
	BuyPadService.refresh(plot)

	characterConnections[player] = player.CharacterAdded:Connect(function(character)
		teleportToPlot(character, plot)
	end)
	if player.Character then
		teleportToPlot(player.Character, plot)
	end

	Remotes.get("PlotAssigned"):FireClient(player, plot.index)
end

function PlotService.release(player: Player)
	local plot = plotByPlayer[player]
	if not plot then
		return
	end
	plotByPlayer[player] = nil
	local connection = characterConnections[player]
	if connection then
		connection:Disconnect()
		characterConnections[player] = nil
	end

	-- Tiền còn ở ô thu tiền thì cộng vào ví trước khi dọn lô
	TycoonService.depositBank(plot)
	TycoonService.resetPlot(plot)
	plot.owner = nil
	updateSign(plot)
	BuyPadService.refresh(plot)
end

-- Bật thêm món mới có (ví dụ máy VIP sau khi mua pass) và tính lại thu nhập
function PlotService.refreshPlayer(player: Player)
	local plot = plotByPlayer[player]
	if not plot then
		return
	end
	updateSign(plot)
	TycoonService.startPlot(plot, Settings.isDebugUnlockAll())
	TycoonService.refreshIncome(plot)
	BuyPadService.refresh(plot)
end

-- Dựng lại quán theo dữ liệu hiện tại của chủ lô (dùng sau khi rebirth)
function PlotService.rebuild(player: Player)
	local plot = plotByPlayer[player]
	if not plot then
		return
	end
	TycoonService.resetPlot(plot)
	TycoonService.startPlot(plot, Settings.isDebugUnlockAll())
	BuyPadService.refresh(plot)
end

function PlotService.init()
	local folder = workspace:FindFirstChild("Plots")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Plots"
		folder.Parent = workspace
	end

	for index = 1, PlotsConfig.Count do
		local parts = PlotBuilder.getOrBuild(index, folder)
		parts.ownerLabel.Text = EMPTY_SIGN_TEXT
		local plot = TycoonService.newPlot(index, parts)
		BuyPadService.setupPlot(plot)
		plots[index] = plot
	end

	-- Cập nhật thu nhập hiển thị định kỳ (ví dụ khi "Nhân viên tăng tốc" hết hạn)
	task.spawn(function()
		while true do
			task.wait(5)
			for _, plot in plots do
				if plot.owner then
					TycoonService.refreshIncome(plot)
				end
			end
		end
	end)
end

-- Dùng trong test: số lô đang trống
function PlotService.freeCount(): number
	local count = 0
	for _, plot in plots do
		if plot.owner == nil then
			count += 1
		end
	end
	return count
end

return PlotService
