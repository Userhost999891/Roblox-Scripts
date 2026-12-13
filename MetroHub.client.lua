--[[
	Metro Hub  —  LocalScript
	Wrzuć do StarterPlayer > StarterPlayerScripts.
	Zakładki: Waypoints, Battle, Misc, Settings
	Pokaż/ukryj: RightShift (zmienisz w Settings) albo przycisk "M" w rogu ekranu.
]]

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService     = game:GetService("TweenService")
local Lighting         = game:GetService("Lighting")

local player = Players.LocalPlayer

---------------------------------------------------------------------
-- MOTYW / USTAWIENIA
---------------------------------------------------------------------
-- Motywy. W jednym motywie każdy kolor musi być inny (po nich podmieniamy kolory przy zmianie).
local THEMES = {
	Metro = {
		Accent = Color3.fromRGB(230, 40, 70),   OnAccent = Color3.fromRGB(255, 255, 254),
		Bg     = Color3.fromRGB(20, 14, 16),    Panel    = Color3.fromRGB(32, 24, 27),
		Item   = Color3.fromRGB(44, 34, 38),    Line     = Color3.fromRGB(80, 60, 66),
		Text   = Color3.fromRGB(240, 240, 240), SubText  = Color3.fromRGB(165, 155, 160),
		Button = Color3.fromRGB(250, 250, 250), ButtonText = Color3.fromRGB(20, 20, 20),
		ButtonHover = Color3.fromRGB(225, 220, 222),
	},
	Black = {
		Accent = Color3.fromRGB(235, 235, 240), OnAccent = Color3.fromRGB(15, 15, 17),
		Bg     = Color3.fromRGB(10, 10, 11),    Panel    = Color3.fromRGB(20, 20, 22),
		Item   = Color3.fromRGB(30, 30, 33),    Line     = Color3.fromRGB(58, 58, 63),
		Text   = Color3.fromRGB(242, 242, 244), SubText  = Color3.fromRGB(150, 150, 158),
		Button = Color3.fromRGB(232, 232, 236), ButtonText = Color3.fromRGB(12, 12, 14),
		ButtonHover = Color3.fromRGB(205, 205, 210),
	},
	White = {
		Accent = Color3.fromRGB(28, 28, 34),    OnAccent = Color3.fromRGB(250, 250, 252),
		Bg     = Color3.fromRGB(246, 246, 248), Panel    = Color3.fromRGB(236, 236, 240),
		Item   = Color3.fromRGB(226, 226, 231), Line     = Color3.fromRGB(200, 200, 208),
		Text   = Color3.fromRGB(22, 22, 26),    SubText  = Color3.fromRGB(110, 110, 120),
		Button = Color3.fromRGB(34, 34, 40),    ButtonText = Color3.fromRGB(248, 248, 250),
		ButtonHover = Color3.fromRGB(58, 58, 66),
	},
}
local THEME_KEYS = {"OnAccent", "Bg", "Panel", "Item", "Line", "Text", "SubText", "Button", "ButtonText", "ButtonHover"}

local Theme = {Name = "Metro", Font = Enum.Font.GothamMedium, FontBold = Enum.Font.GothamBold}
for k, v in pairs(THEMES.Metro) do Theme[k] = v end

local Settings = {
	ToggleKey     = Enum.KeyCode.RightShift,
	Transparency  = 0.06,
	Scale         = 1,
	MarkerMaxDist = 2000,
	MarkerSize    = 1,
	Blur          = false, -- styl "szkło": przezroczyste panele + rozmycie tła
}

-- przezroczystość z uwzględnieniem stylu Blur
local function tr(t)
	if Settings.Blur then return 1 - (1 - t) * 0.55 end
	return t
end

-- elementy z tekstem/ikoną na kolorze akcentu
local onAccentObjects = {}
local function regOn(obj, prop)
	table.insert(onAccentObjects, {obj, prop})
	obj[prop] = Theme.OnAccent
	return obj
end

local WINDOW_W, WINDOW_H, TITLE_H = 660, 430, 50

local accentObjects = {}
local function regAccent(obj, prop)
	table.insert(accentObjects, {obj, prop})
	obj[prop] = Theme.Accent
	return obj
end
local function setAccent(c)
	Theme.Accent = c
	for _, p in ipairs(accentObjects) do
		if p[1] and p[1].Parent then p[1][p[2]] = c end
	end
end

---------------------------------------------------------------------
-- HELPERY
---------------------------------------------------------------------
local function new(class, props, children)
	local o = Instance.new(class)
	local parent
	for k, v in pairs(props or {}) do
		if k == "Parent" then parent = v else o[k] = v end
	end
	for _, c in ipairs(children or {}) do c.Parent = o end
	if parent then o.Parent = parent end
	return o
end
local function corner(r) return new("UICorner", {CornerRadius = UDim.new(0, r or 8)}) end
local function stroke(t) return new("UIStroke", {Color = Theme.Line, Thickness = 1, Transparency = t or 0.4}) end
local function pad(p) return new("UIPadding", {PaddingTop = UDim.new(0, p), PaddingBottom = UDim.new(0, p), PaddingLeft = UDim.new(0, p), PaddingRight = UDim.new(0, p)}) end
local function list(p) return new("UIListLayout", {Padding = UDim.new(0, p or 8), SortOrder = Enum.SortOrder.LayoutOrder}) end
local function tween(o, t, props) TweenService:Create(o, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play() end
local function round(n) return math.floor(n + 0.5) end

-- wspólne animacje pojawiania / znikania
local fadeIn  = TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local fadeOut = TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

---------------------------------------------------------------------
-- WŁASNE IKONY (rysowane z ramek, siatka 24x24 — bez emoji i assetów)
--   box(x, y, w, h, isHole, round)       -> prostokąt (round = px albo true = koło)
--   line(x1, y1, x2, y2, grubość, isHole) -> obrócona belka
--   isHole = rysuje kolorem tła (wycięcie: okna, drzwi itp.)
---------------------------------------------------------------------
local IconDefs = {
	-- ikony waypointów
	home = function(box, line)
		line(2, 12, 12, 3, 3) line(12, 3, 22, 12, 3)
		box(5, 11, 14, 11)
		box(10, 15, 4, 7, true)
	end,
	mansion = function(box, line)
		line(6, 9, 12, 3, 2.5) line(12, 3, 18, 9, 2.5)
		box(7, 9, 10, 13)
		box(2, 13, 5, 9) box(17, 13, 5, 9)
		box(1, 11, 7, 2) box(16, 11, 7, 2)
		box(9, 11, 2, 2, true) box(13, 11, 2, 2, true)
		box(3, 15, 3, 3, true) box(18, 15, 3, 3, true)
		box(10, 16, 4, 6, true)
	end,
	bank = function(box, line)
		line(2, 8, 12, 2, 2.5) line(12, 2, 22, 8, 2.5)
		box(3, 8, 18, 3)
		box(4, 11, 2, 8) box(9, 11, 2, 8) box(13, 11, 2, 8) box(18, 11, 2, 8)
		box(2, 19, 20, 2) box(1, 21, 22, 2)
	end,
	museum = function(box, line)
		box(11, 0, 2, 3)
		box(7, 3, 10, 10, false, true)
		box(6, 8, 12, 6, true)
		box(2, 8, 20, 3)
		box(4, 11, 3, 8) box(10.5, 11, 3, 8) box(17, 11, 3, 8)
		box(2, 19, 20, 2) box(1, 21, 22, 2)
	end,
	shop = function(box, line)
		box(3, 4, 18, 6, false, 2)
		box(8, 4, 2, 6, true) box(14, 4, 2, 6, true)
		box(4, 10, 16, 12)
		box(6, 13, 5, 5, true)
		box(13, 13, 5, 9, true)
	end,
	hospital = function(box, line)
		box(3, 3, 18, 18, false, 5)
		box(10, 6, 4, 12, true) box(6, 10, 12, 4, true)
	end,
	gas = function(box, line)
		box(3, 3, 11, 18, false, 2)
		box(5, 5, 7, 5, true)
		box(2, 20, 13, 2)
		box(14, 7, 5, 2) box(17, 7, 2, 11) box(17, 16, 5, 2)
	end,
	garage = function(box, line)
		line(2, 10, 12, 3, 3) line(12, 3, 22, 10, 3)
		box(4, 9, 16, 13)
		box(7, 13, 10, 9, true)
		box(7, 15, 10, 1) box(7, 18, 10, 1)
	end,
	park = function(box, line)
		box(5, 2, 14, 14, false, true)
		box(11, 14, 2, 8)
		box(6, 21, 12, 2)
	end,
	flag = function(box, line)
		box(5, 2, 2, 19)
		box(7, 3, 12, 8)
		box(2, 20, 8, 3, false, 1)
	end,
	target = function(box, line)
		box(2, 2, 20, 20, false, true)
		box(5, 5, 14, 14, true, true)
		box(8, 8, 8, 8, false, true)
		box(10, 10, 4, 4, true, true)
	end,
	pin = function(box, line)
		box(5, 2, 14, 14, false, true)
		line(7, 13.5, 12, 21.5, 2.6) line(17, 13.5, 12, 21.5, 2.6)
		line(9.5, 14, 12, 20, 3) line(14.5, 14, 12, 20, 3) line(12, 13, 12, 20.5, 4)
		box(9, 6, 6, 6, true, true)
	end,
	warning = function(box, line)
		box(2, 2, 20, 20, false, true)
		box(11, 6, 2, 8, true)
		box(11, 16, 2, 2, true)
	end,

	-- ikony interfejsu (bez wycięć, żeby wyglądały czysto na każdym tle)
	pinSolid = function(box, line)
		box(5, 2, 14, 14, false, true)
		line(7, 13.5, 12, 21.5, 2.6) line(17, 13.5, 12, 21.5, 2.6)
		line(9.5, 14, 12, 20, 3) line(14.5, 14, 12, 20, 3) line(12, 13, 12, 20.5, 4)
	end,
	swords = function(box, line)
		line(4, 4, 16, 16, 2.4) line(20, 4, 8, 16, 2.4)
		line(12.5, 19.5, 19.5, 12.5, 2.2) line(4.5, 12.5, 11.5, 19.5, 2.2)
		line(17, 17, 20.5, 20.5, 3) line(7, 17, 3.5, 20.5, 3)
	end,
	sliders = function(box, line)
		line(4, 6, 20, 6, 2) line(4, 12, 20, 12, 2) line(4, 18, 20, 18, 2)
		box(13, 3, 6, 6, false, true) box(5, 9, 6, 6, false, true) box(10, 15, 6, 6, false, true)
	end,
	grid = function(box, line)
		box(3, 3, 8, 8, false, 2) box(13, 3, 8, 8, false, 2) box(3, 13, 8, 8, false, 2) box(13, 13, 8, 8, false, 2)
	end,
	gear = function(box, line)
		line(12, 2, 12, 22, 5) line(2, 12, 22, 12, 5) line(5, 5, 19, 19, 5) line(19, 5, 5, 19, 5)
		box(4, 4, 16, 16, false, true)
		box(8.5, 8.5, 7, 7, true, true)
	end,
	search = function(box, line)
		box(2, 2, 15, 15, false, true)
		box(5, 5, 9, 9, true, true)
		line(15, 15, 21, 21, 3.5)
	end,
	close = function(box, line)
		line(6, 6, 18, 18, 2.6) line(18, 6, 6, 18, 2.6)
	end,
	minus = function(box, line)
		line(6, 12, 18, 12, 2.6)
	end,
	plus = function(box, line)
		line(6, 12, 18, 12, 2.6) line(12, 6, 12, 18, 2.6)
	end,
	chevron = function(box, line)
		line(6, 15, 12, 9, 2.5) line(12, 9, 18, 15, 2.5)
	end,
}

local function drawIcon(kind, size, color, hole)
	local root = new("Frame", {Size = UDim2.fromOffset(24, 24), BackgroundTransparency = 1})
	root:SetAttribute("NoGlass", true)
	new("UIScale", {Scale = size / 24, Parent = root})
	local z = 1
	local parts = {}
	local function box(x, y, w, h, isHole, rnd)
		z += 1
		local f = new("Frame", {
			Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
			BackgroundColor3 = isHole and hole or color, BorderSizePixel = 0, ZIndex = z, Parent = root,
		})
		if rnd then
			new("UICorner", {CornerRadius = (rnd == true) and UDim.new(0.5, 0) or UDim.new(0, rnd), Parent = f})
		end
		if not isHole then table.insert(parts, f) end
		return f
	end
	local function line(x1, y1, x2, y2, th, isHole)
		z += 1
		local dx, dy = x2 - x1, y2 - y1
		local f = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2),
			Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) + th * 0.6, th),
			Rotation = math.deg(math.atan2(dy, dx)),
			BackgroundColor3 = isHole and hole or color, BorderSizePixel = 0, ZIndex = z, Parent = root,
		}, {corner(1)})
		if not isHole then table.insert(parts, f) end
		return f
	end
	IconDefs[kind](box, line)
	return root, parts
