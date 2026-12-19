--!strict
-- Định dạng số tiền cho gọn: 950 -> "$950", 12500 -> "$12.5K", 3000000 -> "$3M"

local SUFFIXES = { "K", "M", "B", "T", "Qa", "Qi" }

local Format = {}

function Format.money(amount: number): string
	local sign = if amount < 0 then "-" else ""
	local value = math.abs(amount)
	if value < 1000 then
		return sign .. "$" .. tostring(math.floor(value))
	end
	local index = 0
	while value >= 1000 and index < #SUFFIXES do
		value /= 1000
		index += 1
	end
	-- Giữ 1 chữ số thập phân khi số nhỏ hơn 100, bỏ ".0"
	local text = if value < 100
		then string.format("%.1f", math.floor(value * 10) / 10)
		else tostring(math.floor(value))
	text = string.gsub(text, "%.0$", "")
	return sign .. "$" .. text .. SUFFIXES[index]
end

return table.freeze(Format)
