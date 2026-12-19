--!strict
-- Bảng xếp hạng toàn game: top 10 người kiếm được nhiều tiền nhất từ trước tới nay
-- (tổng tiền kiếm được, không mất khi rebirth). Bảng đặt giữa đường, cập nhật mỗi 2 phút.
-- Top trong server thì xem ở bảng người chơi góc phải (cột Tiền và Rebirth).

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Format)
local DataService = require(script.Parent.DataService)

local LeaderboardService = {}

local STORE_NAME = "TotalEarned_v1"
local UPDATE_INTERVAL = 120
local TOP_COUNT = 10

local store: OrderedDataStore? = nil
local lastSubmitted: { [Player]: number } = {}
local nameCache: { [number]: string } = {}
local rowLabels: { { TextLabel } } = {} -- mỗi mặt bảng một danh sách dòng
local statusLabels: { TextLabel } = {}

local function setStatus(text: string)
	for _, label in statusLabels do
		label.Text = text
	end
end

local function buildBoard()
	local board = Instance.new("Part")
	board.Name = "GlobalLeaderboard"
	board.Anchored = true
	board.Size = Vector3.new(22, 16, 1)
	board.CFrame = CFrame.new(0, 8, 0)
	board.Color = Color3.fromRGB(120, 70, 50)
	board.Material = Enum.Material.WoodPlanks
	board.Parent = workspace

	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.CanvasSize = Vector2.new(440, 320)
		gui.LightInfluence = 0
		gui.Parent = board

		local layout = Instance.new("UIListLayout")
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = gui

		local title = Instance.new("TextLabel")
		title.LayoutOrder = 0
		title.Size = UDim2.new(1, 0, 0, 36)
		title.BackgroundColor3 = Color3.fromRGB(255, 150, 180)
		title.Font = Enum.Font.FredokaOne
		title.TextScaled = true
		title.TextColor3 = Color3.new(1, 1, 1)
		title.Text = "🏆 Top giàu nhất (tổng tiền kiếm được)"
		title.Parent = gui

		local rows: { TextLabel } = {}
		for rank = 1, TOP_COUNT do
			local row = Instance.new("TextLabel")
			row.LayoutOrder = rank
			row.Size = UDim2.new(1, 0, 0, 26)
			row.BackgroundTransparency = 1
			row.Font = Enum.Font.FredokaOne
			row.TextScaled = true
			row.TextXAlignment = Enum.TextXAlignment.Left
			row.TextColor3 = if rank <= 3 then Color3.fromRGB(255, 220, 90) else Color3.new(1, 1, 1)
			row.Text = ""
			row.Parent = gui
			table.insert(rows, row)
		end
		table.insert(rowLabels, rows)

		local status = Instance.new("TextLabel")
		status.LayoutOrder = TOP_COUNT + 1
		status.Size = UDim2.new(1, 0, 0, 20)
		status.BackgroundTransparency = 1
		status.Font = Enum.Font.Gotham
		status.TextScaled = true
		status.TextColor3 = Color3.fromRGB(230, 230, 230)
		status.Text = "Đang tải..."
		status.Parent = gui
		table.insert(statusLabels, status)
	end
end

local function nameFor(userId: number): string
	local cached = nameCache[userId]
	if cached then
		return cached
	end
	local player = Players:GetPlayerByUserId(userId)
	if player then
		nameCache[userId] = player.Name
		return player.Name
	end
	local ok, result = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local name = if ok then result else "???"
	nameCache[userId] = name
	return name
end

local function submit(player: Player)
	local dataStore = store
	if not dataStore then
		return
	end
	local profile = DataService.getProfile(player)
	if not profile or not profile.canSave then
		return
	end
	-- OrderedDataStore chỉ nhận số nguyên
	local value = math.floor(DataService.getTotalEarned(player))
	if value <= 0 or lastSubmitted[player] == value then
		return
	end
	local ok, err = pcall(function()
		dataStore:SetAsync(tostring(player.UserId), value)
	end)
	if ok then
		lastSubmitted[player] = value
	else
		warn("[LeaderboardService] Gửi điểm thất bại:", err)
	end
end

local function refreshBoard()
	local dataStore = store
	if not dataStore then
		return
	end
	local ok, result = pcall(function()
		return dataStore:GetSortedAsync(false, TOP_COUNT):GetCurrentPage()
	end)
	if not ok then
		warn("[LeaderboardService] Đọc bảng xếp hạng thất bại:", result)
		setStatus("Không tải được bảng xếp hạng")
		return
	end
	local entries = result :: { { key: string, value: number } }
	for rank = 1, TOP_COUNT do
		local entry = entries[rank]
		local text = ""
		if entry then
			local userId = tonumber(entry.key)
			local name = if userId then nameFor(userId) else entry.key
			text = `  {rank}. {name}  ·  {Format.money(entry.value)}`
		end
		for _, rows in rowLabels do
			rows[rank].Text = text
		end
	end
	setStatus(`Cập nhật mỗi {UPDATE_INTERVAL // 60} phút`)
end

-- Main.server gọi khi người chơi thoát, TRƯỚC khi DataService bỏ dữ liệu khỏi bộ nhớ
function LeaderboardService.playerLeaving(player: Player)
	submit(player)
	lastSubmitted[player] = nil
end

function LeaderboardService.init()
	buildBoard()

	local ok, result = pcall(function()
		return DataStoreService:GetOrderedDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[LeaderboardService] Không mở được OrderedDataStore:", result)
		setStatus("Cần bật API Services để xem bảng xếp hạng")
		return
	end

	task.spawn(function()
		while true do
			for _, player in Players:GetPlayers() do
				submit(player)
			end
			refreshBoard()
			task.wait(UPDATE_INTERVAL)
		end
	end)
end

return LeaderboardService
