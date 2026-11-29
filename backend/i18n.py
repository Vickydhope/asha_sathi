"""Visit vocabulary in Hindi, Marathi and English: the single source of every word the form shows.

Display rule: Hindi/Marathi show "local · English" (ASHA reads local, ANM/judges read English);
English shows English only. `local()` gives the local word alone (units, short tags).
"""

from __future__ import annotations

from typing import Literal

Lang = Literal["hi", "mr", "en"]
LANGS: tuple[Lang, ...] = ("hi", "mr", "en")

# key: (Hindi, Marathi, English)
T: dict[str, tuple[str, str, str]] = {
    # steps
    "step_mother": ("माँ की जानकारी", "आईची माहिती", "Mother's details"),
    "step_vitals": ("जाँच", "तपासणी", "Vitals"),
    "step_danger_signs": ("खतरे के संकेत", "धोक्याची लक्षणे", "Danger signs"),
    "step_medicines": ("दवाइयाँ और टीके", "औषधे आणि लसी", "Medicines & vaccines"),
    "step_birth_plan": ("प्रसव की तैयारी", "प्रसूतीची तयारी", "Birth preparedness"),
    "step_review": ("पुष्टि", "खात्री", "Review"),
    # fields
    "name": ("माँ का नाम", "आईचे नाव", "Mother's name"),
    "age": ("उम्र", "वय", "Age"),
    "month_q": ("कौन सा महीना चल रहा है?", "कितवा महिना चालू आहे?", "Pregnancy month"),
    "checkups_q": ("अब तक कितने ANC चेकअप हुए?", "आतापर्यंत किती ANC तपासण्या झाल्या?", "ANC check-ups so far"),
    "bp_sys": ("BP ऊपर", "BP वरचा", "BP systolic"),
    "bp_dia": ("BP नीचे", "BP खालचा", "BP diastolic"),
    "weight_kg": ("वज़न (kg)", "वजन (kg)", "Weight (kg)"),
    "signs_q": ("जो भी संकेत हों, चुनें", "जी लक्षणे असतील ती निवडा", "Select any present"),
    "none_hint": ("कोई संकेत नहीं? सीधे आगे बढ़ें", "काहीच लक्षण नाही? पुढे जा", "None present? Just continue"),
    "bp_hint": ("⚠️ BP ज़्यादा है: सिरदर्द, धुंधला दिखना और सूजन ज़रूर पूछें",
                "⚠️ BP जास्त आहे: डोकेदुखी, धूसर दिसणे आणि सूज नक्की विचारा",
                "⚠️ BP is high: ask about headache, blurred vision and swelling"),
    "hb_hint": ("⚠️ Hb {hb} कम है: IFA रोज़ लेने पर ज़ोर दें", "⚠️ Hb {hb} कमी आहे: IFA रोज घेण्यावर भर द्या",
                "⚠️ Hb {hb} is low: stress daily IFA"),
    "ifa": ("IFA की गोली रोज़ ले रही हैं", "IFA ची गोळी रोज घेते", "Taking IFA daily"),
    "calcium": ("कैल्शियम ले रही हैं", "कॅल्शियम घेते", "Taking calcium"),
    "td": ("Td टीके की खुराक", "Td लसीचे डोस", "Td doses given"),
    "place_q": ("प्रसव कहाँ होगा? (PHC / CHC / अस्पताल)", "प्रसूती कुठे होणार? (PHC / CHC / रुग्णालय)",
                "Planned delivery place (PHC / CHC / hospital)"),
    "transport": ("गाड़ी / 108 की व्यवस्था है", "गाडी / 108 ची सोय आहे", "Transport arranged (vehicle / 108)"),
    "continue": ("आगे बढ़ें", "पुढे", "Continue"),
    # danger signs (keys match anc_state.DANGER_SIGN_CODES)
    "severe_headache": ("तेज़ सिरदर्द", "तीव्र डोकेदुखी", "Severe headache"),
    "blurred_vision": ("धुंधला दिखना", "धूसर दिसणे", "Blurred vision"),
    "swelling": ("चेहरे/हाथ पर सूजन", "चेहरा/हातावर सूज", "Face/hand swelling"),
    "bleeding": ("खून आना", "रक्तस्राव", "Bleeding"),
    "convulsions": ("दौरे पड़ना", "झटके येणे", "Convulsions"),
    "reduced_movement": ("बच्चे की हलचल कम", "बाळाची हालचाल कमी", "Reduced baby movement"),
    "water_leak": ("पानी जाना", "पाणी जाणे", "Leaking water"),
    "abdominal_pain": ("पेट में तेज़ दर्द", "पोटात तीव्र दुखणे", "Severe abdominal pain"),
    "fever": ("बुखार", "ताप", "Fever"),
    "breathlessness": ("सांस फूलना", "दम लागणे", "Breathlessness"),
    # risk
    "r_severe_bp": ("बहुत ज़्यादा BP {bp}", "खूप जास्त BP {bp}", "Severe hypertension {bp}"),
    "r_preeclampsia": ("BP ज़्यादा + सिरदर्द/धुंधलापन/सूजन", "BP जास्त + डोकेदुखी/धूसर दिसणे/सूज",
                       "High BP with headache/blurred vision/swelling: possible pre-eclampsia"),
    "r_high_bp": ("BP ज़्यादा {bp}", "BP जास्त {bp}", "High BP {bp}"),
    "r_severe_anaemia": ("गंभीर खून की कमी, Hb {hb}", "तीव्र रक्तक्षय, Hb {hb}", "Severe anaemia, Hb {hb}"),
    "r_anaemia": ("खून की कमी, Hb {hb}", "रक्तक्षय, Hb {hb}", "Anaemia, Hb {hb}"),
    "r_age": ("उम्र {age}", "वय {age}", "Age-related risk ({age})"),
    "a_urgent": ("आज ही PHC/FRU रेफ़र करें, 108 बुलाएँ", "आजच PHC/FRU ला रेफर करा, 108 बोलवा",
                 "Refer to PHC/FRU today, call 108"),
    "a_high": ("ANM को बताएँ, 2 दिन में दोबारा देखें", "ANM ला कळवा, 2 दिवसांत पुन्हा भेट द्या",
               "Inform ANM, revisit in 2 days"),
    "a_normal": ("नियमित देखभाल जारी रखें", "नियमित काळजी सुरू ठेवा", "Continue routine care"),
    "risk_urgent": ("तुरंत रेफ़र करें", "तातडीने रेफर करा", "Urgent"),
    "risk_high": ("ज़्यादा जोखिम", "जास्त धोका", "High risk"),
    "risk_normal": ("सामान्य", "सामान्य", "Normal"),
    # generated paperwork
    "rec_register": ("ANC रजिस्टर एंट्री", "ANC रजिस्टर नोंद", "ANC register entry"),
    "rec_diary": ("डायरी एंट्री", "डायरी नोंद", "Home-visit diary entry"),
    "rec_due": ("ड्यू लिस्ट {date}", "ड्यू लिस्ट {date}", "Due-list entry {date}"),
    "rec_referral": ("रेफ़रल पर्ची", "रेफरल चिठ्ठी", "Referral slip"),
    "rec_anm": ("ANM को सूचना", "ANM ला सूचना", "ANM alert"),
    # guidance: what to do / say on each step
    "step_n": ("चरण {n}/{total}", "टप्पा {n}/{total}", "Step {n} of {total}"),
    "speak_or_fill": ("बोलिए या नीचे भरें", "बोला किंवा खाली भरा", "Speak, or fill in below"),
    "say_mother": ("बोलिए: “सुनीता देवी, 24 साल, सातवाँ महीना, दो चेकअप हुए”",
                   "बोला: “सुनीता देवी, 24 वर्षे, सातवा महिना, दोन तपासण्या झाल्या”",
                   "Say: “Sunita Devi, 24, seventh month, two check-ups done”"),
    "say_vitals": ("बोलिए: “BP 120 बाय 80, Hb 11.5, वज़न 55 किलो”",
                   "बोला: “BP 120 बाय 80, Hb 11.5, वजन 55 किलो”",
                   "Say: “BP 120 by 80, Hb 11.5, weight 55 kilos”"),
    "say_danger_signs": ("बोलिए: “कोई संकेत नहीं” या “सिरदर्द है”",
                         "बोला: “काही लक्षण नाही” किंवा “डोकेदुखी आहे”",
                         "Say: “none” or “she has a headache”"),
    "say_medicines": ("बोलिए: “IFA रोज़ लेती है, कैल्शियम भी, Td के दो टीके”",
                      "बोला: “IFA रोज घेते, कॅल्शियमही, Td चे दोन डोस”",
                      "Say: “takes IFA daily, calcium too, two Td doses”"),
    "say_birth_plan": ("बोलिए: “डिलीवरी PHC में, गाड़ी का इंतज़ाम है”",
                       "बोला: “प्रसूती PHC मध्ये, गाडीची सोय आहे”",
                       "Say: “delivery at the PHC, transport arranged”"),
    "confirm_hint": ("जानकारी जाँच लें, फिर बोलिए “हाँ, सही है” या नीचे पुष्टि दबाएँ",
                     "माहिती तपासा, मग बोला “हो, बरोबर आहे” किंवा खाली खात्री दाबा",
                     "Check the details, then say “yes, that's right” or tap Confirm below"),
    # patient picker / saving
    "pick_title": ("किस महिला की विज़िट है?", "कोणत्या महिलेची भेट आहे?", "Who is this visit for?"),
    "pick_remaining": ("बाकी महिलाएँ", "उरलेल्या महिला", "Remaining women"),
    "visits_done": ("विज़िट पूरी", "भेटी पूर्ण", "visits done"),
    "all_visited": ("सबकी विज़िट हो गई। नई महिला जोड़ सकती हैं।", "सगळ्यांची भेट झाली. नवीन महिला जोडू शकता.",
                    "Everyone on your list is visited. You can add a new woman."),
    "pick_hint": ("नाम बोलिए या सूची में से चुनिए", "नाव सांगा किंवा यादीतून निवडा", "Say her name or tap her below"),
    "say_pick": ("बोलिए: “सुनीता देवी” या “नई महिला”", "बोला: “सुनीता देवी” किंवा “नवीन महिला”",
                 "Say: “Sunita Devi” or “new patient”"),
    "search": ("नाम खोजें", "नाव शोधा", "Search by name"),
    "add_patient": ("नई महिला जोड़ें", "नवीन महिला जोडा", "Add new patient"),
    "no_patients": ("कोई नाम नहीं मिला", "कोणतेही नाव सापडले नाही", "No one found"),
    "last_visit": ("पिछली विज़िट", "मागील भेट", "Last visit"),
    "never_visited": ("पहली विज़िट", "पहिली भेट", "First visit"),
    "suggested": ("सुझाव", "सुचवलेली", "Suggested"),
    "next_visit_date": ("अगली विज़िट की तारीख", "पुढच्या भेटीची तारीख", "Next visit date"),
    "use_suggested": ("यही तारीख रखें", "हीच तारीख ठेवा", "Use this date"),
    "pick_date": ("तारीख चुनें", "तारीख निवडा", "Pick a date"),
    "not_chosen": ("अभी नहीं चुनी", "अजून निवडली नाही", "Not chosen yet"),
    "date_needed": ("पुष्टि से पहले अगली विज़िट की तारीख चुनें", "खात्रीपूर्वी पुढच्या भेटीची तारीख निवडा",
                    "Choose the next visit date before confirming"),
    "done_title": ("विज़िट सेव हो गई ✓", "भेट सेव्ह झाली ✓", "Visit saved ✓"),
    "another_q": ("क्या किसी और महिला की विज़िट दर्ज करनी है?", "आणखी कोणत्या महिलेची भेट नोंदवायची आहे का?",
                  "Record another woman's visit?"),
    "say_another": ("बोलिए: “हाँ, अगली विज़िट” या “नहीं, बंद करें”", "बोला: “हो, पुढची भेट” किंवा “नाही, बंद करा”",
                    "Say: “yes, another visit” or “no, finish”"),
    "another_yes": ("हाँ, अगली विज़िट", "हो, पुढची भेट", "Yes, another visit"),
    "finish": ("नहीं, बंद करें", "नाही, बंद करा", "No, finish"),
    "auto_close": ("जवाब न मिलने पर अपने-आप बंद हो जाएगा", "उत्तर न मिळाल्यास आपोआप बंद होईल",
                   "Closes by itself if there is no answer"),
    "saved_to_record": ("इस महिला के रिकॉर्ड में सेव हुआ", "या महिलेच्या नोंदीत सेव्ह झाले", "Saved to her record"),
    # panel / summary / month picker chrome
    "years": ("साल", "वर्षे", "yrs"),
    "month": ("महीना", "महिना", "Month"),
    "new_visit": ("नई ANC विज़िट", "नवीन ANC भेट", "New ANC visit"),
    "none": ("कोई नहीं", "काही नाही", "None"),
    "not_asked": ("अभी पूछा नहीं", "अजून विचारले नाही", "Not asked yet"),
    "weight": ("वज़न", "वजन", "Weight"),
    "meds": ("दवा", "औषधे", "Meds"),
    "delivery": ("प्रसव", "प्रसूती", "Delivery"),
    "next_visit": ("अगली विज़िट", "पुढची भेट", "Next visit"),
    "not_applicable": ("लागू नहीं", "लागू नाही", "not applicable"),
    "summary_title": ("विज़िट का सारांश", "भेटीचा सारांश", "Visit summary"),
    "paperwork": ("अपने-आप बने रिकॉर्ड", "आपोआप तयार झालेल्या नोंदी", "Paperwork generated"),
    "confirm": ("पुष्टि करें और सेव करें", "खात्री करा आणि सेव्ह करा", "Confirm & save"),
    "saved": ("सेव हो गया", "सेव्ह झाले", "Saved"),
    "say_or_tap": ("बोलिए या चुनिए", "बोला किंवा निवडा", "Say it or tap"),
    "trimester_1": ("पहली तिमाही", "पहिली तिमाही", "1st trimester"),
    "trimester_2": ("दूसरी तिमाही", "दुसरी तिमाही", "2nd trimester"),
    "trimester_3": ("तीसरी तिमाही", "तिसरी तिमाही", "3rd trimester"),
}

