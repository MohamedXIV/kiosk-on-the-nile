extends RefCounted

func run(check,tree) -> void:
 check.case("quiet_deterministic_one_shots")
 var first:=CookingFeedbackAudio.build();var second:=CookingFeedbackAudio.build()
 check.equal(first.keys().size(),4)
 for kind in first:
  var stream: AudioStreamWAV=first[kind]
  check.equal(stream.loop_mode,AudioStreamWAV.LOOP_DISABLED)
  check.equal(stream.mix_rate,CookingFeedbackAudio.RATE)
  check.equal(stream.data,second[kind].data)
  check.is_true(stream.get_length()>0.0 and stream.get_length()<=0.21)
  check.equal(stream.data.decode_s16(0),0)
  check.equal(stream.data.decode_s16(stream.data.size()-2),0)
  var peak:=0
  for offset in range(0,stream.data.size(),2):peak=maxi(peak,absi(stream.data.decode_s16(offset)))
  check.is_true(peak>0 and peak<=roundi(32767.0*0.65))
 check.is_true(first.cut.data!=first.stir.data)
 check.case("soundscape_owns_accepted_feedback_and_respects_mute")
 var sound:=Soundscape.new();tree.root.add_child(sound)
 sound.configure({"layers":{},"cues":{},"fade_speed":4})
 var player:=sound._cooking_player
 check.equal(player.volume_db,CookingFeedbackAudio.GAIN_DB)
 var host:=Control.new();tree.root.add_child(host)
 var surface:=CookingFeedbackSurface.new();host.add_child(surface)
 surface.feedback_started.connect(sound.play_cooking_feedback)
 surface.set_ambient_heat(true);surface._process(0.1)
 check.equal(player.stream,null)
 surface.pulse("cut");check.equal(player.stream,sound._cooking_cues.cut);check.is_true(player.playing)
 surface.pulse("stir");check.equal(player.stream,sound._cooking_cues.stir);check.is_true(player.playing)
 sound.play_cooking_feedback("unknown");check.equal(player.stream,sound._cooking_cues.stir)
 sound.set_muted(true);check.is_true(not player.playing)
 surface.pulse("measure");check.equal(player.stream,sound._cooking_cues.stir);check.is_true(not player.playing)
 sound.set_muted(false);check.is_true(not player.playing)
 host.hide();surface.pulse("add");check.equal(player.stream,sound._cooking_cues.stir);check.is_true(not player.playing)
 host.show();surface.pulse("add");check.equal(player.stream,sound._cooking_cues.add);check.is_true(player.playing)
 host.remove_child(surface);surface.pulse("cut");check.equal(player.stream,sound._cooking_cues.add)
 surface.free();host.queue_free();sound.queue_free();await tree.process_frame