end

-- ikona w kolorze akcentu (zmienia się razem z motywem)
local function accentIcon(kind, size, hole)
	local ic, parts = drawIcon(kind, size, Theme.Accent, hole)
	for _, part in ipairs(parts) do regAccent(part, "BackgroundColor3") end
	return ic
end

---------------------------------------------------------------------
-- OKNO GŁÓWNE
---------------------------------------------------------------------
local gui = new("ScreenGui", {
	Name = "MetroHub", ResetOnSpawn = false, IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui"),
})

-- "win" trzyma okno, cień i obrys — wszystko przesuwa się i skaluje razem
local win = new("Frame", {
	Size = UDim2.fromOffset(WINDOW_W, WINDOW_H), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundTransparency = 1, Visible = false, Parent = gui,
})
local uiScale = new("UIScale", {Scale = Settings.Scale * 0.96, Parent = win})

local shadows = {}
for i = 1, 4 do
	shadows[i] = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 6), Size = UDim2.new(1, i * 6, 1, i * 6),
		BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 1, Parent = win,
	}, {corner(12 + i * 3)})
end

-- CanvasGroup = całe okno (tekst, ikony, przyciski) zanika równo naraz
local main = new("CanvasGroup", {
	Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.Bg, BackgroundTransparency = tr(Settings.Transparency),
	BorderSizePixel = 0, GroupTransparency = 1, ZIndex = 2, Parent = win,
}, {corner(12)})

local outline = new("Frame", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3, Parent = win}, {corner(12)})
local outlineStroke = new("UIStroke", {Color = Theme.Line, Thickness = 1, Transparency = 1, Parent = outline})

-- cień i obrys zanikają dokładnie razem z oknem
main:GetPropertyChangedSignal("GroupTransparency"):Connect(function()
	local fade = main.GroupTransparency
	for i, sh in ipairs(shadows) do
		local base = 0.86 + i * 0.03
		sh.BackgroundTransparency = base + (1 - base) * fade
	end
	outlineStroke.Transparency = 0.3 + 0.7 * fade
end)

-- rozmycie świata pod oknem (styl Blur) — tylko u tego gracza
local blur = Instance.new("BlurEffect")
blur.Name = "MetroHubBlur"
blur.Size = 0
blur.Parent = Lighting

---------------------------------------------------------------------
-- PASEK TYTUŁU
---------------------------------------------------------------------
local titleBar = new("Frame", {Size = UDim2.new(1, 0, 0, TITLE_H), BackgroundTransparency = 1, Parent = main})

regAccent(new("TextLabel", {
	Size = UDim2.fromOffset(32, 32), Position = UDim2.fromOffset(14, 9), BackgroundTransparency = 0.8,
	Text = "M", TextSize = 18, Font = Theme.FontBold, TextColor3 = Theme.Text, Parent = titleBar,
}, {corner(8)}), "BackgroundColor3")

new("TextLabel", {
	Size = UDim2.fromOffset(120, 20), Position = UDim2.fromOffset(56, 8), BackgroundTransparency = 1,
	Text = "Metro Hub", TextXAlignment = Enum.TextXAlignment.Left, Font = Theme.FontBold,
	TextSize = 17, TextColor3 = Theme.Text, Parent = titleBar,
})
new("TextLabel", {
	Size = UDim2.fromOffset(300, 14), Position = UDim2.fromOffset(56, 29), BackgroundTransparency = 1,
	Text = player.DisplayName, TextXAlignment = Enum.TextXAlignment.Left,
	Font = Theme.Font, TextSize = 12, TextColor3 = Theme.SubText, Parent = titleBar,
})
local verBadge = regAccent(new("TextLabel", {
	Size = UDim2.fromOffset(42, 22), Position = UDim2.fromOffset(150, 8), Text = "v1.0",
	Font = Theme.FontBold, TextSize = 12, Parent = titleBar,
}, {corner(11)}), "BackgroundColor3")
regOn(verBadge, "TextColor3")

-- przyciski: rysowane ikony (font Gotham nie ma znaku ✕)
local function titleBtn(kinds, x)
	local b = new("TextButton", {
		Size = UDim2.fromOffset(32, 32), Position = UDim2.new(1, x, 0, 9), BackgroundColor3 = Theme.Item,
		BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 5, Parent = titleBar,
	}, {corner(8)})
	local icons = {}
	for i, k in ipairs(kinds) do
		local ic = accentIcon(k, 20, Theme.Bg)
		ic.Position = UDim2.fromOffset(6, 6)
		ic.Visible = (i == 1)
		ic.Parent = b
		icons[k] = ic
	end
	local sc = new("UIScale", {Parent = b})
	b.MouseEnter:Connect(function() tween(b, 0.15, {BackgroundTransparency = 0.2}) end)
	b.MouseLeave:Connect(function() tween(b, 0.15, {BackgroundTransparency = 1}); tween(sc, 0.1, {Scale = 1}) end)
	b.MouseButton1Down:Connect(function() tween(sc, 0.08, {Scale = 0.9}) end)
	b.MouseButton1Up:Connect(function() tween(sc, 0.12, {Scale = 1}) end)
	return b, icons
end
local closeBtn = titleBtn({"close"}, -44)
local minBtn, minIcons = titleBtn({"minus", "plus"}, -80)

