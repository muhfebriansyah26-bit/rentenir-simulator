class_name Logika
extends RefCounted
# Aturan permainan, dipindahkan dari game lama. Datanya ada di data.json.

var D: Dictionary
var S: Dictionary = {}
const SAVE := "user://rentenir.sav"
const PEPATAH := ["Berat sama dipikul, ringan sama dijinjing.", "Sedikit demi sedikit, lama-lama menjadi bukit.",
	"Besar pasak daripada tiang.", "Di mana bumi dipijak, di situ langit dijunjung.", "Air susu dibalas air tuba.",
	"Gali lubang, tutup lubang.", "Siapa menanam, dia menuai.", "Utang emas boleh dibayar, utang budi dibawa mati.",
	"Bagai lintah darat mengisap darah.", "Hemat pangkal kaya, rajin pangkal pandai."]

# kerja sampingan: jam buka dalam menit, upah untuk hasil 100%
const JOBS := [
	{"id": "kembalian", "tempat": "Warung Bu Marni", "n": "Jaga warung Bu Marni", "d": "Hitung uang kembalian pembeli.", "dari": 360, "sampai": 600, "upah": 60000, "energi": 12, "menit": 60},
	{"id": "karung", "tempat": "Pasar Kampung", "n": "Kuli panggul di pasar", "d": "Angkat karung beras dengan pas.", "dari": 600, "sampai": 840, "upah": 85000, "energi": 25, "menit": 90},
	{"id": "cuci", "tempat": "Cucian Bang Udin", "n": "Cuci motor Bang Udin", "d": "Bersihkan semua noda lumpur.", "dari": 900, "sampai": 1080, "upah": 70000, "energi": 18, "menit": 60},
	{"id": "ronda", "tempat": "Pos Ronda", "n": "Ronda malam", "d": "Ulangi urutan bunyi kentongan.", "dari": 1140, "sampai": 1320, "upah": 90000, "energi": 15, "menit": 60}]

func job(id: String) -> Dictionary:
	for j in JOBS:
		if j.id == id: return j
	return {}

func job_wage(id: String) -> float: return job(id).upah * [1, 3, 8][S.tier]

# kosong berarti boleh bekerja sekarang
func job_block(id: String) -> String:
	var j = job(id)
	if S.used.has("job" + id): return "Sudah dikerjakan hari ini"
	if S.time < j.dari: return "Belum buka"
	if S.time >= j.sampai: return "Sudah tutup"
	if S.energy < j.energi: return "Energi kurang"
	return ""

func job_start(id: String) -> bool:
	if job_block(id) != "": return false
	S.used["job" + id] = 1
	S.energy = maxf(0, S.energy - job(id).energi)
	return true

func job_pay(id: String, score: float) -> String:
	var nilai = clampf(score, 0.0, 1.0)
	var uang = roundf(job_wage(id) * nilai / 500.0) * 500.0
	S.cash += uang
	S.time += job(id).menit
	save()
	if nilai >= 1.0: return "Sempurna! Upah penuh " + rp(uang) + "."
	return "Upah " + rp(uang) + " dari " + rp(job_wage(id)) + ", sesuai hasil kerjamu."

func _init() -> void:
	D = JSON.parse_string(FileAccess.get_file_as_string("res://data.json"))

func rnd(a: float, b: float) -> float: return randf_range(a, b)
func pick(a: Array): return a[randi() % a.size()]
func clamp100(v) -> float: return clampf(roundf(v), 0, 100)
func bulat(v) -> float: return roundf(v / 50000.0) * 50000.0
func rp(v) -> String:
	var a: float = absf(v)
	var s = "-" if v < 0 else ""
	if a >= 1e9: return s + "Rp" + ("%.2f" % (a / 1e9)).replace(".", ",") + " M"
	if a >= 1e6: return s + "Rp" + ("%.2f" % (a / 1e6)).replace(".", ",") + " jt"
	return s + "Rp" + str(int(roundf(a / 1000.0))) + " rb"
func jam(m) -> String: return "%02d.%02d" % [int(m) / 60, int(m) % 60]

# ---------- awal, simpan, muat ----------
func gen_day(prev: String) -> Dictionary:
	var a: String = pick(D.MORNING)
	while a == prev: a = pick(D.MORNING)
	return {"a": a, "b": a if randf() < 0.35 else pick(D.LATER[a]), "at": roundf(rnd(690, 900))}

