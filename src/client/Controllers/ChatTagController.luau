--!strict
-- Tag [VIP] màu vàng trước tên người có Game Pass VIP trong khung chat (TextChatService).

local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")

local ChatTagController = {}

function ChatTagController.init()
	TextChatService.OnIncomingMessage = function(message: TextChatMessage)
		local properties = Instance.new("TextChatMessageProperties")
		local source = message.TextSource
		if source then
			local speaker = Players:GetPlayerByUserId(source.UserId)
			if speaker and speaker:GetAttribute("Pass_VIP") == true then
				properties.PrefixText = `<font color="#FFD23C">[VIP]</font> {message.PrefixText}`
			end
		end
		return properties
	end
end

return ChatTagController