-- delikatna linia akcentu pod paskiem
do
	local line = regAccent(new("Frame", {
		Size = UDim2.new(1, -28, 0, 1), Position = UDim2.new(0, 14, 0, TITLE_H - 1), BorderSizePixel = 0, Parent = titleBar,
	}), "BackgroundColor3")
	new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.55), NumberSequenceKeypoint.new(1, 1),
		}),
		Parent = line,
	})
end

-- przeciąganie okna (nie łapie kliknięć w przyciski)
local function overTitleButton(pos)
	for _, b in ipairs({closeBtn, minBtn}) do
		local a, sz = b.AbsolutePosition, b.AbsoluteSize
		if pos.X >= a.X and pos.X <= a.X + sz.X and pos.Y >= a.Y and pos.Y <= a.Y + sz.Y then return true end
	end
	return false
end
do
	local dragging, startInput, startPos
	titleBar.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			if overTitleButton(i.Position) then return end
			dragging, startInput, startPos = true, i.Position, win.Position
			i.Changed:Connect(function()
				if i.UserInputState == Enum.UserInputState.End then dragging = false end
			end)
		end
	end)
	UserInputService.InputChanged:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - startInput
			win.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
end

---------------------------------------------------------------------
-- WNĘTRZE OKNA ("body" chowa się przy minimalizacji)
---------------------------------------------------------------------
local body = new("CanvasGroup", {
	Size = UDim2.new(1, 0, 0, WINDOW_H - TITLE_H), Position = UDim2.fromOffset(0, TITLE_H),
	BackgroundTransparency = 1, BorderSizePixel = 0, Parent = main,
})

-- wyszukiwarka
local searchFrame = new("Frame", {
	Size = UDim2.fromOffset(160, 36), Position = UDim2.fromOffset(10, 6), BackgroundColor3 = Theme.Item, Parent = body,
}, {corner(8)})
local searchStroke = new("UIStroke", {Color = Theme.Line, Thickness = 1, Transparency = 0.4, Parent = searchFrame})
do
	local si = drawIcon("search", 16, Theme.SubText, Theme.Item)
	si.Position = UDim2.fromOffset(10, 10)
	si.Parent = searchFrame
end
local searchBox = new("TextBox", {
	Size = UDim2.new(1, -40, 1, 0), Position = UDim2.fromOffset(34, 0), BackgroundTransparency = 1,
	PlaceholderText = "Szukaj", PlaceholderColor3 = Theme.SubText, Text = "", TextColor3 = Theme.Text,
	TextXAlignment = Enum.TextXAlignment.Left, Font = Theme.Font, TextSize = 14, ClearTextOnFocus = false, Parent = searchFrame,
})
searchBox.Focused:Connect(function() tween(searchStroke, 0.15, {Color = Theme.Accent, Transparency = 0}) end)
searchBox.FocusLost:Connect(function() tween(searchStroke, 0.15, {Color = Theme.Line, Transparency = 0.4}) end)

local sidebar = new("Frame", {
	Size = UDim2.new(0, 160, 1, -110), Position = UDim2.fromOffset(10, 50),
	BackgroundTransparency = 1, Parent = body,
}, {list(4)})

local content = new("Frame", {
	Size = UDim2.new(1, -186, 1, -16), Position = UDim2.fromOffset(176, 6),
	BackgroundColor3 = Theme.Panel, BackgroundTransparency = 0.35, Parent = body,
}, {corner(10)})

-- profil na dole
do
	local p = new("Frame", {Size = UDim2.fromOffset(160, 46), Position = UDim2.new(0, 10, 1, -56), BackgroundTransparency = 1, Parent = body})
	local img = new("ImageLabel", {Size = UDim2.fromOffset(38, 38), Position = UDim2.fromOffset(2, 4), BackgroundColor3 = Theme.Item, Parent = p}, {corner(19)})
	task.spawn(function()
		local ok, t = pcall(function()
			return Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
		end)
		if ok then img.Image = t end
	end)
	new("TextLabel", {Size = UDim2.new(1, -50, 0, 18), Position = UDim2.fromOffset(48, 6), BackgroundTransparency = 1, Text = player.DisplayName,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Font = Theme.FontBold, TextSize = 13, TextColor3 = Theme.Text, Parent = p})
	new("TextLabel", {Size = UDim2.new(1, -50, 0, 14), Position = UDim2.fromOffset(48, 24), BackgroundTransparency = 1, Text = "@" .. player.Name,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Font = Theme.Font, TextSize = 11, TextColor3 = Theme.SubText, Parent = p})
end

---------------------------------------------------------------------
-- ZAKŁADKI
---------------------------------------------------------------------
local tabs, currentTab = {}, nil
local function selectTab(name)
	if currentTab == name then return end
	currentTab = name
	for n, t in pairs(tabs) do
		local on = (n == name)
		tween(t.button, 0.2, {BackgroundTransparency = on and tr(0.05) or 1})
		tween(t.label, 0.2, {TextColor3 = on and Theme.Text or Theme.SubText})
		tween(t.ind, 0.25, {Size = UDim2.fromOffset(3, on and 18 or 0)})
		if on then
			t.page.Visible = true
			t.page.Position = UDim2.fromOffset(0, 12)
			TweenService:Create(t.page, fadeIn, {Position = UDim2.fromOffset(0, 0)}):Play()
		else
			t.page.Visible = false
		end
	end
end

local function makeTab(name, iconKind, order)
	local btn = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = Theme.Item, BackgroundTransparency = 1,
		Text = "", AutoButtonColor = false, LayoutOrder = order, Parent = sidebar,
	}, {corner(8)})
	btn:SetAttribute("NoGlass", true)
	local ind = regAccent(new("Frame", {
		Size = UDim2.fromOffset(3, 0), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
		BorderSizePixel = 0, Parent = btn,
	}, {corner(2)}), "BackgroundColor3")
	local ic = accentIcon(iconKind, 18, Theme.Bg)
	ic.Position = UDim2.fromOffset(12, 10)
	ic.Parent = btn
	local lbl = new("TextLabel", {
		Size = UDim2.new(1, -44, 1, 0), Position = UDim2.fromOffset(40, 0), BackgroundTransparency = 1,
		Text = name, TextXAlignment = Enum.TextXAlignment.Left, Font = Theme.Font, TextSize = 14,
		TextColor3 = Theme.SubText, Parent = btn,
	})
	local page = new("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 3, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Visible = false, Parent = content,
	}, {pad(12), list(10)})
	regAccent(page, "ScrollBarImageColor3")
	btn.MouseEnter:Connect(function() if currentTab ~= name then tween(btn, 0.15, {BackgroundTransparency = tr(0.6)}) end end)
	btn.MouseLeave:Connect(function() if currentTab ~= name then tween(btn, 0.15, {BackgroundTransparency = 1}) end end)
	btn.MouseButton1Click:Connect(function() selectTab(name) end)
	tabs[name] = {button = btn, label = lbl, page = page, ind = ind}
	return page
end

---------------------------------------------------------------------
-- KOMPONENTY
---------------------------------------------------------------------
local allSections = {}
local function section(page, title, order, iconKind)
	local s = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Theme.Item,
		BackgroundTransparency = 0.25, LayoutOrder = order or 0, Parent = page,
	}, {corner(10), pad(12), list(10), stroke(0.6)})

	-- nagłówek: klik = zwiń / rozwiń
	local header = new("TextButton", {Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, Text = "", LayoutOrder = -100, Parent = s})
	local x = 0
	if iconKind then
		local ic = accentIcon(iconKind, 20, Theme.Item)
		ic.Position = UDim2.fromOffset(0, 2)
		ic.Parent = header
		x = 30
	end
	new("TextLabel", {
		Size = UDim2.new(1, -x - 30, 1, 0), Position = UDim2.fromOffset(x, 0), BackgroundTransparency = 1, Text = title,
		TextXAlignment = Enum.TextXAlignment.Left, Font = Theme.FontBold, TextSize = 16, TextColor3 = Theme.Text, Parent = header,
	})
	local chevHolder = new("Frame", {Size = UDim2.fromOffset(20, 20), Position = UDim2.new(1, -20, 0, 2), BackgroundTransparency = 1, Parent = header})
	drawIcon("chevron", 20, Theme.SubText, Theme.Item).Parent = chevHolder

	local inner = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = s,
	}, {list(8)})

	local open = true
	header.MouseButton1Click:Connect(function()
		open = not open
		tween(chevHolder, 0.2, {Rotation = open and 0 or 180})
		inner.Visible = open
	end)
	header.MouseEnter:Connect(function() tween(s, 0.15, {BackgroundTransparency = tr(0.12)}) end)
	header.MouseLeave:Connect(function() tween(s, 0.15, {BackgroundTransparency = tr(0.25)}) end)

	table.insert(allSections, {frame = s, title = title:lower(), page = page})
	return inner
end

-- filtrowanie wyszukiwarką
searchBox:GetPropertyChangedSignal("Text"):Connect(function()
	local q = searchBox.Text:lower()
	local firstHit
	for _, sec in ipairs(allSections) do
		local hit = (q == "") or (sec.title:find(q, 1, true) ~= nil)
		sec.frame.Visible = hit
		if hit and q ~= "" and not firstHit then firstHit = sec.page end
	end
	if firstHit and tabs[currentTab] then
		local currentHasHit = false
		for _, sec in ipairs(allSections) do
			if sec.page == tabs[currentTab].page and sec.frame.Visible then currentHasHit = true break end
		end
		if not currentHasHit then
			for n, t in pairs(tabs) do if t.page == firstHit then selectTab(n) break end end
		end
	end
end)

