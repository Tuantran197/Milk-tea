--!strict
-- Cài đặt chung cho bản đang phát triển.

local RunService = game:GetService("RunService")

local Settings = {
	-- Tiền khởi điểm của người mới
	StartingMoney = 0,

	-- CHỈ có tác dụng trong Studio: bật toàn bộ máy và công trình ngay khi nhận lô (không cần mua)
	-- để xem nhanh. Ngoài game thật luôn tắt. Để false khi test nút mua.
	DebugUnlockAllMachines = false,
}

function Settings.isDebugUnlockAll(): boolean
	return Settings.DebugUnlockAllMachines and RunService:IsStudio()
end

return Settings
