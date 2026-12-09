extends Node3D
# Разговоры с NPC: подойди и нажми A или X. Темы зависят от того, кем работает собеседник.
const U = preload("res://u.gd")
const FX = preload("res://fx.gd")

# роль -> узел -> [варианты реплики NPC, [[ответ игрока, следующий узел]]]; "" закрывает разговор
const TALKS := {
	"passerby": {
		"start": [["Привет! Как дела?", "О, привет! Как ты?"], [["Хорошо, а у тебя?", "good"], ["Так себе...", "bad"], ["Пока!", ""]]],
		"good": [["Тоже отлично! Снег красивый.", "Всё супер, гуляю."], [["Что делал вчера?", "yesterday"], ["Какой сегодня день?", "day"], ["Пока!", ""]]],
		"bad": [["Эх, бывает. Горячая булочка поможет!"], [["Что делал вчера?", "yesterday"], ["Спасибо, пока!", ""]]],
		"yesterday": [["Катался на батутах в ТЦ!", "Смотрел кино и ел пиццу.", "Лепил снеговика во дворе.", "Летал в Москва-Сити."], [["Круто! А сегодня?", "today"], ["Понятно, пока!", ""]]],
		"today": [["Гуляю, а потом домой.", "Может, зайду в IKEA."], [["Хорошего дня!", ""]]],
		"day": [["Сегодня {day}."], [["Что делал вчера?", "yesterday"], ["Пока!", ""]]]},
	"worker": {
		"start": [["Здравствуй! Я на смене.", "Привет! Работы сегодня много."], [["Кем ты работаешь?", "job"], ["Есть работа для меня?", "offer"], ["Удачи!", ""]]],
		"job": [["Чищу снег и таскаю ящики."], [["Тяжело?", "hard"], ["Есть работа для меня?", "offer"], ["Удачи!", ""]]],
		"hard": [["Немного. Зато платят вовремя!"], [["Удачи!", ""]]],
		"offer": [["Щиты «РАБОТА» в городе, грузчик на складе у дороги и курьер в Москва-Сити."], [["Спасибо!", ""]]]},
	"seller": {
		"start": [["Здравствуйте! Что подсказать?", "Добро пожаловать!"], [["Как тут купить?", "how"], ["Как торговля?", "trade"], ["До свидания", ""]]],
		"how": [["Нажмите пальцем на товар на кассе."], [["Спасибо!", ""]]],
		"trade": [["Хорошо, покупателей много!", "Тихо, вы сегодня первый."], [["Понятно. До свидания", ""]]]},
	"teacher": {
		"start": [["Здравствуй! Готов к уроку?"], [["Да, готов", "ready"], ["Будет контрольная?", "test"], ["До свидания", ""]]],
		"ready": [["Отлично. Нажми «Урок» у стойки. Он идёт одну минуту."], [["Хорошо!", ""]]],
		"test": [["Пять вопросов без подсказок. Повтори учебник!"], [["Где взять учебник?", "book"], ["Понял", ""]]],
		"book": [["В вестибюле, у входа в школу."], [["Спасибо!", ""]]]},
	"coach": {
		"start": [["На физкультуру пришёл?"], [["Да! Что делать?", "how"], ["Я просто смотрю", ""]]],
		"how": [["Жми «Физра» и касайся жёлтых колец. Минута!"], [["Побежал!", ""]]]},
	"pupil": {
		"start": [["Привет! Ты новенький?", "Привет! Домашку сделал?"], [["Да, привет!", "chat"], ["Что было вчера?", "yesterday"], ["Пока", ""]]],
		"chat": [["Пошли после уроков на батуты?", "В столовой сегодня пончики!"], [["Давай!", "yes"], ["В другой раз", ""]]],
		"yes": [["Ура! Встретимся в ТЦ."], [["До встречи!", ""]]],
		"yesterday": [["Была физра, мы бегали.", "Писали контрольную. Было сложно!"], [["Ясно, пока!", ""]]]},
	"cook": {
		"start": [["Проголодался? Булочки свежие!"], [["Что вкусное?", "menu"], ["Нет, спасибо", ""]]],
		"menu": [["Пончики разбирают первыми. Выбирай на кассе!"], [["Спасибо!", ""]]]}}

var world: Node3D
var hint: Label3D
var talk: Dictionary = {}
var was_pressed := false

func _ready() -> void:
	hint = U.text(self, "A / X: поговорить", Vector3.ZERO, 0.07, Color(1, 1, 0.6))
	hint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hint.visible = false

func nearest() -> Dictionary:
	var me: Vector3 = world.player.camera.global_position
	var best: Dictionary = {}
	var dist := 2.6
	for t in world.talkers:
		var root: Node3D = t["g"]["root"]
		if root.visible and root.global_position.distance_to(me) < dist:
			dist = root.global_position.distance_to(me)
			best = t
	return best

func open(t: Dictionary) -> void:
	close()
	if t["role"] != "teacher" and t["role"] != "pupil":
		t["g"]["talking"] = true
	var me: Vector3 = world.player.camera.global_position
	var to: Vector3 = t["g"]["root"].global_position - me
	to.y = 0
	var box := U.node(self, me + to.normalized() * 0.75 + Vector3(0, -0.1, 0))
	box.rotation.y = atan2(-to.x, -to.z)
	talk = {"who": t, "box": box, "line": U.text(box, "", Vector3(0, 0.2, 0), 0.055), "buttons": []}
	show_node("start")

func show_node(key: String) -> void:
	if talk.is_empty():
		return
	if key == "":
		close()
		return
	var node: Array = TALKS[talk["who"]["role"]][key]
	var line: String = node[0][randi() % node[0].size()]
	talk["line"].text = line.replace("{day}", world.DAY_NAMES[world.weekday()])
	talk["line"].pixel_size = 0.055 / 64.0
	U.fit(talk["line"], 1.1)
	for b in talk["buttons"]:
		b.visible = false
		b.queue_free()
	talk["buttons"] = []
	for i in range(node[1].size()):
		talk["buttons"].append(world.items.button(talk["box"], Vector3(0, 0.05 - i * 0.13, 0), Vector3(0.62, 0.11, 0.04), Color(0.18, 0.22, 0.32), node[1][i][0], show_node.bind(node[1][i][1])))
	FX.play(world, "click", talk["box"].global_position)

func close() -> void:
	if talk.is_empty():
		return
	talk["who"]["g"]["talking"] = false
	talk["box"].visible = false
	talk["box"].queue_free()
	talk = {}

func _process(_delta: float) -> void:
	if world.player == null:
		return
	if world.items.game != "":
		close()
		hint.visible = false
		return
	var t := nearest()
	hint.visible = talk.is_empty() and not t.is_empty()
	if hint.visible:
		hint.global_position = t["g"]["root"].global_position + Vector3(0, 0.45, 0)
	var pressed: bool = world.player.hands.any(func(h): return h["grip"].is_button_pressed("ax_button"))
	if pressed and not was_pressed and not t.is_empty():
		open(t)
	was_pressed = pressed
	if not talk.is_empty() and talk["box"].global_position.distance_to(world.player.camera.global_position) > 3.0:
		close()