func fresh() -> void:
	var up = {}
	for u in D.UPG: up[u.id] = 0
	var folk = []
	for i in D.FOLK.size(): folk.append({"i": i, "trust": 60.0, "gone": false, "ask": null, "took": {}})
	S = {"day": 1, "time": 420.0, "cash": 1e6, "heat": 0.0, "rep": 50.0, "rank": 0, "tier": 0, "up": up, "loans": [], "debt": null, "minus": 0,
		"bribes": 0, "over": "", "folk": folk, "story": {"step": 0, "done": false}, "daily": [], "gudang": [], "uid": 0, "used": {}, "tasks": [],
		"guard": false, "today": {"a": "cerah", "b": "berawan", "at": 800}, "tomorrow": gen_day("cerah"), "dosa": 0.0, "st": {}, "done": {},
		"azab": null, "azabN": 0, "petN": 0, "mogok": false, "premanDone": false, "energy": 100.0, "sem": 0, "semDue": 13, "miss": 0, "drop": false,
		"rescued": false, "msgs": [{"from": "Dinda (anak)", "text": "Pak, aku diterima kuliah! Uang semester pertama " + rp(D.TUITION[0]) + ", paling lambat hari ke-13 ya."}]}
	make_asks()
	make_daily()

func save() -> void:
	var f = FileAccess.open(SAVE, FileAccess.WRITE)
	if f: f.store_string(var_to_str(S))

func load_save() -> bool:
	if not FileAccess.file_exists(SAVE): return false
	var v = str_to_var(FileAccess.get_file_as_string(SAVE))
	if not (v is Dictionary) or not v.has("folk"): return false
	S = v
	return true

# ---------- bantuan ----------
func weather_id() -> String: return S.today.a if S.time < S.today.at else S.today.b
func weather() -> Dictionary: return D.WEATHER[weather_id()]
func info(i: int) -> Dictionary:
	var f: Array = D.FOLK[i]
	return {"name": f[0], "job": f[1], "risk": f[2], "item": f[3], "why": f[4]}
func rank() -> Dictionary: return D.RANKS[S.rank]
func here() -> Array: return S.folk.slice(S.tier * 16, S.tier * 16 + 16)
func loan_of(i: int):
	for l in S.loans:
		if l.i == i: return l
	return null
func owe(l) -> float: return roundf(l.amt * (1 + l.rate / 100.0 * (1 + l.late * 0.5)))
func receivable() -> float:
	var a = 0.0
	for l in S.loans: a += l.amt
	return a
func wealth() -> float:
	var g = 0.0
	for x in S.gudang: g += x.v * 0.8
	return S.cash + receivable() + g - (S.debt.pay if S.debt else 0.0)
func daily_cost() -> float: return roundf(rank().cost * [1, 1.2, 1.35, 1.5][S.up.anak])
func rates() -> Array: return [20, 30] if S.up.koperasi else [20, 30, 50]
func stat(k: String, n := 1.0) -> void: S.st[k] = S.st.get(k, 0) + n
func sin_(d: float) -> void: S.dosa = clamp100(S.dosa + d)
func rep(d: float) -> void: S.rep = clamp100(S.rep + d)
func heat(d: float) -> void: S.heat = clamp100(S.heat + d)
func trust(p: Dictionary, d: float) -> void: p.trust = clamp100(p.trust + d)
func msg(from: String, text: String) -> void:
	S.msgs.push_front({"from": from, "text": text})
	if S.msgs.size() > 25: S.msgs.resize(25)
func cut(pct: float, minimum: float) -> float:
	var f: float = maxf(0.0, minf(S.cash, maxf(minimum, bulat(S.cash * pct))))
	S.cash -= f
	return f

# ---------- pinjaman ----------
func new_ask(need) -> Dictionary:
	return {"amt": maxf(100000, bulat(rnd(rank().min, rank().max))), "days": int(rnd(2, 5)), "need": need}

func free_folk() -> Array:
	return here().filter(func(p): return not p.gone and p.ask == null and loan_of(p.i) == null)

func make_asks() -> void:
	for p in S.folk: p.ask = null
	var pool = free_folk()
	var n: int = 4 + S.up.kantor + (1 if S.rep >= 70 else 0) - (1 if S.rep < 20 else 0)
	while n > 0 and pool.size() > 0:
		var p: Dictionary = pool.pop_at(randi() % pool.size())
		var need = null
		if info(p.i).risk < 0.4 and randf() < [0.4, 0.3, 0.25][S.tier]: need = pick(D.NEEDS[S.tier])
		p.ask = new_ask(need)
		n -= 1

func lose(p: Dictionary, why: String) -> String:
	p.gone = true
	p.ask = null
	return info(p.i).name + " " + why

