--!strict
-- 📱 Parody phone operating systems (Config.PhoneOS, testing server first): every brand
-- has its own look and boot screen, like the real ones – only with parody names:
--   Samsong  -> Two UI      (One UI)      Appel     -> youOS       (iOS)
--   Xiaomy   -> SuperOS     (HyperOS)     Poko      -> SuperOS     (HyperOS, POKO)
--   Goggle   -> Androyd 16  (Pixel)       Something -> Something OS (Nothing OS)
--   Fairfone -> /u/OS       (/e/OS)       NVDR      -> NVDR OS (own boot video)

export type OS = {
	id: string,
	name: string, -- shown in the boot screen and in Settings
	version: string,
	iconRound: number, -- icon corner as a share of its size (0.5 = circle)
	iconMono: boolean?, -- monochrome icons (Something OS)
	cutout: string, -- "island" (pill) | "punch" (hole) | "notch"
	statusRight: string, -- status bar icons on the right
	clockCenter: boolean?, -- clock in the middle of the status bar
	widget: string?, -- home screen widget: "clock" | "glance" | "dots" | "date"
	search: boolean?, -- search pill above the dock
	card: boolean?, -- the widget sits on a rounded, see-through card (youOS / Two UI)
	dockPanel: boolean?, -- frosted panel behind the dock
	bigTitle: boolean?, -- big app titles (One UI / iOS)
	font: Enum.Font,
	labelColor: Color3,
	accent: Color3?,
}

local PhoneOS = {}

PhoneOS.ById = {
	twoui = {
		id = "twoui",
		name = "Two UI",
		version = "9",
		iconRound = 0.36,
		cutout = "punch",
		statusRight = "5G ▂▄▆█ 87%",
		widget = "date",
		card = true,
		bigTitle = true,
		font = Enum.Font.GothamMedium,
		labelColor = Color3.new(1, 1, 1),
	},
	youos = {
		id = "youos",
		name = "youOS",
		version = "26",
		iconRound = 0.24,
		cutout = "island",
		statusRight = "▂▄▆█ 5G ▭",
		widget = "clock",
		card = true,
		search = true,
		dockPanel = true,
		bigTitle = true,
		font = Enum.Font.GothamBold,
		labelColor = Color3.new(1, 1, 1),
	},
	superos = {
		id = "superos",
		name = "SuperOS",
		version = "3",
		iconRound = 0.3,
		cutout = "punch",
		statusRight = "5G ▂▄▆█ 87",
		widget = "clock",
		font = Enum.Font.Gotham,
		labelColor = Color3.new(1, 1, 1),
	},
	androyd = {
		id = "androyd",
		name = "Androyd",
		version = "16",
		iconRound = 0.5,
		cutout = "punch",
		statusRight = "5G ▲ ▂▄▆ 87%",
		widget = "glance",
		search = true,
		font = Enum.Font.GothamMedium,
		labelColor = Color3.new(1, 1, 1),
	},
	somethingos = {
		id = "somethingos",
		name = "Something OS",
		version = "4",
		iconRound = 0.5,
		iconMono = true,
		cutout = "punch",
		statusRight = "5G •••• 87",
		widget = "dots",
		font = Enum.Font.Code,
		labelColor = Color3.fromRGB(230, 230, 230),
		accent = Color3.fromRGB(215, 25, 32),
	},
	uos = {
		id = "uos",
		name = "/u/OS",
		version = "3",
		iconRound = 0.5,
		cutout = "punch",
		statusRight = "5G ▂▄▆█ 87%",
		widget = "date",
		search = true,
		font = Enum.Font.GothamMedium,
		labelColor = Color3.new(1, 1, 1),
	},
	nvdros = {
		id = "nvdros",
		name = "NVDR OS",
		version = "1",
		iconRound = 0.3,
		cutout = "punch",
		statusRight = "5G ▂▄▆█ 100%",
		widget = "clock",
		font = Enum.Font.GothamBold,
		labelColor = Color3.fromRGB(57, 255, 20),
		accent = Color3.fromRGB(57, 255, 20),
	},
} :: { [string]: OS }

PhoneOS.ByBrand = {
	Samsong = "twoui",
	Appel = "youos",
	Xiaomy = "superos",
	Poko = "superos",
	Goggle = "androyd",
	Something = "somethingos",
	Fairfone = "uos",
	NVDR = "nvdros",
}

-- the apps in the dock at the bottom of the home screen
PhoneOS.Dock = { "phone", "chatsapp", "navi", "bank" }

function PhoneOS.For(brand: string): OS
	return PhoneOS.ById[PhoneOS.ByBrand[brand] or "androyd"]
end

return PhoneOS
