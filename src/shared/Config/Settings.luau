--!strict
-- Cài đặt chung cho bản đang phát triển.

local RunService = game:GetService("RunService")

local Settings = {
	-- Tiền khởi điểm của người mới
	StartingMoney = 0,

	-- CHỈ có tác dụng trong Studio: bật toàn bộ 6 máy ngay khi nhận lô để test băng chuyền.
	-- Ngoài game thật luôn tắt. Đổi thành false nếu muốn test như người chơi mới.
	DebugUnlockAllMachines = true,
}

function Settings.isDebugUnlockAll(): boolean
	return Settings.DebugUnlockAllMachines and RunService:IsStudio()
end

return Settings