func lend(i: int, rate: int) -> String:
	var p: Dictionary = S.folk[i]
	if p.ask == null: return ""
	var a = info(i)
	var q: Dictionary = p.ask
	if q.amt > S.cash: return "Uang tunaimu tidak cukup."
	var base = 0.0
	if rate == 30: base = 0.3 if p.trust < 45 else 0.06
	if rate == 50: base = (0.45 if a.risk < 0.2 else 0.2) + (0.3 if p.trust < 45 else 0.0)
	var refuse: float = maxf(0.0, base * (0.3 if q.need else 1.0) - S.up.tampil * 0.035)
	p.ask = null
	if randf() < refuse:
		trust(p, -8)
		var m: String = "\"Bunganya kemahalan!\" " + a.name + " menolak."
		return m + " " + lose(p, "pindah ke pesaing.") if p.trust < 25 else m
	S.cash -= q.amt
	S.loans.append({"i": i, "amt": q.amt, "need": q.need != null, "rate": rate, "due": S.day + q.days, "late": 0, "state": "jalan", "remind": 0.0, "since": 0})
	stat("lend")
	stat("amt", q.amt)
	if rate == 20:
		trust(p, 10)
		rep(5 if q.need else 2)
		sin_(-10 if q.need else -2)
		if q.need: stat("berkah")
	if rate == 30:
		trust(p, -5)
		if q.need: sin_(8)
	if rate == 50:
		trust(p, -20)
		rep(-6 if q.need else -2)
		heat(3)
		sin_(22 if q.need else 5)
		if q.need: S.azab = {"at": minf(1260, S.time + rnd(20, 70)), "why": "Kamu mencekik " + a.name + " yang sedang susah."}
	var out: String = a.name + " menerima " + rp(q.amt) + "."
	if q.need and rate == 20: out += " Matanya berkaca-kaca, ia mendoakanmu."
	elif q.need and rate == 50: out += " Ia menerima sambil menahan tangis."
	return out

func settle(l: Dictionary) -> String:
	var p: Dictionary = S.folk[l.i]
	var v = owe(l)
	var n: String = info(l.i).name
	S.cash += v
	S.loans.erase(l)
	stat("paid")
	if p.trust < 25 and not p.gone: return n + " melunasi " + rp(v) + ". " + lose(p, "kapok dan pindah ke pesaing.")
	return n + " melunasi " + rp(v) + "."

func visit_due(i: int) -> String:
	var l = loan_of(i)
	if l == null or l.state != "tempo": return ""
	var a = info(i)
	var extra: float = {20: 0.0, 30: 0.03, 50: 0.12}[int(l.rate)]
	var chance: float = minf(0.85, a.risk + extra + l.late * 0.1 + (S.day - l.due) * 0.12 - (0.02 if S.up.buku == 2 else 0.0) + (0.08 if weather_id() == "badai" else 0.0) - l.remind)
	if randf() < chance:
		l.state = "nunggak"
		l.since = S.day
		return a.name + " belum bisa membayar " + rp(owe(l)) + "."
	return settle(l)

func collect(i: int, how: String) -> String:
	var l = loan_of(i)
	if l == null: return ""
	var p: Dictionary = S.folk[i]
	var a = info(i)
	var bonus: float = [0, 0, 0.15, 0.25][S.up.anak]
	if how == "baik":
		if randf() < 0.45 + bonus - a.risk * 0.4:
			trust(p, 3)
			return settle(l)
		if l.late >= 2:
			S.loans.erase(l)
			return a.name + " kabur. Uangmu hilang. " + lose(p, "tidak kembali.")
		l.late += 1
		l.state = "jalan"
		l.due = S.day + 2
		trust(p, 5)
		return "Hasil musyawarah: " + a.name + " minta waktu 2 hari lagi."
	if how == "keras":
		heat(15)
		rep(-9)
		trust(p, -40)
		for o in here(): trust(o, -3)
		sin_(14)
		if randf() < 0.75 + bonus: return "Ditekan habis-habisan, " + settle(l)
		S.loans.erase(l)
		heat(10)
		return a.name + " lapor ke Pak RT. " + lose(p, "pindah rumah.")
	S.loans.erase(l)
	trust(p, 30)
	rep(9)
	heat(-6)
	sin_(-12)
	return "Utang " + a.name + " kamu ikhlaskan."