-- powiadomienia (prawy dolny róg)
local toastHolder = new("Frame", {
	Size = UDim2.fromOffset(260, 400), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -16),
	BackgroundTransparency = 1, Parent = gui,
}, {new("UIListLayout", {Padding = UDim.new(0, 8), VerticalAlignment = Enum.VerticalAlignment.Bottom, SortOrder = Enum.SortOrder.LayoutOrder})})
local toastCount = 0
local function notify(title, text)
	toastCount += 1
	local slot = new("Frame", {Size = UDim2.fromOffset(260, 58), BackgroundTransparency = 1, LayoutOrder = toastCount, Parent = toastHolder})
	local card = new("CanvasGroup", {
		Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(24, 0), BackgroundColor3 = Theme.Bg,
		BackgroundTransparency = 0.05, GroupTransparency = 1, Parent = slot,
	}, {corner(10)})
	regAccent(new("Frame", {Size = UDim2.new(0, 3, 1, -16), Position = UDim2.fromOffset(8, 8), BorderSizePixel = 0, Parent = card}, {corner(2)}), "BackgroundColor3")
	new("TextLabel", {Size = UDim2.new(1, -30, 0, 18), Position = UDim2.fromOffset(20, 10), BackgroundTransparency = 1, Text = title,
		TextXAlignment = Enum.TextXAlignment.Left, Font = Theme.FontBold, TextSize = 14, TextColor3 = Theme.Text, Parent = card})
	new("TextLabel", {Size = UDim2.new(1, -30, 0, 16), Position = UDim2.fromOffset(20, 30), BackgroundTransparency = 1, Text = text,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Font = Theme.Font, TextSize = 12,
		TextColor3 = Theme.SubText, Parent = card})
	TweenService:Create(card, fadeIn, {Position = UDim2.fromOffset(0, 0), GroupTransparency = 0}):Play()
	task.delay(3, function()
		TweenService:Create(card, fadeOut, {Position = UDim2.fromOffset(24, 0), GroupTransparency = 1}):Play()
		task.wait(0.2)
		slot:Destroy()
	end)
end

local function label(parent, text, order)
	return new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, Text = text, LayoutOrder = order or 0,
		TextXAlignment = Enum.TextXAlignment.Left, Font = Theme.Font, TextSize = 13, TextColor3 = Theme.SubText, Parent = parent,
	})
end

local function button(parent, text, cb, order)
	local b = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = Theme.Button, Text = text, LayoutOrder = order or 0,
		Font = Theme.FontBold, TextSize = 14, TextColor3 = Theme.ButtonText, AutoButtonColor = false, Parent = parent,
	}, {corner(8)})
	local sc = new("UIScale", {Parent = b})
	b.MouseEnter:Connect(function() tween(b, 0.15, {BackgroundColor3 = Theme.ButtonHover}) end)
	b.MouseLeave:Connect(function() tween(b, 0.15, {BackgroundColor3 = Theme.Button}); tween(sc, 0.1, {Scale = 1}) end)
	b.MouseButton1Down:Connect(function() tween(sc, 0.08, {Scale = 0.97}) end)
	b.MouseButton1Up:Connect(function() tween(sc, 0.12, {Scale = 1}) end)
	b.MouseButton1Click:Connect(cb)
	return b
end

local function toggle(parent, text, default, cb, order)
	local state = default
	local row = new("TextButton", {Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1, Text = "", LayoutOrder = order or 0, Parent = parent})
	new("TextLabel", {Size = UDim2.new(1, -50, 1, 0), BackgroundTransparency = 1, Text = text, TextXAlignment = Enum.TextXAlignment.Left,
		Font = Theme.Font, TextSize = 13, TextColor3 = Theme.Text, Parent = row})
	local track = new("Frame", {Size = UDim2.fromOffset(40, 20), Position = UDim2.new(1, -40, 0.5, -10), BackgroundColor3 = Theme.Panel, Parent = row}, {corner(10)})
	local fill = regAccent(new("Frame", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = track}, {corner(10)}), "BackgroundColor3")
	local knob = new("Frame", {Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(2, 2), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 2, Parent = track}, {corner(8)})
	local function render()
		local info = TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		TweenService:Create(knob, info, {Position = UDim2.fromOffset(state and 22 or 2, 2)}):Play()
		TweenService:Create(fill, info, {BackgroundTransparency = state and 0 or 1}):Play()
	end
	row.MouseButton1Click:Connect(function() state = not state; render(); cb(state) end)
	render()
	if state then cb(state) end
end

local function slider(parent, text, min, max, default, step, cb, order)
	local holder = new("Frame", {Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, LayoutOrder = order or 0, Parent = parent})
	new("TextLabel", {Size = UDim2.new(1, -60, 0, 16), BackgroundTransparency = 1, Text = text, TextXAlignment = Enum.TextXAlignment.Left,
		Font = Theme.Font, TextSize = 13, TextColor3 = Theme.Text, Parent = holder})
	local valLbl = new("TextLabel", {Size = UDim2.new(0, 60, 0, 16), Position = UDim2.new(1, -60, 0, 0), BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Right, Font = Theme.FontBold, TextSize = 13, TextColor3 = Theme.SubText, Parent = holder})
	local bar = new("TextButton", {Size = UDim2.new(1, 0, 0, 8), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(0, 30),
		BackgroundColor3 = Theme.Panel, Text = "", AutoButtonColor = false, Parent = holder}, {corner(4)})
	local fill = regAccent(new("Frame", {Size = UDim2.fromScale(0, 1), BorderSizePixel = 0, Parent = bar}, {corner(4)}), "BackgroundColor3")
	local knob = new("Frame", {Size = UDim2.fromOffset(14, 14), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5),
		BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 2, Parent = bar}, {corner(7)})
	local knobScale = new("UIScale", {Parent = knob})
	local knobStroke = regAccent(new("UIStroke", {Thickness = 2, Transparency = 1, Parent = knob}), "Color")
	local dragging = false

	local function set(v, fire, instant)
		v = math.clamp(math.floor(v / step + 0.5) * step, min, max)
		local a = (v - min) / (max - min)
		-- pasek i kółko płynnie jadą w lewo / prawo
		local info = TweenInfo.new(instant and 0 or (dragging and 0.08 or 0.25), Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		TweenService:Create(fill, info, {Size = UDim2.fromScale(a, 1)}):Play()
		TweenService:Create(knob, info, {Position = UDim2.fromScale(a, 0.5)}):Play()
		valLbl.Text = (step < 1) and string.format("%.2f", v) or tostring(round(v))
		if fire then cb(v) end
	end
	local function grab(on)
		TweenService:Create(knobScale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = on and 1.3 or 1}):Play()
		tween(knobStroke, 0.15, {Transparency = on and 0 or 1})
	end
	local function fromX(px)
		local a = math.clamp((px - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
		set(min + a * (max - min), true)
	end
	bar.MouseEnter:Connect(function() if not dragging then tween(knobScale, 0.15, {Scale = 1.12}) end end)
	bar.MouseLeave:Connect(function() if not dragging then tween(knobScale, 0.15, {Scale = 1}) end end)
	bar.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			grab(true)
			fromX(i.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			fromX(i.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			grab(false)
		end
	end)
	set(default, false, true)
end

local function textbox(parent, placeholder, order)
	local tb = new("TextBox", {
		Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = Theme.Panel, PlaceholderText = placeholder, Text = "",
		PlaceholderColor3 = Theme.SubText, TextColor3 = Theme.Text, Font = Theme.Font, TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, LayoutOrder = order or 0, Parent = parent,
	}, {corner(8), new("UIPadding", {PaddingLeft = UDim.new(0, 12)})})
	local st = new("UIStroke", {Color = Theme.Line, Thickness = 1, Transparency = 0.5,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = tb})
	tb.Focused:Connect(function() tween(st, 0.15, {Color = Theme.Accent, Transparency = 0}) end)
	tb.FocusLost:Connect(function() tween(st, 0.15, {Color = Theme.Line, Transparency = 0.5}) end)
	return tb
end

local function colorRow(parent, colors, order, onPick)
	local row = new("Frame", {Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1, LayoutOrder = order, Parent = parent},
		{new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8)})})
	local strokes = {}
	for i, c in ipairs(colors) do
		local b = new("TextButton", {Size = UDim2.fromOffset(26, 26), BackgroundColor3 = c, Text = "", AutoButtonColor = false, Parent = row}, {corner(13)})
		strokes[i] = new("UIStroke", {Color = Color3.new(1, 1, 1), Thickness = 2, Transparency = (i == 1) and 0 or 1, Parent = b})
		b.MouseButton1Click:Connect(function()
			for j, s in ipairs(strokes) do tween(s, 0.15, {Transparency = (j == i) and 0 or 1}) end
			onPick(c)
		end)
	end
end

local function getRoot()
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end

