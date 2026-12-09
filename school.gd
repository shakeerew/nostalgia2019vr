extends Node3D
# Школа стоит в городе (за воротами на севере): четыре кабинета по три предмета, физра, столовая, магазин учебников.
# Уроки идут 1 минуту, отвечать можно за партой. Школа открыта всегда, учиться по желанию.
const U = preload("res://u.gd")
const FX = preload("res://fx.gd")
const Models = preload("res://models.gd")
const AT := Vector3(0, 0, -180)
const ROOM_NAMES := ["Кабинет 1: точные науки", "Кабинет 2: гуманитарный", "Кабинет 3: языки и искусство", "Кабинет 4: природа"]
const ROOM_BOOKS := ["book_math", "book_rus", "book_eng", "book_world"]
const LESSON := 60.0
# предмет: [название, кабинет, вопросы [вопрос, правильный, неверный, неверный]]
const SUBJECTS := [
	["Математика", 0, [["7 × 8 = ?", "56", "54", "64"], ["45 + 38 = ?", "83", "73", "85"], ["100 − 37 = ?", "63", "73", "67"], ["72 : 9 = ?", "8", "9", "7"], ["Сторон у треугольника?", "3", "4", "5"], ["6 × 6 = ?", "36", "32", "42"], ["Половина от 90?", "45", "40", "55"], ["15 × 3 = ?", "45", "35", "55"]]],
	["Вероятность и статистика", 0, [["Сколько исходов у монеты?", "2", "3", "1"], ["Сколько граней у кубика?", "6", "4", "8"], ["Среднее для 2 и 4?", "3", "2", "6"], ["Среднее для 1, 2, 3?", "2", "3", "6"], ["Чаще всего в наборе 2, 3, 3, 5?", "3", "2", "5"], ["Вероятность невозможного события?", "0", "1", "2"], ["Вероятность достоверного события?", "1", "0", "100"], ["3 красных шара и 1 синий. Чего больше?", "красных", "синих", "поровну"]]],
	["Информатика", 0, [["Чем вводят текст?", "клавиатурой", "монитором", "колонками"], ["Мышка это...", "устройство ввода", "экран", "принтер"], ["Сколько бит в байте?", "8", "4", "16"], ["«Мозг» компьютера?", "процессор", "монитор", "коврик"], ["Файл .txt это...", "текст", "картинка", "музыка"], ["Wi-Fi это...", "беспроводная сеть", "игра", "браузер"], ["Зачем нужен пароль?", "для защиты", "для красоты", "для игры"]]],
	["Русский язык", 1, [["Как правильно?", "жи-ши с И", "жы-шы с Ы", "как угодно"], ["Что обозначает глагол?", "действие", "предмет", "признак"], ["Как правильно?", "собака", "сабака", "собока"], ["Гласных букв в слове «школа»?", "2", "3", "1"], ["Что в конце вопроса?", "знак ?", "точка", "запятая"], ["«Красный» это...", "прилагательное", "глагол", "существительное"], ["Как правильно?", "чаща", "чящя", "чяща"]]],
	["Литература", 1, [["Кто написал «Сказку о рыбаке и рыбке»?", "Пушкин", "Чехов", "Гоголь"], ["Кто автор «Мойдодыра»?", "Чуковский", "Маршак", "Барто"], ["Кто написал «Муму»?", "Тургенев", "Толстой", "Пушкин"], ["Автор «Каштанки»?", "Чехов", "Лермонтов", "Некрасов"], ["Кто написал «Золотой ключик»?", "А. Толстой", "Пушкин", "Пришвин"], ["Автор «Дяди Стёпы»?", "Михалков", "Чуковский", "Пушкин"], ["«Три медведя» это...", "сказка", "песня", "стихотворение"]]],
	["История", 1, [["Первый космонавт?", "Гагарин", "Титов", "Леонов"], ["В каком году полёт Гагарина?", "1961", "1861", "1991"], ["Кто жил в замках в Средние века?", "рыцари", "динозавры", "космонавты"], ["Что изобрёл Гутенберг?", "печатный станок", "телефон", "паровоз"], ["Пирамиды в Египте строили для...", "фараонов", "рыцарей", "пиратов"], ["Год Победы в Великой Отечественной?", "1945", "1918", "1961"], ["Пётр I был...", "царём", "поэтом", "учёным"]]],
	["Английский", 2, [["Cat это...", "кошка", "собака", "мышь"], ["«Школа» по-английски?", "school", "shop", "house"], ["Red это...", "красный", "синий", "зелёный"], ["«Привет» по-английски?", "hello", "bye", "sorry"], ["Winter это...", "зима", "лето", "весна"], ["Five это...", "пять", "четыре", "девять"], ["«Друг» по-английски?", "friend", "family", "teacher"]]],
	["Музыка", 2, [["Сколько нот в октаве?", "7", "5", "10"], ["У какого инструмента есть клавиши?", "пианино", "барабан", "флейта"], ["Кто написал «Щелкунчика»?", "Чайковский", "Моцарт", "Бах"], ["Кто сочиняет музыку?", "композитор", "художник", "повар"], ["Сколько струн у гитары?", "6", "4", "8"], ["Громко по-музыкальному?", "форте", "пиано", "легато"], ["Самый большой смычковый?", "контрабас", "скрипка", "альт"]]],
	["Физика", 2, [["Вода кипит при...", "100 градусах", "50 градусах", "0 градусах"], ["Лёд это...", "твёрдая вода", "газ", "пар"], ["Что тянет всё к земле?", "гравитация", "ветер", "звук"], ["Единица длины?", "метр", "литр", "килограмм"], ["Что быстрее?", "свет", "звук", "одинаково"], ["Магнит притягивает...", "железо", "дерево", "стекло"], ["Единица массы?", "килограмм", "метр", "секунда"]]],
	["Окружающий мир", 3, [["Столица России?", "Москва", "Казань", "Сочи"], ["Когда лёд тает?", "в тепле", "в мороз", "никогда"], ["Сколько месяцев в году?", "12", "10", "14"], ["Кто даёт молоко?", "корова", "курица", "рыба"], ["Ближайшая к нам звезда?", "Солнце", "Луна", "Марс"], ["Откуда восходит солнце?", "с востока", "с запада", "с севера"], ["Планета, где мы живём?", "Земля", "Венера", "Юпитер"]]],
	["Биология", 3, [["Что растения берут из воздуха?", "углекислый газ", "азот", "гелий"], ["Сколько ног у паука?", "8", "6", "10"], ["Кто делает мёд?", "пчёлы", "осы", "мухи"], ["Какой орган качает кровь?", "сердце", "лёгкие", "желудок"], ["Кто из них млекопитающее?", "кит", "акула", "щука"], ["Зелёный пигмент растений?", "хлорофилл", "гемоглобин", "глюкоза"], ["Чем питаются травоядные?", "растениями", "мясом", "камнями"]]],
	["География", 3, [["Самый большой океан?", "Тихий", "Атлантический", "Северный Ледовитый"], ["Самая высокая гора мира?", "Эверест", "Эльбрус", "Монблан"], ["Сколько океанов на Земле?", "5", "3", "7"], ["Самое глубокое озеро?", "Байкал", "Ладожское", "Онежское"], ["Где находится Сахара?", "в Африке", "в Азии", "в Европе"], ["Столица Франции?", "Париж", "Рим", "Берлин"], ["Самая большая страна?", "Россия", "Китай", "Канада"]]]]

