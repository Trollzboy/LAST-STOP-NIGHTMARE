return table.freeze({
	Panel = Color3.fromRGB(16, 18, 24),
	PanelTransparency = 0.2,
	Text = Color3.fromRGB(236, 232, 220),
	Muted = Color3.fromRGB(160, 162, 170),
	Accent = Color3.fromRGB(240, 176, 72),
	Good = Color3.fromRGB(126, 200, 140),
	Call = Color3.fromRGB(132, 190, 232), -- from another player
	Bad = Color3.fromRGB(214, 92, 84),
	Button = Color3.fromRGB(58, 62, 76),
	OnAccent = Color3.fromRGB(28, 20, 8),
	Font = Font.fromEnum(Enum.Font.Gotham),
	FontBold = Font.fromEnum(Enum.Font.GothamBold),
	FontClock = Font.fromEnum(Enum.Font.Code),
	Corner = UDim.new(0, 8),
	ButtonHeight = 60, -- at the smallest scale this is still above the 44 px touch minimum
})