# ---------- sita barang ----------
func goods_of(i: int) -> Array:
	var tier: int = i / 16
	var pool: Array = D.GOODS[tier]
	var p: Dictionary = S.folk[i]
	var k: float = rank().max
	var own: String = info(i).item
	var list = [["jaminan", own.substr(0, 1).to_upper() + own.substr(1), "", 0.55]]
	var used = {}
	for x in pool:
		if x[0] in ["tv", "kipas", "kasur"]:
			used[x[0]] = true
			list.append(x)
	var n = 0
	var add = 0
	while add < 3 and n < 60:
		var x: Array = pool[(i * 5 + n * n + n * 2) % pool.size()]
		n += 1
		if used.has(x[0]): continue
		used[x[0]] = true
		add += 1
		list.append(x)
	var out = []
	for x in list:
		if p.took.has(x[0]) and S.day - p.took[x[0]] < 10: continue
		out.append({"id": x[0], "n": x[1], "v": maxf(50000, bulat(k * x[3] * 1.5))})
	return out

func stubborn(i: int) -> bool: return info(i).risk >= 0.18 or S.folk[i].trust < 35

func seize(i: int, ids: Array, force: bool) -> Dictionary:
	var l = loan_of(i)
	var p: Dictionary = S.folk[i]
	var a = info(i)
	if l == null or l.state == "jalan": return {"msg": ""}
	var items = goods_of(i).filter(func(x): return x.id in ids)
	if items.is_empty(): return {"msg": "Tidak ada barang."}
	if not force and stubborn(i) and randf() < 0.95 - S.up.anak * 0.12:
		trust(p, -5)
		return {"resist": true, "msg": "\"Jangan, Bos! Itu satu-satunya punya saya!\" " + a.name + " menghadang di pintu."}
	if force:
		heat(8)
		rep(-7)
		trust(p, -35)
		sin_(10)
		if l.need:
			sin_(12)
			S.azab = {"at": minf(1260, S.time + rnd(20, 70)), "why": "Kamu merampas barang orang yang sedang susah."}
		if randf() > 0.82 + S.up.anak * 0.05:
			heat(10)
			rep(-4)
			return {"msg": a.name + " berteriak, warga berkerumun. Kamu pulang dengan tangan kosong."}
	else:
		heat(3)
		rep(-3)
		trust(p, -20)
		sin_(4)
	var v = 0.0
	var names = []
	for x in items:
		p.took[x.id] = S.day
		v += x.v
		S.uid += 1
		S.gudang.append({"uid": S.uid, "i": i, "id": x.id, "n": x.n, "v": x.v, "day": S.day})
		names.append(x.n)
	stat("sita")
	var o = owe(l)
	var m: String = ("Barang diambil paksa: " if force else "Barang diserahkan: ") + ", ".join(names) + " (taksiran " + rp(v) + ")."
	if v >= o * 0.95:
		S.loans.erase(l)
		m += " Utang dianggap lunas."
	else:
		l.amt = maxf(50000, bulat((o - v) / (1 + l.rate / 100.0)))
		l.late = 0
		l.state = "jalan"
		l.due = S.day + 3
		m += " Sisa utang " + rp(owe(l)) + ", jatuh tempo 3 hari lagi."
	return {"msg": m}

func sell_good(g: Dictionary) -> String:
	var v = bulat(g.v * rnd(0.85, 1.05))
	S.gudang.erase(g)
	S.cash += v
	return g.n + " terjual " + rp(v) + "."

func return_good(g: Dictionary) -> String:
	var p: Dictionary = S.folk[g.i]
	S.gudang.erase(g)
	p.took.erase(g.id)
	trust(p, 20)
	rep(4)
	heat(-3)
	sin_(-7)
	return g.n + " kamu kembalikan ke " + info(g.i).name + "."

# ---------- HP ----------
func phone_actions(i: int) -> Array:
	var p: Dictionary = S.folk[i]
	var l = loan_of(i)
	if p.gone: return [["balik", "Ajak kembali"]]
	var out = [["kabar", "Tanya kabar"]]
	if l == null and p.ask == null: out.append(["tawar", "Tawarkan pinjaman"])
	if l != null:
		if l.state == "tempo": out.append(["transfer", "Minta transfer"])
		out.append(["ingat", "Ingatkan jatuh tempo"])
		out.append(["ancam", "Gertak lewat telepon"])
		out.append(["ringan", "Beri keringanan 2 hari"])
	return out

