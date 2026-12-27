extends ColorRect

@onready var status_label: Label = %StatusLabel
@onready var account_label: Label = %AccountLabel
@onready var name_input: LineEdit = %NameInput
@onready var email_input: LineEdit = %EmailInput
@onready var pass_input: LineEdit = %PassInput
@onready var login_btn: Button = %LoginButton
@onready var signup_btn: Button = %SignUpButton
@onready var guest_btn: Button = %GuestButton
@onready var sync_btn: Button = %SyncButton
@onready var logout_btn: Button = %LogoutButton
@onready var refresh_lb_btn: Button = %RefreshLBButton
@onready var close_btn: Button = %CloseButton
@onready var lb_list: VBoxContainer = %LeaderboardList


func _ready() -> void:
	login_btn.pressed.connect(_on_login)
	signup_btn.pressed.connect(_on_signup)
	guest_btn.pressed.connect(_on_guest)
	sync_btn.pressed.connect(_on_sync_now)
	logout_btn.pressed.connect(_on_logout)
	refresh_lb_btn.pressed.connect(_on_refresh_leaderboard)
	close_btn.pressed.connect(hide)
	CloudSync.auth_changed.connect(func(_ok: bool, _name: String) -> void: _refresh_ui())
	CloudSync.sync_status_changed.connect(_on_status)
	name_input.text = GameManager.player_name
	_refresh_ui()


func open_modal() -> void:
	show()
	_refresh_ui()
	if CloudSync.is_configured():
		_on_refresh_leaderboard()


func _refresh_ui() -> void:
	var configured: bool = CloudSync.is_configured()
	var logged_in: bool = CloudSync.is_logged_in()
	if not configured:
		account_label.text = "Che do Offline (chua dien Supabase trong config/public_config.json)"
	elif logged_in:
		account_label.text = "Da dang nhap: %s (%s)" % [
			CloudSync.display_name,
			CloudSync.user_email if not CloudSync.user_email.is_empty() else "Khach Cloud"
		]
	else:
		account_label.text = "Chua dang nhap Cloud (tien trinh dang luu cuc bo)"

	login_btn.disabled = not configured or logged_in
	signup_btn.disabled = not configured or logged_in
	guest_btn.disabled = not configured or logged_in
	sync_btn.disabled = not logged_in
	logout_btn.disabled = not logged_in
	refresh_lb_btn.disabled = not configured


func _on_status(msg: String, ok: bool) -> void:
	status_label.text = msg
	status_label.modulate = Color("7cf5b6") if ok else Color("ff9e92")


func _on_login() -> void:
	_on_status("Dang dang nhap...", true)
	var res: Dictionary = await CloudSync.sign_in_email(email_input.text, pass_input.text)
	if res.get("ok", false) and CloudSync.is_logged_in():
		await _sync_bidirectional()
	_refresh_ui()


func _on_signup() -> void:
	_on_status("Dang tao tai khoan...", true)
	var res: Dictionary = await CloudSync.sign_up_email(email_input.text, pass_input.text, name_input.text)
	if res.get("ok", false) and CloudSync.is_logged_in():
		await _sync_bidirectional()
	_refresh_ui()


func _on_guest() -> void:
	_on_status("Dang tao phien khach Cloud...", true)
	var res: Dictionary = await CloudSync.sign_in_anonymous(name_input.text)
	if res.get("ok", false) and CloudSync.is_logged_in():
		await _sync_bidirectional()
	_refresh_ui()


func _on_logout() -> void:
	CloudSync.sign_out()
	_refresh_ui()


func _on_sync_now() -> void:
	await _sync_bidirectional()
	await _on_refresh_leaderboard()


func _sync_bidirectional() -> void:
	_on_status("Dang dong bo du lieu...", true)
	var pull_res: Dictionary = await CloudSync.pull_save()
	var local_data := SaveManager.load_data()
	var local_ts := int(local_data.get("updated_at", 0))
	if pull_res.get("ok", false):
		var record: Dictionary = pull_res.get("record", {})
		var remote_ts := int(record.get("client_updated_at", 0))
		var remote_json = record.get("save_json", {})
		if remote_json is Dictionary and not remote_json.is_empty() and remote_ts > local_ts:
			SaveManager.save_data(remote_json)
			GameManager.load_game()
			_on_status("Da khoi phuc tien trinh moi hon tu Cloud!", true)
			return
	if local_data.is_empty():
		GameManager.save_game()
		local_data = SaveManager.load_data()
	var now_ts := int(Time.get_unix_time_from_system())
	await CloudSync.push_save(local_data, GameManager.get_team_power(), GameManager.highest_stage_cleared, now_ts)


func _on_refresh_leaderboard() -> void:
	_clear_lb()
	var loading := Label.new()
	loading.text = "Dang tai Bang Xep Hang..."
	lb_list.add_child(loading)
	var res: Dictionary = await CloudSync.fetch_leaderboard(20)
	_clear_lb()
	var entries: Array = res.get("entries", [])
	if entries.is_empty():
		var empty := Label.new()
		empty.text = str(res.get("error", "Chua co du lieu Bang Xep Hang."))
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb_list.add_child(empty)
		return
	for i in range(entries.size()):
		var row: Dictionary = entries[i]
		var lbl := Label.new()
		lbl.text = "#%02d  %-18s | %d/7 Manh | LC %d" % [
			i + 1,
			str(row.get("display_name", "Soul Keeper")).left(18),
			int(row.get("highest_stage_cleared", 0)),
			int(row.get("team_power", 0)),
		]
		lbl.add_theme_font_size_override("font_size", 15)
		if i == 0:
			lbl.modulate = Color("ffd97d")
		elif i < 3:
			lbl.modulate = Color("9cdfff")
		lb_list.add_child(lbl)


func _clear_lb() -> void:
	for child in lb_list.get_children():
		lb_list.remove_child(child)
		child.queue_free()