var world: Node3D
var rooms: Array = []
var lesson: Dictionary = {}
var gym: Dictionary = {}
var staff: Array = []

func subjects_of(room: int) -> Array:
	var list := []
	for k in range(SUBJECTS.size()):
		if SUBJECTS[k][1] == room:
			list.append(k)
	return list

func build() -> void:
	_grounds()
	_gate()
	_building()
	for i in range(4):
		_classroom(i, AT + Vector3(-21 + i * 14.0, 0, 0))
	_gym_hall()
	_canteen()
	_book_shop()
	_signpost()

func _grounds() -> void:
	var brick := Color(0.6, 0.45, 0.35)
	for side in [-1.0, 1.0]:
		world.wall(AT + Vector3(36 * side, 3, 0), Vector3(1, 6, 60), brick, "brick")
	world.wall(AT + Vector3(0, 3, -30), Vector3(72, 6, 1), brick, "brick")
	for k in range(8):
		world.tree(AT + Vector3(-31 + k * 9.0, 0, 26), 1.0)

# ворота на южной стороне двора (к городу): створки раздвигаются, когда подходишь
func _gate() -> void:
	var brick := Color(0.6, 0.45, 0.35)
	for side in [-1.0, 1.0]:
		world.wall(AT + Vector3(20.0 * side, 3, 30), Vector3(32, 6, 1), brick, "brick")
		world.wall(AT + Vector3(4.6 * side, 3.3, 30), Vector3(1.2, 6.6, 1.2), Color(0.5, 0.36, 0.28), "brick")
	world.st("box", AT + Vector3(0, 4.7, 30), Vector3(8, 0.5, 1.0), Color(0.5, 0.36, 0.28), false, false, "brick")
	U.text(world, "ШКОЛА № 2019", AT + Vector3(0, 5.6, 30.6), 0.9, Color(1, 0.9, 0.4))
	var leaves := []
	for side in [-1.0, 1.0]:
		var leaf := U.solid(world, AT + Vector3(2.0 * side, 2.1, 30), Vector3(4, 4.2, 0.12))
		U.part(leaf, "box", Vector3(0, 2.0, 0), Vector3(3.9, 0.12, 0.1), Color(0.1, 0.3, 0.22))
		U.part(leaf, "box", Vector3(0, -2.0, 0), Vector3(3.9, 0.12, 0.1), Color(0.1, 0.3, 0.22))
		for k in range(7):
			U.part(leaf, "box", Vector3(-1.8 + k * 0.6, 0, 0), Vector3(0.1, 4.0, 0.1), Color(0.15, 0.45, 0.32))
		leaves.append({"node": leaf, "home": leaf.position.x, "side": side})
	world.doors.append({"center": AT + Vector3(0, 1.0, 30), "leaves": leaves, "open": 0.0, "slide": 3.6})