_IDX = {"hi": 0, "mr": 1, "en": 2}


def local(key: str, lang: str, **fmt: object) -> str:
    """The word in the visit language only."""
    return T[key][_IDX.get(lang, 0)].format(**fmt)


def bi(key: str, lang: str, **fmt: object) -> str:
    """'local · English' for Hindi/Marathi, English alone for English."""
    en = T[key][2].format(**fmt)
    return en if lang == "en" else f"{local(key, lang, **fmt)} · {en}"


# Words the Flutter widgets show around the data (sent as the `labels` prop).
PANEL_LABEL_KEYS = ["years", "month", "new_visit", "step_danger_signs", "none", "not_asked", "weight", "meds",
                    "delivery", "next_visit", "not_applicable", "risk_urgent", "risk_high", "risk_normal",
                    "summary_title", "paperwork", "confirm", "saved", "say_or_tap", "confirm_hint",
                    "search", "add_patient", "no_patients", "last_visit", "never_visited", "saved_to_record",
                    "suggested", "next_visit_date", "use_suggested", "pick_date", "not_chosen", "date_needed",
                    "trimester_1", "trimester_2", "trimester_3"]
SHORT_KEYS = {"years", "month", "not_applicable", "trimester_1", "trimester_2", "trimester_3", "say_or_tap",
              "confirm_hint"}


def widget_labels(lang: str) -> dict[str, str]:
    return {k: (local(k, lang) if k in SHORT_KEYS else bi(k, lang)) for k in PANEL_LABEL_KEYS}


if __name__ == "__main__":
    assert all(len(v) == 3 and all(v) for v in T.values()), "every key needs hi, mr, en"
    assert bi("continue", "mr") == "पुढे · Continue" and bi("continue", "en") == "Continue"
    assert local("hb_hint", "hi", hb=9.5).startswith("⚠️ Hb 9.5")
    assert widget_labels("en")["confirm"] == "Confirm & save"
    print("i18n OK")
