--!strict
-- Khai báo RemoteEvent dùng chung. Server tạo, client chờ.
-- Server giữ toàn bộ tiền; client chỉ nhận thông báo để hiển thị.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"

local EVENT_NAMES = {
	"PlotAssigned", -- server -> client: (plotIndex: number)
	"Notify", -- server -> client: (message: string, kind: "info" | "success" | "error")
	"RequestRebirth", -- client -> server: ()
}

local Remotes = {}

local function getFolder(): Folder
	if RunService:IsServer() then
		local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if not folder then
			folder = Instance.new("Folder")
			folder.Name = FOLDER_NAME
			folder.Parent = ReplicatedStorage
		end
		return folder :: Folder
	end
	return ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
end

function Remotes.get(name: string): RemoteEvent
	assert(table.find(EVENT_NAMES, name), "RemoteEvent chưa khai báo: " .. name)
	local folder = getFolder()
	if RunService:IsServer() then
		local event = folder:FindFirstChild(name)
		if not event then
			event = Instance.new("RemoteEvent")
			event.Name = name
			event.Parent = folder
		end
		return event :: RemoteEvent
	end
	return folder:WaitForChild(name) :: RemoteEvent
end

-- Gọi một lần khi server khởi động để client nào cũng thấy đủ remote
function Remotes.createAll()
	assert(RunService:IsServer(), "Chỉ server được tạo remote")
	for _, name in EVENT_NAMES do
		Remotes.get(name)
	end
end

return Remotes