func phone(i: int, id: String) -> String:
	if S.used.has(id + str(i)): return "Sudah dilakukan hari ini."
	S.used[id + str(i)] = 1
	S.time += 8
	stat("call")
	var p: Dictionary = S.folk[i]
	var l = loan_of(i)
	var a = info(i)
	match id:
		"kabar":
			trust(p, 4)
			return "\"Alhamdulillah sehat. Makasih sudah diperhatikan.\""
		"tawar":
			if randf() < 0.2 + p.trust / 200.0:
				p.ask = new_ask(null)
				return "\"Wah, pas sekali. Saya perlu " + rp(p.ask.amt) + ". Mampir ke rumah ya.\""
			return "\"Belum dulu. Lain kali saja.\""
		"ingat":
			l.remind = maxf(l.remind, 0.07)
			trust(p, -1)
			return "\"Siap. Saya usahakan.\""
		"ancam":
			l.remind = 0.18
			trust(p, -12)
			rep(-3)
			heat(5)
			sin_(6)
			return "\"I... iya. Jangan begitu.\""
		"ringan":
			l.due = maxi(l.due, S.day) + 2
			l.state = "jalan"
			trust(p, 12)
			rep(2)
			sin_(-5)
			return "\"Ya Allah, terima kasih banyak.\""
		"transfer":
			if randf() > a.risk + 0.3 - l.remind: return settle(l)
			return pick(["(Tidak diangkat)", "\"Sinyalnya jelek... tut tut.\"", "\"Nanti ya, saya lagi di luar.\""])
		"balik":
			if randf() < 0.15 + S.rep / 220.0:
				p.gone = false
				p.trust = 50
				return a.name + " kembali jadi pelanggan."
			return "\"Maaf. Saya sudah kapok.\""
	return ""

# ---------- anak buah ----------
func order(id: String, i := -1) -> String:
	for w in D.STAFF:
		if w.id != id: continue
		if S.up.anak < w.lv or S.used.has("staff" + id): return "Tidak bisa sekarang."
		if id == "jali":
			var c: float = [100000, 300000, 800000][S.tier]
			if S.cash < c: return "Uang tidak cukup."
			S.cash -= c
		S.used["staff" + id] = 1
		if id == "darto":
			S.guard = true
			return "\"Siap, Bos. Semalaman saya melek.\""
		S.tasks.append({"who": id, "i": i, "at": S.time + w.mins})
		return "\"Siap, Bos. Saya berangkat.\""
	return ""

func tick_tasks() -> Array:
	var out = []
	for t in S.tasks.duplicate():
		if S.time < t.at: continue
		S.tasks.erase(t)
		var m = ""
		if t.who == "ucok":
			var l = loan_of(t.i)
			if l == null: continue
			if randf() < 0.78 - info(t.i).risk * 0.6: m = settle(l)
			else:
				l.state = "nunggak"
				l.since = S.day
				m = info(t.i).name + " belum bisa membayar."
		elif t.who == "siska":
			var pool = free_folk()
			var names = []
			while names.size() < 2 and pool.size() > 0:
				var p: Dictionary = pool.pop_at(randi() % pool.size())
				p.ask = new_ask(null)
				names.append(info(p.i).name)
			m = "Aku dapat calon: " + " dan ".join(names) + "." if names.size() else "Belum ada yang mau pinjam, Bos."
		else:
			heat(-18)
			m = "Sudah saya urus. Polisi agak adem sekarang."
		msg(t.who.capitalize(), m)
		out.append(t.who.capitalize() + ": " + m)
	return out

# ---------- upgrade dan level ----------
func up_def(id: String) -> Dictionary:
	for u in D.UPG:
		if u.id == id: return u
	return {}

func up_cost(id: String):
	var lv: Array = up_def(id).lv
	return lv[S.up[id] + 1][1] if S.up[id] + 1 < lv.size() else null

func buy(id: String) -> String:
	var c = up_cost(id)
	if c == null or S.cash < c: return "Uang tidak cukup."
	S.cash -= c
	S.up[id] += 1
	stat("upg")
	if id == "koperasi":
		heat(-40)
		rep(20)
	if id == "rumah": rep(5 if S.up.rumah == 1 else 8)
	return up_def(id).n + ": " + up_def(id).lv[S.up[id]][0] + " dibeli."

func needs() -> Array:
	var r: int = S.rank + 1
	if r >= D.RANKS.size(): return []
	var out = [["Cerita: " + D.STORY[S.rank].t, S.story.done], ["Kekayaan " + rp(D.RANKS[r].at), wealth() >= D.RANKS[r].at]]
	var req: Dictionary = D.REQ[r]
	for id in req: out.append([up_def(id).lv[int(req[id])][0], S.up[id] >= req[id]])
	return out