local COLORS = {
	Color3.fromRGB(230, 40, 70), Color3.fromRGB(255, 170, 40), Color3.fromRGB(80, 200, 120),
	Color3.fromRGB(60, 150, 255), Color3.fromRGB(170, 90, 255), Color3.fromRGB(255, 255, 255),
}

---------------------------------------------------------------------
-- ZAKŁADKA: WAYPOINTS
---------------------------------------------------------------------
local wpPage = makeTab("Waypoints", "pinSolid", 1)

local ICONS = {"home", "mansion", "bank", "museum", "shop", "hospital", "gas", "garage", "park", "flag", "target", "pin", "warning"}
local ICON_NAMES = {
	home = "Dom", mansion = "Willa", bank = "Bank", museum = "Muzeum", shop = "Sklep", hospital = "Szpital",
	gas = "Stacja", garage = "Garaż", park = "Park", flag = "Baza", target = "Arena", pin = "Punkt", warning = "Uwaga",
}

local markerFolder = Instance.new("Folder")
markerFolder.Name = "MetroHub_Waypoints"
markerFolder.Parent = workspace

local waypoints = {}
local selectedIcon  = ICONS[1]
local selectedColor = COLORS[1]

local createSec = section(wpPage, "Nowy waypoint", 1, "pin")
local nameBox = textbox(createSec, "Nazwa waypointa...", 1)

local iconTitle = label(createSec, "Ikonka: " .. ICON_NAMES[selectedIcon], 2)
local iconGrid = new("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 3, Parent = createSec},
	{new("UIGridLayout", {CellSize = UDim2.fromOffset(36, 36), CellPadding = UDim2.fromOffset(6, 6)})})
local iconStrokes = {}
for _, ic in ipairs(ICONS) do
	local b = new("TextButton", {BackgroundColor3 = Theme.Panel, Text = "", AutoButtonColor = false, Parent = iconGrid}, {corner(8)})
	local icon = drawIcon(ic, 20, Theme.Text, Theme.Panel)
	icon.Position = UDim2.fromOffset(8, 8)
	icon.Parent = b
	iconStrokes[ic] = regAccent(new("UIStroke", {Thickness = 2, Transparency = (ic == selectedIcon) and 0 or 1, Parent = b}), "Color")
	b.MouseButton1Click:Connect(function()
		selectedIcon = ic
		iconTitle.Text = "Ikonka: " .. ICON_NAMES[ic]
		for k, s in pairs(iconStrokes) do tween(s, 0.15, {Transparency = (k == ic) and 0 or 1}) end
	end)
end

label(createSec, "Kolor", 4)
colorRow(createSec, COLORS, 5, function(c) selectedColor = c end)

local listSec = section(wpPage, "Twoje waypointy", 2, "flag")
local emptyLbl = label(listSec, "Brak waypointów — dodaj pierwszy powyżej.", 1)