# указатель на перекрёстке в центре города
func _signpost() -> void:
	var at := Vector3(1.5, 0, -19)
	U.part(world, "box", at + Vector3(0, 1.4, 0), Vector3(0.12, 2.8, 0.12), Color(0.25, 0.25, 0.28))
	U.part(world, "box", at + Vector3(0, 2.6, 0), Vector3(1.9, 0.55, 0.08), Color(0.1, 0.35, 0.7))
	U.text(world, "ШКОЛА ↑ 160 м", at + Vector3(0, 2.6, 0.06), 0.2, Color.WHITE)

func _building() -> void:
	world._room(AT, Vector3(56, 5, 36), Color(0.88, 0.72, 0.45), Color(0.72, 0.6, 0.45), 1.0)
	U.text(world, "ШКОЛА № 2019", AT + Vector3(0, 6.2, 18.4), 1.4, Color(1, 0.9, 0.4))
	var color := Color(0.9, 0.88, 0.8)
	# стены коридора с дверными проёмами в каждую комнату
	_wall_with_doors(-3.0, [-21.0, -7.0, 7.0, 21.0], color)
	_wall_with_doors(3.0, [-16.0, 0.0, 16.0], color)
	for x in [-14.0, 0.0, 14.0]:
		world.wall(AT + Vector3(x, 2.5, -10.5), Vector3(0.2, 5, 15), color)
	for x in [-5.0, 5.0]:
		world.wall(AT + Vector3(x, 2.5, 10.5), Vector3(0.2, 5, 15), color)
	for x in [-21.0, -7.0, 7.0, 21.0]:
		for z in [-10.0, 10.0]:
			world.add_lamp("", AT + Vector3(x, 4.85, z), Vector3(1.6, 0.05, 1.6), 12.0, 0.7)

func _wall_with_doors(z: float, doors: Array, color: Color) -> void:
	var from := -28.0
	for d in doors + [29.5]:
		var to: float = d - 1.5
		if to > from:
			world.wall(AT + Vector3((from + to) / 2, 2.5, z), Vector3(to - from, 5, 0.2), color)
		from = d + 1.5
	for d in doors:
		world.wall(AT + Vector3(d, 4.0, z), Vector3(3.0, 2.0, 0.2), color)

func _person(pos: Vector3, color: Color, role: String, yaw: float) -> Dictionary:
	var g := U.gorilla(world, color, false, true)
	g["root"].position = pos + Vector3(0, 1.05, 0)
	g["root"].rotation.y = yaw
	world.talkers.append({"g": g, "role": role})
	staff.append(g)
	return g

