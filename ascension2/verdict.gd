extends RefCounted

var seconds := 180.0
var coins := 12
var mana := 2
var evidence := false
var testimony := false
var key := false
var blackout := false
var delay := false
var outcome := ""
var secret := false
var ending := ""
var history: Array[String] = []

func elapse(amount: float):
	if outcome != "":
		return
	seconds = maxf(0, seconds - amount)
	if seconds <= 0:
		resolve("dead")

func resolve(value: String):
	outcome = value
	history.append({"dead":"На третьем ударе маг погиб.","free":"Маг оправдан. Площадь требует суда над советом.","escape":"Маг исчез в темноте. Стража ищет сообщника.","paid":"Судья принял деньги. Приговор заменён изгнанием.","risen":"Маг вернулся к жизни, но забыл своё имя.","mercy":"Маг освобождён под поручительство звонаря."}[value])

func choices(id: String) -> Array:
	var a := []
	if id == "ledger" and not evidence:
		a.append(["read","Сверить даты на восковых печатях   ·   20 с"])
	if id == "bell" and outcome == "" and not delay:
		a.append(["delay","Заклинить колесо колокола   ·   +45 с"])
	if id == "witness" and not testimony:
		a.append(["hear","Выслушать звонаря   ·   15 с"])
	if id == "guard" and not key and outcome == "":
		if coins >= 5:
			a.append(["buy","Купить ключ   ·   5 монет"])
		if testimony:
			a.append(["take","Назвать имя пропавшей дочери стражника"])
	if id == "judge" and outcome == "":
		if evidence and testimony:
			a.append(["clear","Прочитать подложный приговор перед толпой"])
		if testimony and delay:
			a.append(["pledge","Потребовать отсрочки под поручительство звонаря"])
		if coins >= 12:
			a.append(["pay","Выкупить жизнь мага   ·   12 монет"])
	if id == "mage":
		if outcome == "" and key and blackout:
			a.append(["release","Открыть кандалы и вывести мага через толпу"])
		if outcome == "dead" and mana >= 1 and not secret:
			a.append(["spirit","Позвать дух и узнать правду   ·   1 искра"])
		if outcome == "dead" and mana >= 2:
			a.append(["raise","Вернуть мага к жизни   ·   2 искры"])
		if outcome in ["free","mercy","risen"] and not secret:
			a.append(["ask","Спросить о голосах под площадью"])
	if id == "bell" and not blackout and mana > 0 and outcome == "":
		a.append(["storm","Призвать грозу и погасить огни   ·   1 искра"])
	if id == "arch" and outcome != "":
		if secret or (testimony and evidence):
			a.append(["truth","Огласить имена пропавших на ступенях совета"])
		a.append(["leave","Покинуть город до рассвета"])
	return a

func act(id: String, action: String) -> bool:
	if ending != "":
		return false
	if not choices(id).any(func(pair): return pair[0] == action):
		return false
	match action:
		"read":
			evidence = true
			history.append("Приговор подписан за день до преступления.")
			elapse(20)
		"hear":
			testimony = true
			history.append("Лена, дочь стражника, жива. Звонарь слышал её голос из склепа.")
			elapse(15)
		"delay":
			delay = true
			seconds += 45
			history.append("Колесо заело. Звонарю придётся тянуть за верёвку вручную.")
		"buy","take":
			key = true
			if action == "buy":
				coins -= 5
			history.append("Ключ в кармане. Чтобы уйти незаметно, погаси свет грозой у колокола.")
		"pay":
			coins -= 12
			resolve("paid")
		"storm":
			blackout = true
			mana -= 1
			history.append("Гроза погасила фонари. Для побега нужен ключ стражника.")
		"release": resolve("escape")
		"clear": resolve("free")
		"pledge": resolve("mercy")
		"raise":
			mana -= 2
			resolve("risen")
		"spirit","ask":
			if action == "spirit":
				mana -= 1
			secret = true
			history.append("«Колокол питают голоса детей. Ищи их под домом совета».")
		"truth","leave": ending = action
	return true

func epilogue() -> String:
	var result = {
	"free":"Судью уводят в цепях. К рассвету на дверях твоей комнаты вырезан знак совета.",
	"paid":"В изгнание маг отправился босиком. Вечером судья заплатил твоими монетами за новый приговор.",
	"mercy":"Звонарь остался в заложниках. Пока маг на свободе, вместо него отвечает старик.",
	"dead":"Место на помосте занял следующий осуждённый. Толпа уже знает, когда надо хлопать.",
	"escape":"Маг ушёл по реке. Стражник взял вину за пропавший ключ на себя.",
	"risen":"Утром маг постучался в собственный дом. Мать узнала его. Он её — нет."}[outcome]
	return result + ("\n\nРодители разобрали мостовую у ратуши. Из темноты под первым камнем донёсся детский кашель." if ending == "truth" else "\n\nЗа спиной снова звонит колокол. Город остаётся со своей тайной.")
