--!strict
-- Game Pass: kiểm tra người chơi sở hữu pass nào, ghi thuộc tính "Pass_<key>" = true
-- lên người chơi để client (cửa hàng, tag VIP) đọc được. Pass không lưu trong DataStore:
-- Roblox là nơi giữ quyền sở hữu, mỗi lần vào game hỏi lại.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Products = require(ReplicatedStorage.Shared.Config.Products)

local PassService = {}

local owned: { [Player]: { [string]: boolean } } = {}
local grantedCallbacks: { (Player, string) -> () } = {}

-- justPurchased = true khi người chơi vừa mua trong game (lúc vào game kiểm tra thì false)
local function setOwned(player: Player, key: string, justPurchased: boolean)
	local passes = owned[player]
	if not passes then
		passes = {}
		owned[player] = passes
	end
	local set = passes :: { [string]: boolean }
	if set[key] then
		return
	end
	set[key] = true
	player:SetAttribute("Pass_" .. key, true)
	if not justPurchased then
		return
	end
	for _, callback in grantedCallbacks do
		task.spawn(callback, player, key)
	end
end

function PassService.has(player: Player, key: string): boolean
	local passes = owned[player]
	return passes ~= nil and passes[key] == true
end

-- Hỏi Roblox các pass người chơi đang có (có thể chờ). Gọi khi người chơi vào game.
function PassService.loadPlayer(player: Player)
	owned[player] = owned[player] or {}
	for _, pass in Products.GamePasses do
		if pass.id ~= 0 then
			local ok, result = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.id)
			end)
			if ok and result then
				setOwned(player, pass.key, false)
			elseif not ok then
				warn(`[PassService] Không kiểm tra được pass {pass.key}:`, result)
			end
		end
	end
end

-- Đăng ký hàm chạy khi người chơi vừa có pass mới (mua ngay trong game)
function PassService.onGranted(callback: (player: Player, key: string) -> ())
	table.insert(grantedCallbacks, callback)
end

function PassService.init()
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased then
			return
		end
		local pass = Products.passById(passId)
		if pass then
			setOwned(player, pass.key, true)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		owned[player] = nil
	end)
end

return PassService