func _classroom(i: int, c: Vector3) -> void:
	U.text(world, ROOM_NAMES[i], c + Vector3(0, 3.4, -2.85), 0.3, Color(0.15, 0.2, 0.45), 180)
	world.st("box", c + Vector3(0, 2.2, -17.75), Vector3(8, 2.4, 0.1), Color(0.08, 0.28, 0.18))
	var board := U.text(world, "", c + Vector3(0, 2.4, -17.6), 0.26)
	_person(c + Vector3(-4.5, 0, -16), Color.from_hsv(0.08 + i * 0.2, 0.5, 0.6), "teacher", PI)
	var answers: Array = [[], [], []]
	for row in range(2):
		for col in range(4):
			var d := c + Vector3(-4.5 + col * 3.0, 0, -9 + row * 2.6)
			world.wall(d + Vector3(0, 0.55, 0), Vector3(1.4, 0.08, 0.7), Color(0.75, 0.55, 0.3), "wood")
			world.st("box", d + Vector3(0, 0.27, 0), Vector3(0.1, 0.54, 0.1), Color(0.3, 0.3, 0.33))
			if row == 0:
				# ответы нажимаются прямо на парте
				var pad := U.node(self, d + Vector3(0, 0.6, 0))
				pad.rotation.x = -PI / 2
				for k in range(3):
					answers[k].append(world.items.button(pad, Vector3(-0.46 + k * 0.46, 0, 0), Vector3(0.42, 0.3, 0.04), Color(0.15, 0.4, 0.75), "—", answer.bind(i, k)))
			elif (col + i) % 3 != 0:
				_person(d + Vector3(0, -0.2, 0.8), Color.from_hsv((row * 4 + col) * 0.12, 0.6, 0.8), "pupil", 0.0)
	var stand := U.node(self, c + Vector3(0, 0.95, -13.5))
	world.st("box", c + Vector3(0, 0.4, -13.6), Vector3(0.2, 0.8, 0.1), Color(0.3, 0.3, 0.33))
	var room := {"center": c + Vector3(0, 0, -10.5), "board": board, "answers": answers, "sub": subjects_of(i)[0]}
	room["subject_button"] = world.items.button(stand, Vector3(0, 0.22, 0), Vector3(1.5, 0.22, 0.08), Color(0.4, 0.3, 0.7), "Предмет", cycle_subject.bind(i))
	world.items.button(stand, Vector3(-0.45, -0.08, 0), Vector3(0.8, 0.22, 0.08), Color(0.15, 0.6, 0.25), "Урок (1 мин)", start.bind(i, false))
	world.items.button(stand, Vector3(0.45, -0.08, 0), Vector3(0.8, 0.22, 0.08), Color(0.75, 0.25, 0.2), "Контрольная", start.bind(i, true))
	rooms.append(room)
	_idle(i)

func _relabel(button: Node3D, words: String, width: float) -> void:
	var label: Label3D = button.get_child(1)
	label.text = words
	label.pixel_size = 0.05 / 64.0
	U.fit(label, width)

func _set_answer(button: Node3D, words: String) -> void:
	_relabel(button, words, 0.38)

func subject_name(i: int) -> String:
	return SUBJECTS[rooms[i]["sub"]][0]

func _idle(i: int) -> void:
	_relabel(rooms[i]["subject_button"], "Предмет: " + subject_name(i), 1.4)
	rooms[i]["board"].text = "%s\nВыбери предмет, нажми «Урок» или «Контрольная»\nи отвечай на парте" % subject_name(i)
	for k in range(3):
		for b in rooms[i]["answers"][k]:
			_set_answer(b, "—")

func cycle_subject(i: int) -> void:
	if not lesson.is_empty():
		return
	var list := subjects_of(i)
	rooms[i]["sub"] = list[(list.find(rooms[i]["sub"]) + 1) % list.size()]
	_idle(i)

func has_book(look: String) -> bool:
	return world.items.grabs.any(func(g): return g["owned"] and g["look"] == look) or world.items.backpack.any(func(g): return g["look"] == look)

func start(i: int, test: bool) -> void:
	if not lesson.is_empty() or not gym.is_empty():
		return
	var queue: Array = SUBJECTS[rooms[i]["sub"]][2].duplicate()
	queue.shuffle()
	lesson = {"room": i, "test": test, "left": LESSON, "queue": queue, "done": 0, "right": 0, "note": "", "options": []}
	FX.play(world, "coin", rooms[i]["center"])
	_question()