func can_promote() -> bool:
	var n = needs()
	return n.size() > 0 and n.all(func(x): return x[1])

func promote() -> String:
	if not can_promote(): return ""
	S.rank += 1
	S.st = {}
	S.done = {}
	S.story = {"step": 0, "done": false}
	var out: String = "Sekarang kamu: " + rank().n + "."
	var tier: int = S.rank / 4
	if tier > S.tier:
		S.cash += receivable()
		S.loans = []
		S.tier = tier
		out += " Pindah ke " + D.AREAS[tier] + "! Nasabah baru menunggumu."
		make_asks()
	return out

# ---------- cerita, urusan harian, misi ----------
func make_daily() -> void:
	var pool = []
	for d in D.DAILY: pool.append(d.id)
	S.daily = []
	while S.daily.size() < 2 and pool.size() > 0:
		S.daily.append({"id": pool.pop_at(randi() % pool.size()), "step": 0, "done": false})

func daily_def(id: String) -> Dictionary:
	for d in D.DAILY:
		if d.id == id: return d
	return {}

func place_name(at) -> String:
	if at is String: return "rumahmu" if at == "home" else "warung"
	return info(S.tier * 16 + int(at)).name

func quests() -> Array:
	var list = []
	if not S.story.done: list.append(["story", -1, D.STORY[S.rank], S.story])
	for k in S.daily.size():
		if not S.daily[k].done: list.append(["daily", k, daily_def(S.daily[k].id), S.daily[k]])
	var out = []
	for e in list:
		var q: Dictionary = e[2].s[e[3].step]
		var at = q.at if q.at is String else int(q.at)
		var h = q.get("h")
		var nm = place_name(at)
		var other: String = info(S.tier * 16 + 6).name
		out.append({"kind": e[0], "k": e[1], "t": e[2].t, "at": at, "len": e[2].s.size(),
			"obj": str(q.obj).replace("{n}", nm).replace("{m}", other), "say": str(q.say).replace("{n}", nm).replace("{m}", other),
			"open": h == null or (S.time >= h[0] and S.time < h[1]), "hours": "" if h == null else jam(h[0]) + "–" + jam(h[1]),
			"ch": q.ch, "name": nm, "other": other})
	return out

func quest_money(e: Dictionary) -> float: return roundf(e.get("u", 0) * rank().cost / 1000.0) * 1000.0

func quest_do(q: Dictionary, c: int) -> String:
	var o: Array = q.ch[c]
	var e: Dictionary = o[2]
	var money = quest_money(e)
	if money < 0 and S.cash < -money: return "Uang tidak cukup."
	S.cash += money
	rep(e.get("rep", 0))
	sin_(e.get("dosa", 0))
	heat(e.get("heat", 0))
	S.energy = clampf(S.energy + e.get("energy", 0), 5, 100)
	S.time += e.get("mins", 10)
	var st: Dictionary = S.story if q.kind == "story" else S.daily[q.k]
	st.step += 1
	var out: String = str(o[1]).replace("{n}", q.name).replace("{m}", q.other)
	if money != 0: out += "\n(" + ("+" if money > 0 else "") + rp(money) + ")"
	if st.step >= q.len:
		st.done = true
		var reward: float
		if q.kind == "story":
			reward = roundf(rank().max * 0.5 / 10000.0) * 10000.0
			rep(3)
			stat("story")
		else:
			reward = roundf(rank().cost * 1.5 / 1000.0) * 1000.0
			stat("errand")
		S.cash += reward
		out += "\n\n" + q.t + " selesai! +" + rp(reward)
	return out

func mission_value(k: String) -> float:
	if k == "rep": return S.rep
	if k == "suci": return 1.0 if S.dosa < 20 and S.st.get("lend", 0) >= 5 else 0.0
	if k == "wisuda": return 1.0 if S.sem >= 8 else 0.0
	return S.st.get(k, 0)

func check_missions() -> Array:
	var got = []
	var list: Array = D.MISSIONS[S.rank]
	for j in list.size():
		var m: Array = list[j]
		if not S.done.has(j) and mission_value(m[1]) >= m[2]:
			S.done[j] = true
			S.cash += m[3]
			got.append("Misi selesai: " + m[0] + " (+" + rp(m[3]) + ")")
	return got

# ---------- Bos Besar, polisi, azab, sedekah ----------
func borrow() -> String:
	if S.debt: return "Utangmu belum lunas."
	var v = bulat(rank().max * 2)
	S.cash += v
	S.debt = {"pay": bulat(v * 1.3), "due": S.day + 7}
	return "Bos Besar meminjamkan " + rp(v) + ". Kembalikan " + rp(S.debt.pay) + " dalam 7 hari."

