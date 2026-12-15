extends RefCounted

const DIRECTORY := "res://assets/voices/"
const DIALOGUE := {
	"I’m ready. Let’s start gently.": "aia_start",
	"We can stay like this.": "aia_stay",
	"Yes. Let’s go gently.": "aia_resume_gently",
	"Let’s stop here.": "aia_stop",
	"You slipped out. Let’s line up again.": "aia_line_up",
	"A gentler pace would feel better.": "aia_slower",
	"A little faster would feel good.": "aia_faster",
	"That pace feels good to me.": "aia_pace_good",
	"Could you keep it a little shallower?": "aia_shallower",
	"A little deeper would feel good.": "aia_deeper",
	"Could you turn a little to your right?": "aia_right",
	"Could you turn a little to your left?": "aia_left",
	"I’m comfortable here. Take your time.": "aia_comfortable",
	"That feels better.": "aia_better",
	"Could you brace a little wider on your right?": "aia_wider",
	"That gives my shoulder more room. Thanks.": "aia_more_room",
	"Yes. I’d like that.": "aia_accept_hand",
	"I’d rather keep my hand here.": "aia_decline_hand",
	"That hold feels good.": "aia_hold_good",
	"Softer with your left hand, please.": "aia_softer_left",
	"Softer with your right hand, please.": "aia_softer_right",
	"A little firmer with your left hand, please.": "aia_firmer_left",
	"A little firmer with your right hand, please.": "aia_firmer_right",
	"I like hearing that.": "aia_like_hearing",
	"Thank you for giving me space.": "aia_space",
	"How does this feel?": "llem_check",
	"Would you like to try again?": "llem_try_again",
	"I like being close to you.": "llem_close",
	"Take your time. I’m here.": "llem_time",
	"Would you like to hold my hand?": "llem_offer_hand",
	"Yeah, like that.": "aia_like_that",
	"There. That’s it.": "aia_there",
	"Oh, that’s nice.": "aia_nice",
	"Stay with that for a bit.": "aia_keep",
	"I like this rhythm.": "aia_rhythm",
	"Right here is good.": "aia_here",
	"I love it when we find that rhythm together.": "aia_together",
	"That’s just right.": "aia_just_right",
	"Thanks for listening.": "aia_thanks",
	"That’s easier. Thank you.": "aia_easier",
	"Yeah, hold my hand like that.": "aia_hand",
	"Can we slow down a little?": "aia_ease",
	"A little quicker, maybe?": "aia_pickup",
	"A little less deep, please.": "aia_less",
	"Could you come a little closer? A bit deeper.": "aia_more",
	"Just turn a bit to your left.": "aia_other_left",
	"Just turn a bit to your right.": "aia_other_right",
	"I need a bit more room by my shoulder. Move your right hand out?": "aia_shoulder",
	"Loosen your left hand a little?": "aia_gentle_left",
	"Loosen your right hand a little?": "aia_gentle_right",
	"Hold on a little more with your left hand.": "aia_squeeze_left",
	"Hold on a little more with your right hand.": "aia_squeeze_right",
	"Yeah, I’m ready now.": "aia_ready",
	"Yes. Let’s keep going.": "aia_yes",
	"I like that we can take our time.": "aia_time",
	"Me too.": "aia_me_too",
	"You make me smile.": "aia_warm",
	"I feel really close to you, too.": "aia_close",
	"I love that kiss.": "aia_kiss",
	"That was sweet.": "aia_kiss_soft",
	"I love the way you look at me.": "aia_eyes",
	"You doing okay?": "llem_okay",
	"How’s that?": "llem_how",
	"Anything you’d like me to change?": "llem_change",
	"I’m glad I’m here with you.": "llem_happy",
	"I love your smile.": "llem_smile",
	"I love being here, just the two of us.": "llem_us",
	"We’ve got time.": "llem_wait",
	"Want to hold hands?": "llem_touch",
	"Just a little slower, please.": "aia_take_slow",
	"Slow down with me a little?": "aia_slow_with_me",
	"Could we pick up the pace a bit?": "aia_switch",
	"Can we go a bit more gently?": "aia_softer",
	"Yeah, that’s the pace I meant.": "aia_yes_slow",
	"There you go. Stay with me.": "aia_follow",
	"Oh, that’s lovely.": "aia_lovely",
	"That’s so much better.": "aia_relief",
	"Just like that.": "aia_keep_short",
	"Yeah. I’m good.": "aia_sure",
	"I like having your hand in mine.": "aia_hold_here",
	"It’s nice just being close like this.": "aia_still",
	"I love that you ask.": "aia_listen",
	"I’m glad you’re here.": "aia_welcome",
	"I was just thinking the same thing.": "aia_same",
	"There we are.": "aia_back",
	"I can feel us moving together.": "aia_timing",
	"I could kiss you all day.": "aia_kiss_again",
	"A little shallower than that.": "aia_wrong",
	"A little deeper, please.": "aia_deep_short",
	"Of course.": "llem_of_course",
	"I’m listening.": "llem_listening",
	"I love looking at you.": "llem_eyes",
	"I’m here with you.": "llem_here",
	"Does that feel better?": "llem_good",
	"Do you like it like this?": "llem_like",
}

const BREATH_FILES := ["aia_quiet_breath", "aia_sigh", "llem_exhale", "aia_exhale",
	"aia_inhale", "aia_laugh", "aia_hum", "llem_breath", "aia_release",
	"aia_ah", "aia_quick", "aia_chuckle", "aia_soft_yes", "llem_smiling", "llem_quiet"]

static var _clips: Dictionary = {}


static func warm_up() -> void:
	for filename in DIALOGUE.values() + BREATH_FILES + ["llem_me_too"]:
		clip(filename)


static func clip(filename: String) -> AudioStream:
	if filename.is_empty():
		return null
	if not _clips.has(filename):
		var path := DIRECTORY + filename + ".wav"
		_clips[filename] = load(path) if ResourceLoader.exists(path) else null
	return _clips[filename]


static func for_line(words: String, llem: bool) -> AudioStream:
	if llem and words == "Me too.":
		return clip("llem_me_too")
	return clip(DIALOGUE.get(words, ""))


static func duration(words: String, llem: bool = false) -> float:
	var audio := for_line(words, llem)
	return audio.get_length() if audio != null else maxf(1.0, words.length() / 17.0)