func _question() -> void:
	var i: int = lesson["room"]
	var queue: Array = lesson["queue"]
	var q: Array = queue[lesson["done"] % queue.size()]
	var options: Array = [q[1], q[2], q[3]]
	options.shuffle()
	# с учебником один неверный ответ зачёркнут (на контрольной нельзя)
	if not lesson["test"] and has_book(ROOM_BOOKS[i]):
		options[options.find(q[2])] = "—"
	lesson["options"] = options
	lesson["correct"] = q[1]
	lesson["text"] = q[0]
	for k in range(3):
		for b in rooms[i]["answers"][k]:
			_set_answer(b, options[k])
	_show()

func _show() -> void:
	var head := "%s. Контрольная: вопрос %d из 5" % [subject_name(lesson["room"]), lesson["done"] + 1] if lesson["test"] else "%s. Урок" % subject_name(lesson["room"])
	rooms[lesson["room"]]["board"].text = "%s   %d сек\n%s\n%s" % [head, ceili(lesson["left"]), lesson["text"], lesson["note"]]

func answer(i: int, k: int) -> void:
	if lesson.is_empty() or lesson["room"] != i or lesson["options"][k] == "—":
		return
	var ok: bool = lesson["options"][k] == lesson["correct"]
	lesson["done"] += 1
	lesson["right"] += int(ok)
	# на контрольной подсказок нет
	lesson["note"] = "" if lesson["test"] else ("Верно!" if ok else "Нет, это " + lesson["correct"])
	FX.play(world, "coin" if ok or lesson["test"] else "no", rooms[i]["center"])
	if lesson["test"] and lesson["done"] >= 5:
		finish()
	else:
		_question()

static func mark(right: int, total: int) -> int:
	var part := right / float(maxi(total, 1))
	return 5 if part >= 0.9 else (4 if part >= 0.7 else (3 if part >= 0.5 else 2))

func finish() -> void:
	var i: int = lesson["room"]
	var test: bool = lesson["test"]
	var grade := mark(lesson["right"], 5 if test else lesson["done"])
	var pay: int = [0, 0, 0, 100, 200, 300][grade] if test else lesson["right"] * 15
	world.items.money += pay
	var report := "%s: %s окончен%s\nПравильно: %d из %d\nОценка: %d   Награда: %d ₽" % [
		subject_name(i), "Контрольная" if test else "Урок", "а" if test else "", lesson["right"], 5 if test else lesson["done"], grade, pay]
	lesson = {}
	_idle(i)
	rooms[i]["board"].text = report
	FX.play(world, "open", rooms[i]["center"])

func _gym_hall() -> void:
	var c := AT + Vector3(-16.5, 0, 10.5)
	U.text(world, "СПОРТЗАЛ", c + Vector3(0, 4.2, -7.3), 0.5, Color(0.15, 0.2, 0.45))
	world.st("box", c + Vector3(0, 0.04, 0), Vector3(21, 0.02, 13), Color(0.82, 0.55, 0.28), false, false, "wood")
	for x in [-10.8, 10.8]:
		world.st("box", c + Vector3(x, 3.0, 0), Vector3(0.1, 1.0, 1.6), Color.WHITE)
		world.st("cyl", c + Vector3(x * 0.96, 2.7, 0), Vector3(0.6, 0.05, 0.6), Color(1, 0.4, 0.1))
	for k in range(5):
		world.wall(c + Vector3(-6 + k * 3.0, 0.2, 4.5), Vector3(1.2, 0.4, 0.5), Color(0.2, 0.45, 0.85))
	_person(c + Vector3(-8, 0, -5.5), Color(0.8, 0.2, 0.2), "coach", PI)
	var stand := U.node(self, c + Vector3(-5.5, 1.0, -6.0))
	world.items.button(stand, Vector3.ZERO, Vector3(0.9, 0.3, 0.1), Color(0.95, 0.55, 0.1), "Физра (1 мин)", start_gym)
	var label := U.text(world, "Нажми «Физра» и касайся колец", c + Vector3(0, 3.4, -7.3), 0.28)
	var target := U.node(self, c)
	for k in range(10):
		U.part(target, "ball", Vector3(cos(k * TAU / 10) * 0.35, sin(k * TAU / 10) * 0.35, 0), Vector3.ONE * 0.1, Color(1, 0.8, 0.1), true)
	target.visible = false
	gym_parts = {"center": c, "label": label, "target": target}

