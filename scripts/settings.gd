extends Node


signal changed

const SAVE_PATH: = "user://sirrab_settings.json"
const FPS_CHOICES: = [30, 40, 60]

var lang: = "ar"
var fps_cap: = 40
var quality: = 1
var volume: = 0.85
var show_fps: = false
var hero_name: = "سراج"

var theme: Theme
var font_regular: FontFile
var font_bold: FontVariation

var _strings: = {
	"game_title": ["بلاد السراب", "Mirage Lands"], 
	"game_sub": ["عالم مفتوح", "Open World"], 
	"tagline": ["وراء الأفق تبدأ حكايتك", "Beyond the horizon, your story begins"], 
	"new_journey": ["رحلة جديدة", "New Journey"], 
	"continue_journey": ["تكملة الرحلة", "Continue Journey"], 
	"settings": ["الإعدادات", "Settings"], 
	"coop": ["عالم مشترك", "Shared World"], 
	"quit": ["خروج", "Quit"], 
	"resume": ["رجوع للعبة", "Resume"], 
	"main_menu": ["القائمة الرئيسية", "Main Menu"], 
	"lang_btn": ["English", "العربية"], 
	"frame_cap": ["معدل الإطارات", "Frame rate"], 
	"quality": ["جودة الرسوم", "Graphics quality"], 
	"volume": ["الصوت", "Volume"], 
	"show_fps": ["عرض الإطارات", "Show FPS"], 
	"close": ["تم", "Done"], 
	"pause": ["إيقاف", "Paused"], 
	"attack": ["هجوم", "Attack"], 
	"jump": ["وثب", "Jump"], 
	"dash": ["اندفاع", "Dash"], 
	"mount": ["حصان", "Horse"], 
	"interact": ["تفاعل", "Interact"], 
	"talk": ["تحدّث", "Talk"], 
	"coins": ["دينار", "coins"], 
	"level": ["المستوى", "Level"], 
	"quest": ["المهمة", "Quest"], 
	"health": ["الصحة", "Health"], 
	"stamina": ["التحمّل", "Stamina"], 
	"loading": ["جارٍ التحميل…", "Loading…"], 
	"skip": ["تخطّي", "Skip"], 
	"tap_to_skip": ["المس أي مكان للتخطي", "Tap anywhere to skip"], 
	"loading_world": ["بنجهّز العالم…", "Building the world…"], 
	"dead_title": ["سقطتَ في الرمل", "You fell in the sand"], 
	"dead_sub": ["قم من جديد عند البئر", "Rise again at the well"], 
	"respawn": ["قم من جديد", "Rise again"], 
	"boss": ["أمير الرمل", "The Sand Prince"], 
	"won_title": ["انتهت الشريحة الأولى", "Slice one complete"], 
	"won_sub": ["بلدة الغدير صارت لك. المناطق التالية في الطريق.", "Al-Ghadeer is yours. More lands are coming."], 
	"keep_playing": ["كمّل استكشاف", "Keep exploring"], 
	"host": ["استضافة عالم", "Host world"], 
	"join": ["انضمام", "Join"], 
	"ip_hint": ["عنوان صاحب العالم", "Host address"], 
	"net_note": ["لاعبان يظهر كل واحد عند الآخر في نفس العالم.", "Two players see each other in the same world."], 
	"net_wait": ["في انتظار لاعب…", "Waiting for a player…"], 
	"net_fail": ["تعذّر الاتصال", "Connection failed"], 
	"net_offline": ["الشبكة غير متاحة الآن", "Networking unavailable"], 
	"back": ["رجوع", "Back"], 
	"quest1_title": ["نداء البئر", "Call of the Well"], 
	"quest1_obj": ["كلّم حارس البوابة", "Speak to the gate warden"], 
	"quest2_obj": ["اطرد ٥ من قُطّاع الرمل", "Drive off 5 sand raiders"], 
	"quest3_obj": ["اهزم أمير الرمل في الأطلال", "Defeat the Sand Prince at the ruins"], 
	"quest_done": ["رجع البئر آمنًا", "The well is safe again"], 
	"objective_mark": ["الهدف", "Objective"], 
	"mount_hint": ["اقترب من الحصان واضغط «حصان»", "Get near the horse and press Horse"], 
	"tutorial": ["حرّك بالعصا · اضرب بالسيف · اركب الحصان", "Move with the stick · Attack with the sword · Ride the horse"], 
}

func _ready() -> void :
	font_regular = load("res://assets/fonts/Cairo-Regular.ttf")
	font_bold = FontVariation.new()
	font_bold.base_font = font_regular
	font_bold.variation_opentype = {"wght": 700}
	theme = _build_theme()
	load_settings()
	apply()

func _build_theme() -> Theme:
	var t: = Theme.new()
	t.default_font = font_regular
	t.default_font_size = 20
	t.set_font("font", "Label", font_regular)
	t.set_font("font", "Button", font_regular)
	t.set_font_size("font_size", "Button", 22)
	var sb: = StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.08, 0.07, 0.86)
	sb.border_color = Color(0.85, 0.69, 0.38, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	t.set_stylebox("normal", "Button", sb)
	var sbh: = sb.duplicate() as StyleBoxFlat
	sbh.bg_color = Color(0.2, 0.16, 0.11, 0.95)
	sbh.border_color = Color(0.98, 0.83, 0.5, 1.0)
	t.set_stylebox("hover", "Button", sbh)
	t.set_stylebox("pressed", "Button", sbh)
	t.set_color("font_color", "Button", Color(0.96, 0.92, 0.84))
	t.set_color("font_hover_color", "Button", Color(1, 0.95, 0.78))
	t.set_color("font_color", "Label", Color(0.96, 0.93, 0.87))
	return t

func t(key: String) -> String:
	var pair = _strings.get(key, null)
	if pair == null:
		return key
	return pair[0] if lang == "ar" else pair[1]

func is_rtl() -> bool:
	return lang == "ar"

func apply() -> void :
	Engine.max_fps = fps_cap
	var a: = get_node_or_null("/root/Audio")
	if a != null and a.has_method("apply_volume"):
		a.apply_volume(volume)

func set_lang(v: String) -> void :
	lang = v
	save_settings()
	changed.emit()

func set_fps(v: int) -> void :
	fps_cap = v
	Engine.max_fps = v
	save_settings()
	changed.emit()

func set_quality(v: int) -> void :
	quality = clampi(v, 0, 2)
	save_settings()
	changed.emit()

func save_settings() -> void :
	var f: = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"lang": lang, "fps": fps_cap, "quality": quality, 
		"volume": volume, "show_fps": show_fps, 
	}))
	f.close()

func load_settings() -> void :
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f: = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var raw: = f.get_as_text()
	f.close()
	var data = JSON.parse_string(raw)
	if typeof(data) != TYPE_DICTIONARY:
		return
	lang = str(data.get("lang", lang))
	fps_cap = int(data.get("fps", fps_cap))
	quality = int(data.get("quality", quality))
	volume = float(data.get("volume", volume))
	show_fps = bool(data.get("show_fps", show_fps))