func repay() -> String:
	if not S.debt or S.cash < S.debt.pay: return "Uang tidak cukup."
	S.cash -= S.debt.pay
	S.debt = null
	return "Utang ke Bos Besar lunas."

func raid_due() -> bool: return S.heat >= 100 or (S.heat >= 65 and randf() < 0.3)
func bribe_cost(n: int) -> float: return bulat(maxf(300000, wealth() * D.BRIBES[n][1]) * (1 + S.bribes * 0.25))
func bribe(n: int) -> String:
	var c = bribe_cost(n)
	if S.cash < c: return ""
	S.cash -= c
	sin_(10)
	if randf() < minf(0.98, D.BRIBES[n][2] + (0.1 if S.up.hukum == 2 else 0.0)):
		S.bribes += 1
		S.heat = 25.0
		return "Oknum polisi mengantongi " + rp(c) + " dan pura-pura tidak melihat. Lain kali tarifnya naik."
	rep(-20)
	if S.heat >= 80:
		S.over = "Suapmu ditolak dan direkam. Kamu ditangkap."
		return S.over
	var f = bulat(S.cash * 0.5)
	S.cash -= f
	S.heat = 80.0
	return "Polisinya jujur! Uang suap disita dan kamu didenda " + rp(f) + ". Sekali lagi tertangkap, tamat."

func surrender() -> String:
	if S.heat >= 80:
		S.over = "Bukti terlalu banyak. Kamu ditangkap."
		return S.over
	var f = bulat(S.cash * 0.35)
	S.cash -= f
	S.heat = 25.0
	return "Kamu kooperatif dan didenda " + rp(f) + "."

func do_azab(why: String) -> Array:
	var list = ["copet", "copet", "copet", "jatuh", "sakit", "palsu", "anjing", "kebakaran", "gosip"]
	if weather().rain > 0: list.append_array(["petir", "petir"])
	if S.cash < 100000: list = list.slice(3)
	var id: String = pick(list)
	S.azabN += 1
	sin_(-8)
	var title = ""
	var text = ""
	var e = func(n: float): S.energy = maxf(5, S.energy - n)
	match id:
		"copet":
			title = "Dicopet!"
			text = "Seseorang menyambar dompetmu: " + rp(cut(rnd(0.1, 0.2), 50000)) + "."
		"jatuh":
			title = "Tercebur got!"
			text = "Kamu terpeleset masuk selokan. Badan sakit semua."
			e.call(30)
		"sakit":
			title = "Mendadak demam"
			text = "Kepalamu pening dan badanmu menggigil."
			e.call(45)
		"palsu":
			title = "Uang palsu"
			text = "Sebagian uangmu ternyata palsu. Rugi " + rp(cut(0.08, 50000)) + "."
		"anjing":
			title = "Dikejar anjing"
			text = "Anjing tetangga tiba-tiba mengamuk ke arahmu!"
			e.call(22)
		"kebakaran":
			title = "Dapur terbakar"
			text = "Kompor rumahmu meledak. Perbaikan " + rp(cut(0.12, 100000)) + "."
		"gosip":
			title = "Jadi bahan gunjingan"
			text = "Seisi kampung membicarakan kekejamanmu."
			rep(-10)
		"petir":
			title = "Hampir tersambar petir"
			text = "Petir menyambar pohon tepat di dekatmu. Lututmu lemas."
			e.call(35)
	return ["AZAB: " + title, why + "\n\n" + text]

func azab_tick(minutes: float) -> Array:
	if S.azab and S.time >= S.azab.at:
		var w: String = S.azab.why
		S.azab = null
		return do_azab(w)
	if S.dosa >= 45 and S.azabN < 2 and randf() < (S.dosa - 35) / 100.0 * minutes / 240.0:
		return do_azab("Dosamu sudah menumpuk.")
	return []

func sedekah_cost(n: int) -> float: return maxf(D.SEDEKAH[n][2], roundf(maxf(0, wealth()) * D.SEDEKAH[n][1] / 5000.0) * 5000.0)
func sedekah(n: int) -> String:
	var c = sedekah_cost(n)
	if S.cash < c: return "Uang tidak cukup."
	S.cash -= c
	sin_(-D.SEDEKAH[n][3])
	rep(D.SEDEKAH[n][4])
	S.azab = null
	stat("sedekah")
	return "Kamu bersedekah " + rp(c) + ". Hatimu terasa lebih ringan."

