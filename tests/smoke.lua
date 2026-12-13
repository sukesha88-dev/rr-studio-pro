-- RR Studio Pro headless smoke test (run by tests/smoke-linux.sh with the installed program)
AudioEngine:set_backend ("None (Dummy)", "", "")
local s = load_session (os.getenv ("RR_SESSION_DIR"), "rrtest")
assert (s, "session failed to load")

-- built-in instruments and effects must be present
local have = {}
for p in ARDOUR.LuaAPI.list_plugins ():iter () do have[p.name] = true end
for _, n in ipairs ({"ACE Reasonable Synth", "ACE Fluid Synth", "ACE Compressor", "ACE EQ", "ACE Reverb", "ACE Delay"}) do
	assert (have[n], "missing built-in plugin: " .. n)
	print ("plugin ok: " .. n)
end

-- a MIDI track with the ACE synth, and a vocal track with an effects chain
local synth = ARDOUR.LuaAPI.new_plugin_info ("ACE Reasonable Synth", ARDOUR.PluginType.LV2)
assert (not synth:isnil (), "synth plugin info not found")
local mt = Session:new_midi_track (ARDOUR.ChanCount (ARDOUR.DataType ("midi"), 1), ARDOUR.ChanCount (ARDOUR.DataType ("audio"), 2),
	true, synth, nil, ARDOUR.RouteGroup (), 1, "RR Synth", ARDOUR.PresentationInfo.max_order, ARDOUR.TrackMode.Normal, true, false)
assert (mt:size () == 1, "MIDI track not created")
local at = Session:new_audio_track (1, 2, ARDOUR.RouteGroup (), 1, "RR Vocal", ARDOUR.PresentationInfo.max_order, ARDOUR.TrackMode.Normal, true, false)
assert (at:size () == 1, "audio track not created")
local vocal = at:front ()
for _, n in ipairs ({"ACE EQ", "ACE Compressor", "ACE Reverb"}) do
	local p = ARDOUR.LuaAPI.new_plugin (Session, n, ARDOUR.PluginType.LV2, "")
	assert (not p:isnil (), "cannot load " .. n)
	assert (vocal:add_processor_by_index (p, -1, nil, true) == 0, "cannot insert " .. n)
	print ("effect inserted: " .. n)
end
for _, n in ipairs ({"RR Synth", "RR Vocal"}) do
	assert (not Session:route_by_name (n):isnil (), "track not in session: " .. n)
	print ("track ok: " .. n)
end

-- give the session a 2-second range so the export tool has something to render
Session:set_session_extents (Temporal.timepos_t (0), Temporal.timepos_t (Session:nominal_sample_rate () * 2))
Session:save_state ("", false, false, false, false, false)
-- export through Ardour's own export engine (same as Session > Export), preset "WAV @ session-rate"
local ex = Session:simple_export ()
ex:set_preset ("75969a1c-3133-4694-864b-a1fa50e43348")
ex:set_folder (os.getenv ("RR_SESSION_DIR") .. "/rr-export")
ex:set_name ("rr_smoke")
ex:set_range (0, Session:nominal_sample_rate () * 2)
assert (ex:check_outputs (), "export: no outputs to export")
assert (ex:run_export (), "export failed")
print ("export ok")
print ("SMOKE OK")
close_session ()