var gym_parts: Dictionary = {}

func start_gym() -> void:
	if not gym.is_empty() or not lesson.is_empty():
		return
	gym = {"left": LESSON, "score": 0}
	_move_target()

func _move_target() -> void:
	var c: Vector3 = gym_parts["center"]
	gym_parts["target"].position = c + Vector3(randf_range(-9, 9), randf_range(0.7, 1.8), randf_range(-4, 3))
	gym_parts["target"].visible = true

func hit_target() -> void:
	gym["score"] += 1
	FX.play(world, "coin", gym_parts["target"].position)
	_move_target()

func finish_gym() -> void:
	var score: int = gym["score"]
	var grade := 5 if score >= 10 else (4 if score >= 7 else (3 if score >= 4 else 2))
	world.items.money += score * 15
	gym_parts["label"].text = "Физра окончена\nКолец: %d   Оценка: %d   Награда: %d ₽" % [score, grade, score * 15]
	gym_parts["target"].visible = false
	gym = {}

func _canteen() -> void:
	var c := AT + Vector3(16.5, 0, 10.5)
	U.text(world, "СТОЛОВАЯ", c + Vector3(0, 4.2, -7.3), 0.5, Color(0.15, 0.2, 0.45))
	for x in [-6.0, 0.0]:
		for z in [-3.5, 0.5, 4.5]:
			world._table(c + Vector3(x, 0, z))
	var q := c + Vector3(8, 0, 0)
	world.wall(q + Vector3(0, 0.55, 0), Vector3(1.2, 1.1, 6), Color(0.8, 0.82, 0.86))
	U.text(world, "БУФЕТ", q + Vector3(-0.2, 2.6, 0), 0.5, Color(1, 0.85, 0.3), -90)
	world.add_desk("school_buffet", q, Vector3(-1, 0, 0), 1.1, 1.2)
	world.items._stand_at("school_buffet", [["Булочка", 40, "bun"], ["Пицца", 120, "pizza"], ["Сок", 30, "juice"], ["Пончик", 50, "donut"]])
	for k in range(4):
		var food := Models.build(["bun", "donut", "juice", "fruit"][k], self)
		food.position = q + Vector3(0, 1.18, [-2.4, -1.5, 1.5, 2.4][k])

func _book_shop() -> void:
	var q := AT + Vector3(-3.6, 0, 11)
	world.wall(q + Vector3(0, 0.55, 0), Vector3(1.0, 1.1, 3.5), Color(0.55, 0.35, 0.2), "wood")
	U.text(world, "УЧЕБНИКИ", q + Vector3(0.2, 2.6, 0), 0.45, Color(1, 0.9, 0.4), 90)
	world.add_desk("school_books", q, Vector3(1, 0, 0), 1.1, 1.0)
	world.items._stand_at("school_books", [["Точные науки (каб. 1)", 100, "book_math"], ["Гуманитарный (каб. 2)", 100, "book_rus"], ["Языки (каб. 3)", 100, "book_eng"], ["Природа (каб. 4)", 100, "book_world"]])

func _process(delta: float) -> void:
	if world.player == null:
		return
	var open := true
	var near: bool = world.player.global_position.distance_to(AT) < 80.0
	for g in staff:
		g["root"].visible = open and near
	var me: Vector3 = world.player.camera.global_position
	if not lesson.is_empty():
		lesson["left"] -= delta
		# ушёл из класса: урок отменяется без оценки
		if me.distance_to(rooms[lesson["room"]]["center"]) > 14.0:
			var gone: int = lesson["room"]
			lesson = {}
			_idle(gone)
			rooms[gone]["board"].text = "Ты ушёл с урока"
		elif lesson["left"] <= 0.0:
			finish()
		else:
			_show()
	if not gym.is_empty():
		gym["left"] -= delta
		var target: Node3D = gym_parts["target"]
		gym_parts["label"].text = "Физра: %d сек   Колец: %d" % [ceili(gym["left"]), gym["score"]]
		if me.distance_to(target.position) < 0.7 or world.player.hands.any(func(h): return world.player.fingertip(h).distance_to(target.position) < 0.45):
			hit_target()
		if gym["left"] <= 0.0 or me.distance_to(gym_parts["center"]) > 18.0:
			finish_gym()