func eat(name_: String, price: float, energy: float, minutes: float) -> String:
	if S.cash < price: return "Uang tidak cukup."
	S.cash -= price
	S.energy = minf(100, S.energy + energy)
	S.time += minutes
	stat("eat")
	return name_ + " habis. Energi " + str(int(S.energy)) + "%."

# ---------- keluarga dan ganti hari ----------
func pay_sem() -> String:
	if S.drop or S.sem >= 8: return "Tidak ada tagihan."
	var c: float = D.TUITION[S.sem]
	if S.cash < c: return "Uang tidak cukup."
	S.cash -= c
	S.sem += 1
	S.miss = 0
	rep(3)
	stat("sem")
	if S.sem == 8:
		msg("Dinda (anak)", "Pak, aku WISUDA! Terima kasih sudah membiayai sampai selesai.")
		return "Semester terakhir lunas. Dinda wisuda!"
	S.semDue = maxi(S.day, S.semDue) + 12
	return "Semester " + str(S.sem) + " lunas."

func next_day() -> Array:
	var news = []
	var over: float = S.cash - (D.CAP[S.up.brankas] if D.CAP[S.up.brankas] != null else 1e18)
	if over > 0 and not S.guard and randf() < [0.4, 0.3, 0.15][S.up.rumah]:
		var f = bulat(over * rnd(0.25, 0.6))
		if f > 0:
			S.cash -= f
			news.append("MALING! " + rp(f) + " yang tidak muat di brankas raib.")
	S.day += 1
	S.time = 420.0
	S.energy = 100.0
	S.today = S.tomorrow
	S.tomorrow = gen_day(S.today.a)
	S.used = {}
	S.tasks = []
	S.guard = false
	S.premanDone = false
	S.azabN = 0
	S.petN = 0
	S.cash -= daily_cost()
	news.append("Biaya hidup " + rp(daily_cost()) + ".")
	if S.azab: S.azab.at = rnd(440, 560)
	sin_(-3)
	heat(-2 - S.up.hukum * 3 - (5 if S.up.koperasi else 0))
	for l in S.loans.duplicate():
		var a = info(l.i)
		if l.state == "nunggak" and S.day - l.since >= 3:
			S.loans.erase(l)
			news.append(a.name + " kabur membawa uangmu. " + lose(S.folk[l.i], "hilang."))
		elif l.state == "jalan" and l.due <= S.day:
			l.state = "tempo"
			if S.up.anak: news.append("Anak buah: " + visit_due(l.i))
			else: news.append(a.name + " jatuh tempo hari ini.")
	for p in here():
		if p.gone and randf() < (0.12 if S.rep >= 65 else 0.03):
			p.gone = false
			p.trust = 50
			news.append(info(p.i).name + " kembali jadi pelanggan.")
	if randf() < 0.14:
		var ev = randi() % 3
		if ev == 0:
			rep(6)
			news.append("Seorang nasabah memujimu di warung kopi.")
		elif ev == 1:
			var f = bulat(rank().max * 0.5)
			S.cash += f
			news.append("Arisanmu cair! Dapat " + rp(f) + ".")
		else:
			heat(10)
			news.append("Wartawan menyelidiki pinjaman di lingkunganmu.")
	if not S.drop and S.sem < 8 and S.day > S.semDue:
		S.miss += 1
		S.semDue += 5
		if S.miss >= 3:
			S.drop = true
			news.append("Dinda berhenti kuliah.")
		else: news.append("Uang kuliah Dinda telat!")
	if S.debt and S.day >= S.debt.due:
		if S.cash >= S.debt.pay: news.append(repay())
		else: S.over = "Gagal bayar ke Bos Besar. Semua hartamu disita."
	S.minus = S.minus + 1 if S.cash < 0 else 0
	if S.minus: news.append("Uang tunai minus! " + str(3 - S.minus) + " hari lagi sebelum bangkrut.")
	make_asks()
	make_daily()
	check()
	return news

func check() -> void:
	if S.over != "": return
	if S.minus >= 3: S.over = "Tiga hari tak sanggup bayar biaya. Usahamu bangkrut."
	elif here().all(func(p): return p.gone) and S.loans.is_empty(): S.over = "Semua pelanggan pergi. Usahamu bangkrut."
	elif S.loans.is_empty() and not S.debt and S.gudang.is_empty() and S.cash < 100000:
		if S.rescued: S.over = "Modalmu habis. Usahamu bangkrut."
		else:
			S.rescued = true
			S.cash += 1e6