local function removeWaypoint(wp)
	for i, w in ipairs(waypoints) do
		if w == wp then table.remove(waypoints, i) break end
	end
	if wp.part then wp.part:Destroy() end
	if wp.row then wp.row:Destroy() end
	emptyLbl.Visible = (#waypoints == 0)
end

local function addWaypoint(name, icon, color, pos)
	local wp = {name = name, icon = icon, color = color, pos = pos, visible = true}

	-- marker w świecie (widzi go tylko ten gracz)
	local part = new("Part", {
		Name = name, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
		Transparency = 1, Size = Vector3.new(1, 1, 1), Position = pos, Parent = markerFolder,
	})
	local bb = new("BillboardGui", {
		Size = UDim2.fromOffset(170, 96), StudsOffset = Vector3.new(0, 4, 0), AlwaysOnTop = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, MaxDistance = Settings.MarkerMaxDist, LightInfluence = 0, Parent = part,
	})
	local bbScale = new("UIScale", {Scale = 0, Parent = bb})
	TweenService:Create(bbScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = Settings.MarkerSize}):Play()

	new("Frame", {Size = UDim2.fromOffset(12, 12), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 40),
		Rotation = 45, BackgroundColor3 = color, BorderSizePixel = 0, Parent = bb})
	local badge = new("Frame", {Size = UDim2.fromOffset(42, 42), Position = UDim2.new(0.5, -21, 0, 0), BackgroundColor3 = color, Parent = bb},
		{corner(21), new("UIStroke", {Color = Color3.new(1, 1, 1), Thickness = 2})})
	local bIcon = drawIcon(icon, 26, Color3.new(1, 1, 1), color)
	bIcon.Position = UDim2.fromOffset(8, 8)
	bIcon.Parent = badge
	local pill = new("Frame", {Size = UDim2.fromOffset(0, 0), AutomaticSize = Enum.AutomaticSize.XY, AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 52), BackgroundColor3 = Theme.Bg, BackgroundTransparency = 0.2, Parent = bb},
		{corner(10), new("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3)}),
		new("UIListLayout", {HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder})})
	new("TextLabel", {Size = UDim2.fromOffset(0, 16), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, Text = name, LayoutOrder = 1,
		TextColor3 = Color3.new(1, 1, 1), Font = Theme.FontBold, TextSize = 14, Parent = pill})
	local distLbl = new("TextLabel", {Size = UDim2.fromOffset(0, 14), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, Text = "", LayoutOrder = 2,
		TextColor3 = Theme.SubText, Font = Theme.Font, TextSize = 12, Parent = pill})
	wp.part, wp.billboard, wp.distLbl, wp.bbScale = part, bb, distLbl, bbScale

	-- wiersz na liście
	local row = new("CanvasGroup", {Size = UDim2.new(1, 0, 0, 48), BackgroundColor3 = Theme.Panel, GroupTransparency = 1,
		BackgroundTransparency = tr(0), LayoutOrder = 10 + #waypoints, Parent = listSec}, {corner(8)})
	row:SetAttribute("BaseT", 0)
	new("Frame", {Size = UDim2.new(0, 4, 1, -14), Position = UDim2.fromOffset(6, 7), BackgroundColor3 = color, BorderSizePixel = 0, Parent = row}, {corner(2)})
	local iconBg = new("Frame", {Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(16, 7), BackgroundColor3 = Theme.Item, Parent = row}, {corner(8)})
	local ri = drawIcon(icon, 22, color, Theme.Item)
	ri.Position = UDim2.fromOffset(6, 6)
	ri.Parent = iconBg
	new("TextLabel", {Size = UDim2.new(1, -180, 0, 18), Position = UDim2.fromOffset(60, 7), BackgroundTransparency = 1, Text = name,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Font = Theme.FontBold, TextSize = 13, TextColor3 = Theme.Text, Parent = row})
	wp.rowInfo = new("TextLabel", {Size = UDim2.new(1, -180, 0, 14), Position = UDim2.fromOffset(60, 26), BackgroundTransparency = 1,
		Text = string.format("%.0f, %.0f, %.0f", pos.X, pos.Y, pos.Z), TextXAlignment = Enum.TextXAlignment.Left,
		Font = Theme.Font, TextSize = 11, TextColor3 = Theme.SubText, Parent = row})

	local eye = new("TextButton", {Size = UDim2.fromOffset(60, 28), Position = UDim2.new(1, -104, 0.5, -14), BackgroundColor3 = Theme.Item,
		Text = "Ukryj", TextSize = 12, Font = Theme.FontBold, TextColor3 = Theme.Text, AutoButtonColor = false, Parent = row}, {corner(6)})
	eye.MouseButton1Click:Connect(function()
		wp.visible = not wp.visible
		eye.Text = wp.visible and "Ukryj" or "Pokaż"
		tween(eye, 0.15, {TextTransparency = wp.visible and 0 or 0.4})
		if wp.visible then
			bb.Enabled = true
			TweenService:Create(bbScale, fadeIn, {Scale = Settings.MarkerSize}):Play()
		else
			TweenService:Create(bbScale, fadeOut, {Scale = 0}):Play()
			task.delay(0.2, function() if not wp.visible then bb.Enabled = false end end)
		end
	end)
	local del = regAccent(new("TextButton", {Size = UDim2.fromOffset(34, 28), Position = UDim2.new(1, -40, 0.5, -14),
		Text = "", AutoButtonColor = false, Parent = row}, {corner(6)}), "BackgroundColor3")
	local x, xParts = drawIcon("close", 16, Theme.OnAccent, Theme.Accent)
	for _, part in ipairs(xParts) do regOn(part, "BackgroundColor3") end
	x.Position = UDim2.fromOffset(9, 6)
	x.Parent = del
	del.MouseButton1Click:Connect(function()
		TweenService:Create(row, fadeOut, {GroupTransparency = 1}):Play()
		TweenService:Create(bbScale, fadeOut, {Scale = 0}):Play()
		task.delay(0.2, function() removeWaypoint(wp) end)
	end)
	row.MouseEnter:Connect(function() tween(row, 0.12, {BackgroundColor3 = Theme.Item}) end)
	row.MouseLeave:Connect(function() tween(row, 0.12, {BackgroundColor3 = Theme.Panel}) end)
	TweenService:Create(row, fadeIn, {GroupTransparency = 0}):Play()

	wp.row = row
	table.insert(waypoints, wp)
	emptyLbl.Visible = false
end

button(createSec, "+ Dodaj w mojej pozycji", function()
	local root = getRoot()
	if not root then return end
	local name = nameBox.Text
	if name == "" then name = ICON_NAMES[selectedIcon] .. " " .. (#waypoints + 1) end
	addWaypoint(name, selectedIcon, selectedColor, root.Position)
	nameBox.Text = ""
	notify("Dodano waypoint", name)
end, 6)

local wpOptions = section(wpPage, "Opcje markerów", 3, "gear")
toggle(wpOptions, "Pokaż wszystkie markery", true, function(v)
	markerFolder.Parent = v and workspace or nil
end, 1)
slider(wpOptions, "Zasięg widoczności (studs)", 100, 10000, Settings.MarkerMaxDist, 100, function(v)
	Settings.MarkerMaxDist = v
	for _, w in ipairs(waypoints) do w.billboard.MaxDistance = v end
end, 2)
slider(wpOptions, "Rozmiar markerów", 0.5, 2, Settings.MarkerSize, 0.05, function(v)
	Settings.MarkerSize = v
	for _, w in ipairs(waypoints) do if w.visible then w.bbScale.Scale = v end end
end, 3)
button(wpOptions, "Usuń wszystkie waypointy", function()
	for i = #waypoints, 1, -1 do removeWaypoint(waypoints[i]) end
end, 4)

-- odległość do waypointów
do
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.1 then return end
		acc = 0
		local root = getRoot()
		if not root then return end
		for _, w in ipairs(waypoints) do
			local txt = tostring(round((root.Position - w.pos).Magnitude)) .. "m"
			w.distLbl.Text = txt
			w.rowInfo.Text = string.format("%.0f, %.0f, %.0f  •  %s", w.pos.X, w.pos.Y, w.pos.Z, txt)
		end
	end)
end

---------------------------------------------------------------------
-- ZAKŁADKA: BATTLE  (własny celownik + statystyki sesji)
---------------------------------------------------------------------
local battlePage = makeTab("Battle", "swords", 2)

local Cross = {Size = 8, Gap = 4, Thickness = 2, Dot = true, Color = Color3.new(1, 1, 1)}
local crossRoot = new("Frame", {
	Size = UDim2.fromOffset(0, 0), Position = UDim2.fromScale(0.5, 0.5),
	BackgroundTransparency = 1, Visible = false, Parent = gui,
})
local crossLines = {}
for i = 1, 4 do
	crossLines[i] = new("Frame", {BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Parent = crossRoot})
end
local crossDot = new("Frame", {BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Parent = crossRoot}, {corner(4)})

local function renderCross()
	local s, g, t = Cross.Size, Cross.Gap, Cross.Thickness
	local off = g + s / 2
	local data = {
		{UDim2.fromOffset(t, s), UDim2.fromOffset(0, -off)},
		{UDim2.fromOffset(t, s), UDim2.fromOffset(0, off)},
		{UDim2.fromOffset(s, t), UDim2.fromOffset(-off, 0)},
		{UDim2.fromOffset(s, t), UDim2.fromOffset(off, 0)},
	}
	for i, l in ipairs(crossLines) do
		l.Size, l.Position, l.BackgroundColor3 = data[i][1], data[i][2], Cross.Color
	end
	crossDot.Size = UDim2.fromOffset(t + 1, t + 1)
	crossDot.BackgroundColor3 = Cross.Color
	crossDot.Visible = Cross.Dot
end
renderCross()

local crossSec = section(battlePage, "Celownik", 1, "target")
toggle(crossSec, "Własny celownik na środku ekranu", false, function(v) crossRoot.Visible = v end, 1)
toggle(crossSec, "Kropka w środku", true, function(v) Cross.Dot = v; renderCross() end, 2)
slider(crossSec, "Długość linii", 2, 30, Cross.Size, 1, function(v) Cross.Size = v; renderCross() end, 3)
slider(crossSec, "Odstęp od środka", 0, 20, Cross.Gap, 1, function(v) Cross.Gap = v; renderCross() end, 4)
slider(crossSec, "Grubość", 1, 6, Cross.Thickness, 1, function(v) Cross.Thickness = v; renderCross() end, 5)
label(crossSec, "Kolor celownika", 6)
colorRow(crossSec, {Color3.new(1, 1, 1), COLORS[1], COLORS[2], COLORS[3], COLORS[4], COLORS[5]}, 7, function(c) Cross.Color = c; renderCross() end)

local statSec = section(battlePage, "Statystyki sesji", 2, "hospital")
local hpLbl  = label(statSec, "Zdrowie: -", 1)
local hpBar  = new("Frame", {Size = UDim2.new(1, 0, 0, 8), BackgroundColor3 = Theme.Panel, LayoutOrder = 2, Parent = statSec}, {corner(4)})
local hpFill = regAccent(new("Frame", {Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, Parent = hpBar}, {corner(4)}), "BackgroundColor3")
local deathLbl = label(statSec, "Śmierci: 0", 3)
local aliveLbl = label(statSec, "Czas życia: 0s", 4)
local bestLbl  = label(statSec, "Najdłużej przeżyte: 0s", 5)

local deaths, aliveSince, best = 0, os.clock(), 0
local function hookCharacter(char)
	aliveSince = os.clock()
	local hum = char:WaitForChild("Humanoid", 10)
	if not hum then return end
	hum.Died:Connect(function()
		deaths += 1
		best = math.max(best, os.clock() - aliveSince)
		deathLbl.Text = "Śmierci: " .. deaths
		bestLbl.Text = "Najdłużej przeżyte: " .. round(best) .. "s"
	end)
end
if player.Character then task.spawn(hookCharacter, player.Character) end
player.CharacterAdded:Connect(hookCharacter)

task.spawn(function()
	while gui.Parent do
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then
			hpLbl.Text = "Zdrowie: " .. round(hum.Health) .. " / " .. round(hum.MaxHealth)
			TweenService:Create(hpFill, fadeIn, {Size = UDim2.fromScale(math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1), 1)}):Play()
			aliveLbl.Text = "Czas życia: " .. round(os.clock() - aliveSince) .. "s"
		end
		task.wait(0.2)
	end
end)

---------------------------------------------------------------------
-- ZAKŁADKA: MISC
---------------------------------------------------------------------
local miscPage = makeTab("Misc", "grid", 3)

-- HUD na ekranie (koordy / kierunek / FPS / ping)
local HUD = {coords = false, dir = false, fps = false, ping = false, scale = 1}
local AXIS = {X = Color3.fromRGB(240, 85, 95), Y = Color3.fromRGB(95, 215, 130), Z = Color3.fromRGB(85, 160, 255)}
local GOOD, MID, BAD = Color3.fromRGB(95, 215, 130), Color3.fromRGB(250, 190, 70), Color3.fromRGB(240, 85, 95)

local hud = new("CanvasGroup", {
	Size = UDim2.fromOffset(240, 0), AutomaticSize = Enum.AutomaticSize.Y, Position = UDim2.fromOffset(16, 70),
	BackgroundColor3 = Theme.Bg, BackgroundTransparency = 0.12, GroupTransparency = 1, Visible = false, Parent = gui,
}, {corner(12)})
local hudScale = new("UIScale", {Scale = 0.96, Parent = hud})
regAccent(new("Frame", {Size = UDim2.new(1, -28, 0, 2), Position = UDim2.fromOffset(14, 0), BorderSizePixel = 0, Parent = hud}, {corner(1)}), "BackgroundColor3")
local hudInner = new("Frame", {
	Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = hud,
}, {pad(10), list(6)})

-- nagłówek HUD (za niego przeciągasz)
local hudHeader = new("TextButton", {Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, LayoutOrder = 0, Parent = hudInner})
do
	local ic = accentIcon("pinSolid", 14, Theme.Bg)
	ic.Position = UDim2.fromOffset(0, 2)
	ic.Parent = hudHeader
	new("TextLabel", {Size = UDim2.new(1, -40, 1, 0), Position = UDim2.fromOffset(20, 0), BackgroundTransparency = 1, Text = "METRO HUD",
		TextXAlignment = Enum.TextXAlignment.Left, Font = Theme.FontBold, TextSize = 12, TextColor3 = Theme.SubText, Parent = hudHeader})
	regAccent(new("Frame", {Size = UDim2.fromOffset(7, 7), Position = UDim2.new(1, -8, 0.5, -3), Parent = hudHeader}, {corner(4)}), "BackgroundColor3")

	local dragging, startInput, startPos
	hudHeader.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging, startInput, startPos = true, i.Position, hud.Position
			i.Changed:Connect(function()
				if i.UserInputState == Enum.UserInputState.End then dragging = false end
			end)
		end
	end)
	UserInputService.InputChanged:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - startInput
			hud.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
end

