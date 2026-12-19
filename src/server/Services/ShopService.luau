--!strict
-- Cửa hàng Robux phía server.
-- Developer Product xử lý trong MarketplaceService.ProcessReceipt: mỗi mã giao dịch (PurchaseId)
-- được ghi vào dữ liệu người chơi và LƯU XONG mới báo Roblox "đã giao", nên không bao giờ
-- cộng hai lần, và nếu lưu lỗi thì Roblox sẽ gọi lại sau.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Format)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local IncomeService = require(script.Parent.IncomeService)
local PassService = require(script.Parent.PassService)
local PlotService = require(script.Parent.PlotService)
local RebirthService = require(script.Parent.RebirthService)

local ShopService = {}

local function notify(player: Player, message: string)
	Remotes.get("Notify"):FireClient(player, message, "success")
end

-- Giao sản phẩm. Trả về false nếu không giao được (để Roblox thử lại sau).
local function grantProduct(player: Player, product: Products.DevProduct): boolean
	if product.key == "CashSmall" or product.key == "CashLarge" then
		local seconds = if product.key == "CashSmall"
			then Products.CashSmallSeconds
			else Products.CashLargeSeconds
		local amount = math.floor(IncomeService.totalPerSecond(player) * seconds)
		DataService.addMoney(player, amount)
		notify(player, `{product.displayName}: +{Format.money(amount)}!`)
		return true
	elseif product.key == "SpeedBoost" then
		DataService.extendSpeedBoost(player, Products.SpeedBoostSeconds)
		PlotService.refreshPlayer(player)
		notify(player, "Nhân viên tăng tốc! Máy chạy nhanh gấp 2 trong 15 phút")
		return true
	elseif product.key == "RebirthNow" then
		RebirthService.perform(player)
		return true
	end
	warn(`[ShopService] Chưa có cách giao sản phẩm "{product.key}"`)
	return false
end

local function processReceipt(receipt: { [string]: any }): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	-- Người chơi đã thoát hoặc dữ liệu chưa tải xong: để Roblox gọi lại lần sau
	if not player or not DataService.getProfile(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local purchaseId = tostring(receipt.PurchaseId)
	if DataService.hasReceipt(player, purchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local product = Products.productById(receipt.ProductId)
	if not product then
		warn(`[ShopService] Không biết sản phẩm ID {receipt.ProductId}, kiểm tra Config/Products`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	if not grantProduct(player, product) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	DataService.addReceipt(player, purchaseId)
	if DataService.saveNow(player) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	-- Đã giao trong phiên này nhưng chưa lưu được: mã giao dịch đã ghi trong bộ nhớ nên
	-- lần Roblox gọi lại sẽ không giao thêm.
	warn("[ShopService] Đã giao nhưng chưa lưu được, chờ Roblox gọi lại")
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

function ShopService.init()
	MarketplaceService.ProcessReceipt = processReceipt

	-- Mua Game Pass ngay trong game: bật tác dụng luôn
	PassService.onGranted(function(player, key)
		PlotService.refreshPlayer(player)
		local pass = Products.passByKey(key)
		if pass and DataService.getProfile(player) then
			notify(player, `Cảm ơn bạn! Đã mở {pass.displayName}`)
		end
	end)
end

return ShopService
