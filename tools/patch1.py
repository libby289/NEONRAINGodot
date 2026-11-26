import re

def patch(path, pairs):
    s = open(path, encoding='utf-8').read()
    for a, b in pairs:
        if a not in s:
            print('MISS in', path, ':', a[:60].replace('\n', ' | '))
        s = s.replace(a, b)
    open(path, 'w', encoding='utf-8').write(s)

patch('scripts/enemies/director.gd', [
    ('signal toast(text: String)', 'signal toast(text: String)\nsignal enemy_killed(kind: String, headshot: bool)'),
    ('''func _on_enemy_died(e: Node) -> void:
	enemies.erase(e)
	if player:
		player.heal(2.0)
		GameState.add_score(0)
	# 掉落
	if randf() < 0.22 and e is Node3D:
		_spawn_pickup_at(e.global_position, true)
	state_changed.emit()''',
     '''func _on_enemy_died(e: Node) -> void:
	enemies.erase(e)
	if player:
		player.heal(2.0)
	var k := "hound"
	if e is Drone:
		k = (e as Drone).kind
	var hs := false
	if "killed_by_headshot" in e:
		hs = bool(e.get("killed_by_headshot"))
	enemy_killed.emit(k, hs)
	# 掉落
	if randf() < 0.22 and e is Node3D:
		_spawn_pickup_at(e.global_position, true)
	state_changed.emit()'''),
])

patch('scripts/enemies/drone.gd', [
    ('var _firing_los := false', 'var _firing_los := false\nvar killed_by_headshot := false'),
    ('''	alive = false
	hp = 0.0
	var bonus := score_value + (60 if headshot else 0)''',
     '''	alive = false
	hp = 0.0
	killed_by_headshot = headshot
	var bonus := score_value + (60 if headshot else 0)'''),
    ('''	if director and "enemies" in director:
		for o in director.enemies:''',
     '''	var _others = director.get("enemies") if director != null else null
	if _others is Array:
		for o in _others:'''),
])

patch('scripts/enemies/hound.gd', [
    ('var _health_mat: StandardMaterial3D', 'var _health_mat: StandardMaterial3D\nvar killed_by_headshot := false'),
    ('''	alive = false
	GameState.add_score(score_value + (50 if headshot else 0))''',
     '''	alive = false
	killed_by_headshot = headshot
	GameState.add_score(score_value + (50 if headshot else 0))'''),
])

patch('scripts/enemies/projectile.gd', [
    ('func _build() -> void:', 'func _ready() -> void:\n\tadd_to_group("projectiles")\n\nfunc _build() -> void:'),
])

patch('scripts/main.gd', [
    ('''	GameState.reset_run()
	_run_time = 0.0''',
     '''	GameState.reset_run()
	_run_time = 0.0
	_death_pending = false'''),
    ('''func _on_wave_cleared(wave: int) -> void:
	if state != State.PLAYING:
		return''',
     '''func _on_wave_cleared(wave: int) -> void:
	if state != State.PLAYING or player.dead:
		return'''),
])

patch('scripts/ui/menu_ui.gd', [
    ('''func _input(event: InputEvent) -> void:
	if not _upgrade_visible:
		return''',
     '''func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if current == "pause":
			resume_game.emit()
			get_viewport().set_input_as_handled()
			return
		elif current == "settings":
			show_only(settings_back)
			get_viewport().set_input_as_handled()
			return
	if not _upgrade_visible:
		return'''),
])
print('done')