-- „chipy” X / Y / Z
local function coordChips(parent, order, bg)
	local row = new("Frame", {Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, LayoutOrder = order, Parent = parent},
		{new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder})})
	local vals = {}
	for i, axis in ipairs({"X", "Y", "Z"}) do
		local c = new("Frame", {Size = UDim2.new(1 / 3, -4, 1, 0), BackgroundColor3 = bg, LayoutOrder = i, Parent = row}, {corner(7)})
		new("Frame", {Size = UDim2.new(0, 3, 1, -12), Position = UDim2.fromOffset(5, 6), BackgroundColor3 = AXIS[axis], BorderSizePixel = 0, Parent = c}, {corner(2)})
		new("TextLabel", {Size = UDim2.fromOffset(12, 30), Position = UDim2.fromOffset(12, 0), BackgroundTransparency = 1, Text = axis,
			Font = Theme.FontBold, TextSize = 12, TextColor3 = AXIS[axis], Parent = c})
		vals[axis] = new("TextLabel", {Size = UDim2.new(1, -30, 1, 0), Position = UDim2.fromOffset(26, 0), BackgroundTransparency = 1, Text = "0",
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Font = Enum.Font.Code, TextSize = 14,
			TextColor3 = Theme.Text, Parent = c})
	end
	return row, vals
end

local function statRow(order, title)
	local row = new("Frame", {Size = UDim2.new(1, 0, 0, 22), BackgroundColor3 = Theme.Item, BackgroundTransparency = 0.3,
		LayoutOrder = order, Visible = false, Parent = hudInner}, {corner(6)})
	new("TextLabel", {Size = UDim2.new(0.5, 0, 1, 0), Position = UDim2.fromOffset(8, 0), BackgroundTransparency = 1, Text = title,
		TextXAlignment = Enum.TextXAlignment.Left, Font = Theme.Font, TextSize = 13, TextColor3 = Theme.SubText, Parent = row})
	local v = new("TextLabel", {Size = UDim2.new(0.5, -8, 1, 0), Position = UDim2.new(0.5, 0, 0, 0), BackgroundTransparency = 1, Text = "-",
		TextXAlignment = Enum.TextXAlignment.Right, Font = Theme.FontBold, TextSize = 13, TextColor3 = Theme.Text, Parent = row})
	return row, v
end

local hudCoordRow, hudXYZ = coordChips(hudInner, 1, Theme.Item)
hudCoordRow.Visible = false
local dirRow, dirVal   = statRow(2, "Kierunek")
local fpsRow, fpsVal   = statRow(3, "FPS")
local pingRow, pingVal = statRow(4, "Ping")

local hudShown = false
local function refreshHud()
	hudCoordRow.Visible = HUD.coords
	dirRow.Visible  = HUD.dir
	fpsRow.Visible  = HUD.fps
	pingRow.Visible = HUD.ping
	local any = HUD.coords or HUD.dir or HUD.fps or HUD.ping
	if any and not hudShown then
		hudShown = true
		hud.Visible = true
		hudScale.Scale = HUD.scale * 0.96
		TweenService:Create(hud, fadeIn, {GroupTransparency = 0}):Play()
		TweenService:Create(hudScale, fadeIn, {Scale = HUD.scale}):Play()
	elseif not any and hudShown then
		hudShown = false
		TweenService:Create(hud, fadeOut, {GroupTransparency = 1}):Play()
		TweenService:Create(hudScale, fadeOut, {Scale = HUD.scale * 0.96}):Play()
		task.delay(0.2, function() if not hudShown then hud.Visible = false end end)
	end
end

local coordSec = section(miscPage, "Współrzędne", 1, "pin")
local _, tabXYZ = coordChips(coordSec, 1, Theme.Panel)
toggle(coordSec, "Pokaż współrzędne na ekranie", false, function(v) HUD.coords = v; refreshHud() end, 2)
toggle(coordSec, "Pokaż kierunek (kompas)", false, function(v) HUD.dir = v; refreshHud() end, 3)

local perfSec = section(miscPage, "Wydajność", 2, "grid")
toggle(perfSec, "Licznik FPS", false, function(v) HUD.fps = v; refreshHud() end, 1)
toggle(perfSec, "Ping", false, function(v) HUD.ping = v; refreshHud() end, 2)
slider(perfSec, "Skala HUD", 0.7, 1.5, HUD.scale, 0.05, function(v)
	HUD.scale = v
	if hudShown then hudScale.Scale = v end
end, 3)

local camSec = section(miscPage, "Kamera", 3, "search")
slider(camSec, "Pole widzenia (FOV)", 50, 120, round(workspace.CurrentCamera.FieldOfView), 1, function(v)
	workspace.CurrentCamera.FieldOfView = v
end, 1)

local DIRS = {"N", "NE", "E", "SE", "S", "SW", "W", "NW"}
do
	local frames, t = 0, 0
	RunService.RenderStepped:Connect(function(dt)
		frames += 1
		t += dt
		local root = getRoot()
		if root then
			local p = root.Position
			for _, axis in ipairs({"X", "Y", "Z"}) do
				local txt = tostring(round(p[axis]))
				hudXYZ[axis].Text = txt
				tabXYZ[axis].Text = txt
			end
		end
		if HUD.dir then
			local look = workspace.CurrentCamera.CFrame.LookVector
			local h = (math.deg(math.atan2(look.X, -look.Z)) + 360) % 360
			dirVal.Text = DIRS[math.floor((h + 22.5) / 45) % 8 + 1] .. "  " .. round(h) .. "°"
		end
		if t >= 0.5 then
			local fps = round(frames / t)
			fpsVal.Text = tostring(fps)
			fpsVal.TextColor3 = fps >= 55 and GOOD or (fps >= 30 and MID or BAD)
			local ok, ping = pcall(function() return player:GetNetworkPing() end)
			if ok and ping then
				local ms = round(ping * 1000)
				pingVal.Text = ms .. " ms"
				pingVal.TextColor3 = ms < 80 and GOOD or (ms < 160 and MID or BAD)
			else
				pingVal.Text = "?"
			end
			frames, t = 0, 0
		end
	end)
end

---------------------------------------------------------------------
-- ZAKŁADKA: SETTINGS
---------------------------------------------------------------------
local setPage = makeTab("Settings", "sliders", 4)

local shown = false -- czy okno jest otwarte

-- Zmiana motywu: podmienia kolory starego motywu na nowe we wszystkich elementach
local COLOR_PROPS = {"BackgroundColor3", "TextColor3", "PlaceholderColor3", "ScrollBarImageColor3"}
local function recolor(obj, old, newT)
	local props = obj:IsA("UIStroke") and {"Color"} or (obj:IsA("GuiObject") and COLOR_PROPS or nil)
	if not props then return end
	for _, prop in ipairs(props) do
		local ok, val = pcall(function() return obj[prop] end)
		if ok and typeof(val) == "Color3" then
			for _, k in ipairs(THEME_KEYS) do
				if val == old[k] then obj[prop] = newT[k] break end
			end
		end
	end
end

-- przezroczystość paneli pod styl Blur (zapamiętuje bazową wartość)
local function hasFlag(obj, flag)
	while obj and obj ~= gui do
		if obj:GetAttribute(flag) then return true end
		obj = obj.Parent
	end
	return false
end

local function applyGlass()
	for _, obj in ipairs(main:GetDescendants()) do
		if obj:IsA("GuiObject") and not obj:IsA("ScrollingFrame") and not hasFlag(obj, "NoGlass") then
			local base = obj:GetAttribute("BaseT")
			if base == nil and obj.BackgroundTransparency < 1
				and (obj.BackgroundColor3 == Theme.Panel or obj.BackgroundColor3 == Theme.Item) then
				base = obj.BackgroundTransparency
				obj:SetAttribute("BaseT", base)
			end
			if base ~= nil then obj.BackgroundTransparency = tr(base) end
		end
	end
	main.BackgroundTransparency = tr(Settings.Transparency)
	if currentTab and tabs[currentTab] then tabs[currentTab].button.BackgroundTransparency = tr(0.05) end
	if shown then TweenService:Create(blur, fadeIn, {Size = Settings.Blur and 14 or 0}):Play() end
end

local themeCards = {}
local styleLabels
local function applyTheme(name)
	if name == Theme.Name then return end
	local old = {}
	for _, k in ipairs(THEME_KEYS) do old[k] = Theme[k] end
	local newT = THEMES[name]
	for _, obj in ipairs(gui:GetDescendants()) do
		if not hasFlag(obj, "NoTheme") then recolor(obj, old, newT) end
	end
	for _, obj in ipairs(markerFolder:GetDescendants()) do recolor(obj, old, newT) end
	for _, k in ipairs(THEME_KEYS) do Theme[k] = newT[k] end
	Theme.Name = name
	setAccent(newT.Accent)
	for _, p in ipairs(onAccentObjects) do
		if p[1] and p[1].Parent then p[1][p[2]] = newT.OnAccent end
	end
	for n, card in pairs(themeCards) do tween(card, 0.15, {Transparency = (n == name) and 0 or 1}) end
	if styleLabels then
		styleLabels.Normal.TextColor3 = Settings.Blur and Theme.SubText or Theme.OnAccent
		styleLabels.Blur.TextColor3 = Settings.Blur and Theme.OnAccent or Theme.SubText
	end
	applyGlass()
end

