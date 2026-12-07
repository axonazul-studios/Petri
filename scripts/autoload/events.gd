extends Node
## Bus de señales global. La lógica vive en GameState; la UI solo escucha.

@warning_ignore("unused_signal")
signal plate_updated
@warning_ignore("unused_signal")
signal credits_changed(value: int)
@warning_ignore("unused_signal")
signal toast(text: String)
@warning_ignore("unused_signal")
signal stage_changed(stage: int)
@warning_ignore("unused_signal")
signal sim_event(id: String)
@warning_ignore("unused_signal")
signal atlas_unlocked(id: String)
@warning_ignore("unused_signal")
signal project_completed(id: String)
@warning_ignore("unused_signal")
signal plate_created
@warning_ignore("unused_signal")
signal pet_feedback(kind: String)
@warning_ignore("unused_signal")
signal tutorial_changed(step: int)