local themeSec = section(setPage, "Motyw", 0, "grid")
do
	local grid = new("Frame", {Size = UDim2.new(1, 0, 0, 74), BackgroundTransparency = 1, LayoutOrder = 1, Parent = themeSec},
		{new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder})})
	for i, name in ipairs({"Metro", "Black", "White"}) do
		local t = THEMES[name]
		local card = new("TextButton", {Size = UDim2.new(1 / 3, -6, 1, 0), BackgroundColor3 = t.Bg, Text = "", AutoButtonColor = false,
			LayoutOrder = i, Parent = grid}, {corner(8)})
		card:SetAttribute("NoTheme", true)
		card:SetAttribute("NoGlass", true)
		new("UIStroke", {Color = t.Line, Thickness = 1, Parent = card})
		-- mini podgląd: panel, pasek akcentu, tekst
		new("Frame", {Size = UDim2.new(1, -16, 0, 26), Position = UDim2.fromOffset(8, 8), BackgroundColor3 = t.Panel, Parent = card}, {corner(5)})
		new("Frame", {Size = UDim2.fromOffset(3, 14), Position = UDim2.fromOffset(14, 14), BackgroundColor3 = t.Accent, BorderSizePixel = 0, Parent = card}, {corner(2)})
		new("Frame", {Size = UDim2.new(0.45, 0, 0, 4), Position = UDim2.fromOffset(22, 15), BackgroundColor3 = t.Text, BorderSizePixel = 0, Parent = card}, {corner(2)})
		new("Frame", {Size = UDim2.new(0.3, 0, 0, 4), Position = UDim2.fromOffset(22, 23), BackgroundColor3 = t.SubText, BorderSizePixel = 0, Parent = card}, {corner(2)})
		new("TextLabel", {Size = UDim2.new(1, -16, 0, 18), Position = UDim2.new(0, 8, 1, -26), BackgroundTransparency = 1, Text = name,
			TextXAlignment = Enum.TextXAlignment.Left, Font = Theme.FontBold, TextSize = 13, TextColor3 = t.Text, Parent = card})
		local sel = regAccent(new("UIStroke", {Thickness = 2, Transparency = (name == Theme.Name) and 0 or 1, Parent = card}), "Color")
		themeCards[name] = sel
		card.MouseButton1Click:Connect(function() applyTheme(name) end)
	end
end

local styleSec = section(setPage, "Styl", 0, "sliders")
label(styleSec, "Działa z każdym motywem: przezroczyste panele jak szkło + rozmyty świat za oknem.", 1).TextWrapped = true
-- wybór stylu: Normal / Blur (przesuwany wskaźnik pod wybraną opcją)
do
	local seg = new("Frame", {Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = Theme.Panel, LayoutOrder = 2, Parent = styleSec}, {corner(8)})
	local pill = regAccent(new("Frame", {Size = UDim2.new(0.5, -6, 1, -6), Position = UDim2.fromOffset(3, 3), BorderSizePixel = 0, Parent = seg}, {corner(6)}), "BackgroundColor3")
	pill:SetAttribute("NoGlass", true)
	local labels = {}
	for i, name in ipairs({"Normal", "Blur"}) do
		local b = new("TextButton", {Size = UDim2.fromScale(0.5, 1), Position = UDim2.fromScale((i - 1) * 0.5, 0), BackgroundTransparency = 1,
			Text = name, Font = Theme.FontBold, TextSize = 13, AutoButtonColor = false, ZIndex = 2, Parent = seg})
		labels[name] = b
		b.MouseButton1Click:Connect(function()
			local blurOn = (name == "Blur")
			if blurOn == Settings.Blur then return end
			Settings.Blur = blurOn
			TweenService:Create(pill, fadeIn, {Position = blurOn and UDim2.new(0.5, 3, 0, 3) or UDim2.fromOffset(3, 3)}):Play()
			tween(labels.Normal, 0.2, {TextColor3 = blurOn and Theme.SubText or Theme.OnAccent})
			tween(labels.Blur, 0.2, {TextColor3 = blurOn and Theme.OnAccent or Theme.SubText})
			applyGlass()
		end)
	end
	labels.Normal.TextColor3 = Theme.OnAccent -- Normal wybrany na start
	labels.Blur.TextColor3 = Theme.SubText
	styleLabels = labels -- applyTheme odświeża ich kolory
end

local lookSec = section(setPage, "Wygląd", 1, "grid")
label(lookSec, "Kolor akcentu", 1)
colorRow(lookSec, COLORS, 2, setAccent)
slider(lookSec, "Przezroczystość tła", 0, 0.8, Settings.Transparency, 0.02, function(v)
	Settings.Transparency = v
	main.BackgroundTransparency = tr(v)
end, 3)
slider(lookSec, "Skala GUI", 0.6, 1.4, Settings.Scale, 0.05, function(v)
	Settings.Scale = v
	uiScale.Scale = v
end, 4)

local keySec = section(setPage, "Sterowanie", 2, "gear")
local keyBtn
local waitingForKey = false
keyBtn = button(keySec, "Klawisz GUI: " .. Settings.ToggleKey.Name, function()
	waitingForKey = true
	keyBtn.Text = "Naciśnij klawisz..."
end, 1)

local otherSec = section(setPage, "Inne", 3, "warning")
button(otherSec, "Wyśrodkuj okno", function()
	TweenService:Create(win, fadeIn, {Position = UDim2.fromScale(0.5, 0.5)}):Play()
end, 1)
button(otherSec, "Zamknij Metro Hub całkowicie", function()
	markerFolder:Destroy()
	blur:Destroy()
	gui:Destroy()
end, 2)

---------------------------------------------------------------------
-- POKAŻ / UKRYJ / MINIMALIZUJ
---------------------------------------------------------------------
-- przycisk "M" (pojawia się, gdy okno jest schowane)
local openBtn = regAccent(new("TextButton", {
	Size = UDim2.fromOffset(44, 44), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 38, 1, -38),
	Text = "M", Font = Theme.FontBold, TextSize = 18,
	BackgroundTransparency = 1, TextTransparency = 1, AutoButtonColor = false, Visible = false, Parent = gui,
}, {corner(12)}), "BackgroundColor3")
regOn(openBtn, "TextColor3")
local openScale = new("UIScale", {Scale = 0.8, Parent = openBtn})

local function setOpenBtn(v)
	if v then
		openBtn.Visible = true
		TweenService:Create(openBtn, fadeIn, {BackgroundTransparency = 0, TextTransparency = 0}):Play()
		TweenService:Create(openScale, fadeIn, {Scale = 1}):Play()
	else
		TweenService:Create(openBtn, fadeOut, {BackgroundTransparency = 1, TextTransparency = 1}):Play()
		TweenService:Create(openScale, fadeOut, {Scale = 0.8}):Play()
		task.delay(0.2, function() if shown then openBtn.Visible = false end end)
	end
end

local function setVisible(v)
	if v == shown then return end
	shown = v
	if v then
		win.Visible = true
		TweenService:Create(main, fadeIn, {GroupTransparency = 0}):Play()
		TweenService:Create(uiScale, fadeIn, {Scale = Settings.Scale}):Play()
	else
		TweenService:Create(main, fadeOut, {GroupTransparency = 1}):Play()
		TweenService:Create(uiScale, fadeOut, {Scale = Settings.Scale * 0.96}):Play()
		task.delay(0.2, function() if not shown then win.Visible = false end end)
	end
	TweenService:Create(blur, v and fadeIn or fadeOut, {Size = (v and Settings.Blur) and 14 or 0}):Play()
	setOpenBtn(not v)
end

openBtn.MouseEnter:Connect(function() if not shown then tween(openScale, 0.15, {Scale = 1.06}) end end)
openBtn.MouseLeave:Connect(function() if not shown then tween(openScale, 0.15, {Scale = 1}) end end)
openBtn.MouseButton1Click:Connect(function() setVisible(true) end)
closeBtn.MouseButton1Click:Connect(function()
	setVisible(false)
	notify("Metro Hub schowany", Settings.ToggleKey.Name .. " albo przycisk M, żeby otworzyć")
end)

-- minimalizacja: zostaje sam pasek tytułu, góra okna stoi w miejscu
local minimized = false
minBtn.MouseButton1Click:Connect(function()
	minimized = not minimized
	minIcons.minus.Visible = not minimized
	minIcons.plus.Visible = minimized
	local info = TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	local shift = (WINDOW_H - TITLE_H) / 2 * (minimized and -1 or 1)
	local p = win.Position
	local target = UDim2.new(p.X.Scale, p.X.Offset, p.Y.Scale, p.Y.Offset + shift)
	if minimized then
		TweenService:Create(body, fadeOut, {GroupTransparency = 1}):Play()
		task.delay(0.1, function()
			TweenService:Create(win, info, {Size = UDim2.fromOffset(WINDOW_W, TITLE_H), Position = target}):Play()
		end)
		task.delay(0.45, function() if minimized then body.Visible = false end end)
	else
		body.Visible = true
		TweenService:Create(win, info, {Size = UDim2.fromOffset(WINDOW_W, WINDOW_H), Position = target}):Play()
		task.delay(0.15, function() TweenService:Create(body, fadeIn, {GroupTransparency = 0}):Play() end)
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
	if waitingForKey then
		waitingForKey = false
		Settings.ToggleKey = input.KeyCode
		keyBtn.Text = "Klawisz GUI: " .. input.KeyCode.Name
		return
	end
	if processed then return end
	if input.KeyCode == Settings.ToggleKey then setVisible(not shown) end
end)

selectTab("Waypoints")
setVisible(true)
notify("Metro Hub", "Załadowano  •  " .. Settings.ToggleKey.Name .. " = pokaż / ukryj")
