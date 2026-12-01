import '../domain/entities/intake_session.dart';

/// Words for the app's own screens (start screen, status bar, captions).
/// Form text comes from the agent in the visit language (backend/i18n.py).
const Map<String, (String hi, String mr, String en)> _t = {
  'app_title': ('ANC विज़िट', 'ANC भेट', 'ANC visit'),
  'end': ('खत्म', 'संपवा', 'End'),
  'muted': (
    'माइक बंद, बोलने के लिए दबाएँ',
    'माइक बंद, बोलण्यासाठी दाबा',
    'Muted, tap to talk',
  ),
  'you_speaking': ('आप बोल रही हैं', 'तुम्ही बोलत आहात', 'You are speaking'),
  'speaking': ('Saathi बोल रही है', 'Saathi बोलत आहे', 'Saathi is speaking'),
  'thinking': ('सोच रही हूँ…', 'विचार करत आहे…', 'Thinking…'),
  'listening': ('सुन रही हूँ', 'ऐकत आहे', 'Listening'),
  'waiting': ('Saathi आ रही है…', 'Saathi येत आहे…', 'Waiting for assistant…'),
  'mute': ('माइक बंद करें', 'माइक बंद करा', 'Mute microphone'),
  'unmute': ('माइक चालू करें', 'माइक चालू करा', 'Unmute microphone'),
  'you': ('आप', 'तुम्ही', 'You'),
  'empty_title': (
    'सुन रही हूँ… माँ का नाम और महीना बताइए',
    'ऐकत आहे… आईचे नाव आणि महिना सांगा',
    "Listening… tell me the mother's name and pregnancy month",
  ),
  'empty_example': (
    'उदाहरण: "सुनीता, 24 साल, सातवाँ महीना, BP 150 बाय 100"',
    'उदा.: "सुनीता, 24 वर्षे, सातवा महिना, BP 150 बाय 100"',
    'e.g. "Sunita, 24, seventh month, BP 150 by 100"',
  ),
  'hero_title': (
    'ANC गृह-भ्रमण सहायक',
    'ANC गृहभेट सहाय्यक',
    'ANC home-visit assistant',
  ),
  'feature_speak': (
    'बोलिए, फ़ॉर्म खुद भरेगा',
    'बोला, फॉर्म आपोआप भरेल',
    'Speak, the form fills itself',
  ),
  'feature_danger': (
    'खतरे के संकेत तुरंत',
    'धोक्याची लक्षणे लगेच',
    'Danger signs flagged instantly',
  ),
  'feature_paper': (
    'रजिस्टर, डायरी, ड्यू लिस्ट अपने-आप',
    'रजिस्टर, डायरी, ड्यू लिस्ट आपोआप',
    'Register, diary & due list auto-filled',
  ),
  'start_title': (
    'नई विज़िट शुरू करें',
    'नवीन भेट सुरू करा',
    'Start a new visit',
  ),
  'language': ('भाषा', 'भाषा', 'Language'),
  'hero_line1': ('विज़िट बोलिए।', 'भेट बोला.', 'Speak the visit.'),
  'hero_line2': (
    'फ़ॉर्म अपने-आप भरेगा।',
    'फॉर्म आपोआप भरेल.',
    'The form fills itself.',
  ),
  'hero_sub': (
    'घर पर ANC विज़िट के दौरान बस बोलिए। Saathi फ़ॉर्म भरती है, खतरे के संकेत बताती है और रजिस्टर एंट्री तैयार करती है।',
    'घरभेटीत फक्त बोला. Saathi फॉर्म भरते, धोक्याची लक्षणे सांगते आणि रजिस्टर नोंद तयार करते.',
    'Just talk during the home visit. Saathi fills the form, flags danger signs and prepares the register entry.',
  ),
  'how_label': ('कैसे काम करता है', 'हे कसे चालते', 'How it works'),
  'how_title': (
    'तीन कदम। कुछ लिखना नहीं।',
    'तीन पायऱ्या. काहीही लिहायचे नाही.',
    'Three steps. Nothing to write.',
  ),
  's1_title': ('भाषा चुनें', 'भाषा निवडा', 'Choose a language'),
  's1_desc': (
    'सेटिंग्स में हिंदी, मराठी या English चुनें। Saathi उसी भाषा में बात करेगी।',
    'सेटिंग्जमध्ये हिंदी, मराठी किंवा English निवडा. Saathi त्याच भाषेत बोलेल.',
    'Pick Hindi, Marathi or English in Settings. Saathi talks in that language.',
  ),
  's2_title': ('विज़िट शुरू करें', 'भेट सुरू करा', 'Start the visit'),
  's2_desc': (
    'बीच वाला बड़ा बटन दबाएँ, माइक की अनुमति दें। हरा बिंदु दिखे तो बोलिए।',
    'मधले मोठे बटण दाबा, माइकला परवानगी द्या. हिरवा ठिपका दिसला की बोला.',
    'Tap the big round button and allow the microphone. When the dot is green, speak.',
  ),
  's3_title': ('बात करते-करते भरें', 'बोलता-बोलता भरा', 'Talk it through'),
  's3_desc': (
    'जैसे ANM को बताती हैं वैसे बोलिए। फ़ॉर्म खुद भरता है, टैप करके बदल भी सकती हैं।',
    'ANM ला सांगता तसे बोला. फॉर्म आपोआप भरतो, टॅप करून बदलूही शकता.',
    'Speak as you would to the ANM. The form fills itself, and you can tap to change anything.',
  ),
  'footer_line': (
    'ASHA के लिए बना। कम कागज़, ज़्यादा देखभाल।',
    'ASHA साठी बनवले. कमी कागद, जास्त काळजी.',
    'Made for ASHA workers. Less paperwork, more care.',
  ),
  'current_step': ('अभी का चरण', 'सध्याचा टप्पा', 'Current step'),
  'live_record': ('विज़िट रिकॉर्ड', 'भेटीची नोंद', 'Visit record'),
  'hint_listening': ('अब बोलिए', 'आता बोला', 'Speak now'),
  'hint_speaking': (
    'सुनिए, फिर जवाब दीजिए',
    'ऐका, मग उत्तर द्या',
    'Listen, then answer',
  ),
  'hint_thinking': ('एक पल…', 'एक क्षण…', 'One moment…'),
  'hint_you': (
    'बोलती रहिए, रुकने पर Saathi जवाब देगी',
    'बोलत राहा, थांबल्यावर Saathi उत्तर देईल',
    'Keep talking; Saathi answers when you pause',
  ),
  'hint_muted': (
    'माइक बटन दबाकर चालू करें',
    'माइक बटण दाबून चालू करा',
    'Tap the mic button to turn it on',
  ),
  'hint_waiting': (
    'कुछ सेकंड में जुड़ रही है',
    'काही सेकंदात जोडत आहे',
    'Connecting in a few seconds',
  ),
  'starting': ('जुड़ रहे हैं…', 'जोडत आहे…', 'Connecting…'),
  'end_visit': ('विज़िट खत्म करें', 'भेट संपवा', 'End visit'),
  'tap_to_end': (
    'विज़िट खत्म करने के लिए दबाएँ',
    'भेट संपवण्यासाठी टॅप करा',
    'Tap to end the visit',
  ),
  'live_capture': ('लाइव विज़िट', 'थेट भेट नोंद', 'Live visit capture'),
  'brand_subtitle': (
    'ANC विज़िट सहायक',
    'ANC गृहभेट सहाय्यक',
    'ANC Visit Assistant',
  ),
  'top_badge': (
    'आशा · ANC गृह-भ्रमण',
    'आशा · ANC गृहभेट',
    'ASHA · ANC home visits',
  ),
  'hero_l2_prefix': ('फ़ॉर्म ', 'फॉर्म ', 'The form '),
  'hero_l2_highlight': ('अपने-आप भरेगा।', 'आपोआप भरेल.', 'fills itself.'),
  'vp1': (
    'ANC फ़ॉर्म अपने-आप भरे',
    'ANC फॉर्म आपोआप भरतो',
    'Auto-fills ANC form',
  ),
  'vp2': (
    'खतरे के संकेत पहचाने',
    'धोक्याची लक्षणे ओळखतो',
    'Flags danger signs',
  ),
  'vp3': ('रजिस्टर के लिए तैयार', 'रजिस्टरसाठी तयार', 'Register ready'),
  'voice_ready': ('आवाज़ तैयार', 'आवाज तयार', 'Voice ready'),
  'voice_unavailable': (
    'आवाज़ उपलब्ध नहीं',
    'आवाज उपलब्ध नाही',
    'Voice unavailable',
  ),
  'footer_note': (
    'ASHA कार्यकर्ताओं के लिए प्यार से बनाया · माँ और नवजात की देखभाल',
    'ASHA कार्यकर्त्यांसाठी काळजीपूर्वक बनवले · माता व नवजात काळजी',
    'Designed with care for ASHA health workers · Maternal & Newborn Support',
  ),
  'lang_title': ('भाषा चुनें', 'भाषा निवडा', 'Choose language'),
  'lang_desc': (
    'आवाज़ और फ़ॉर्म की भाषा',
    'आवाज आणि फॉर्मची भाषा',
    'Language for voice & forms',
  ),
  'settings_desc': (
    'फ़ील्ड विज़िट के लिए Saathi सेट करें',
    'फील्ड भेटींसाठी Saathi सेट करा',
    'Set up Saathi for your field visits',
  ),
  'done': ('हो गया', 'झाले', 'Done'),
  'lang_switched': ('भाषा बदली:', 'भाषा बदलली:', 'Language switched to'),
  'active_profile': (
    'सक्रिय प्रोफ़ाइल:',
    'सक्रिय प्रोफाइल:',
    'Active profile:',
  ),
  'settings': ('सेटिंग्स', 'सेटिंग्ज', 'Settings'),
  'change': ('बदलें', 'बदला', 'Change'),
  'tap_to_start': (
    'विज़िट शुरू करने के लिए दबाएँ',
    'भेट सुरू करण्यासाठी दाबा',
    'Tap to start the visit',
  ),
  'language_desc': (
    'Saathi इसी भाषा में सुनेगी, बोलेगी और फ़ॉर्म दिखाएगी।',
    'Saathi याच भाषेत ऐकेल, बोलेल आणि फॉर्म दाखवेल.',
    'Saathi listens, speaks and labels the form in this language.',
  ),
  'manual_desc': (
    'टोकन सर्वर के बिना जुड़ने के लिए LiveKit URL और टोकन डालें।',
    'टोकन सर्व्हरशिवाय जोडण्यासाठी LiveKit URL आणि टोकन टाका.',
    'Join without the token server: paste a LiveKit URL and participant token.',
  ),
  'connect': ('कनेक्ट करें', 'कनेक्ट करा', 'Connect'),
  'advanced': ('उन्नत', 'प्रगत', 'Advanced'),
  'mute_speaking': (
    'Saathi बोलते समय माइक बंद',
    'Saathi बोलताना माइक बंद',
    'Mute mic while Saathi speaks',
  ),
  'mute_speaking_desc': (
    'शोर से Saathi बीच में नहीं रुकेगी। उसे आवाज़ से रोक नहीं पाएँगी; टैप काम करेगा।',
    'आवाजामुळे Saathi मध्येच थांबणार नाही. तिला आवाजाने थांबवता येणार नाही; टॅप चालेल.',
    'Background noise won\'t cut Saathi off. You can\'t interrupt her by voice; taps still work.',
  ),
  'profile': ('साथी प्रोफ़ाइल', 'साथी प्रोफाइल', 'Saathi profile'),
  'profile_desc': (
    'अपना नाम चुनें। आपकी महिलाओं की सूची और विज़िट इसी से जुड़ी हैं।',
    'तुमचे नाव निवडा. तुमच्या महिलांची यादी आणि भेटी याच्याशी जोडलेल्या आहेत.',
    'Choose your name. Your list of women and your visits belong to it.',
  ),
  'choose_profile': (
    'पहले सेटिंग्स में अपना नाम चुनें',
    'आधी सेटिंग्जमध्ये तुमचे नाव निवडा',
    'First choose your name in Settings',
  ),
  'recent_visits': ('हाल की विज़िट', 'अलीकडच्या भेटी', 'Recent visits'),
  'visits': ('विज़िट', 'भेटी', 'Visits'),
  'upcoming_visits': ('आने वाली विज़िट', 'पुढील भेटी', 'Upcoming'),
  'urgent_only': ('सिर्फ़ तुरंत वाली', 'फक्त तातडीच्या', 'Urgent only'),
  'no_upcoming': (
    'अभी कोई आने वाली विज़िट नहीं। विज़िट पूरी होने पर अगली तारीख यहाँ दिखेगी।',
    'अजून पुढील भेट नाही. भेट पूर्ण झाल्यावर पुढची तारीख इथे दिसेल.',
    'Nothing due yet. After a visit, her next visit date shows up here.',
  ),
  'no_urgent': (
    'कोई तुरंत वाली विज़िट नहीं।',
    'तातडीची भेट नाही.',
    'No urgent visits.',
  ),
  'today': ('आज', 'आज', 'Today'),
  'her_visits': ('इनकी सभी विज़िट', 'हिच्या सर्व भेटी', 'All her visits'),
  'visit_history': ('विज़िट का इतिहास', 'भेटींचा इतिहास', 'Visit history'),
  'no_history': (
    'अभी कोई सेव विज़िट नहीं।',
    'अजून एकही सेव्ह भेट नाही.',
    'No saved visits yet.',
  ),
  'trend': ('बदलाव', 'बदल', 'Trend'),
  'due_today': ('आज की विज़िट', 'आजच्या भेटी', 'Due today'),
  'no_match': (
    'इसमें कोई विज़िट नहीं।',
    'यात एकही भेट नाही.',
    'No visits here.',
  ),
  'try_saying': ('ऐसे बोलकर देखें', 'असे बोलून पहा', 'Try saying'),
  'try_hint': (
    'विज़िट शुरू करें, फिर एक-एक करके बोलें। हर सवाल का जवाब टैप करके भी दे सकती हैं।',
    'भेट सुरू करा, मग एकेक करून बोला. प्रत्येक प्रश्नाचे उत्तर टॅप करूनही देता येते.',
    'Start a visit, then say these one at a time. You can also tap any answer.',
  ),
  'try_name': (
    'स्क्रीन पर दिखी सूची से महिला का नाम',
    'स्क्रीनवरील यादीतून महिलेचे नाव',
    "The woman's name from the list on screen",
  ),
  'try_vitals': (
    '"BP 150 by 100, Hb साढ़े नौ, वज़न 54 किलो"',
    '"BP 150 बाय 100, Hb साडे नऊ, वजन 54 किलो"',
    '"BP 150 by 100, Hb 9.5, weight 54 kilos"',
  ),
  'try_danger': (
    '"हाँ, सिरदर्द रहता है"',
    '"हो, डोकेदुखी आहे"',
    '"Yes, she has a headache"',
  ),
  'try_birth': (
    '"डिलीवरी PHC में होगी, गाड़ी का इंतज़ाम है"',
    '"प्रसूती PHC मध्ये, गाडीची सोय आहे"',
    '"Delivery at the PHC, transport is arranged"',
  ),
  'try_confirm': ('"हाँ, सही है"', '"हो, बरोबर आहे"', '"Yes, that\'s correct"'),
  'overdue': ('तारीख निकल गई', 'मुदत टळली', 'Overdue'),
  'no_visits': (
    'अभी कोई विज़िट नहीं। पहली विज़िट पूरी करने पर यहाँ दिखेगी।',
    'अजून एकही भेट नाही. पहिली भेट पूर्ण झाल्यावर इथे दिसेल.',
    'No visits yet. Your first confirmed visit will show up here.',
  ),
  'next_due': ('अगली विज़िट', 'पुढची भेट', 'Next visit'),
  'month': ('महीना', 'महिना', 'Month'),
  'years': ('साल', 'वर्षे', 'yrs'),
  'visit_details': ('विज़िट का विवरण', 'भेटीचा तपशील', 'Visit details'),
  'danger_signs': ('खतरे के संकेत', 'धोक्याची लक्षणे', 'Danger signs'),
  'none': ('कोई नहीं', 'काही नाही', 'None'),
  'medicines': ('दवाइयाँ', 'औषधे', 'Medicines'),
  'delivery': ('प्रसव', 'प्रसूती', 'Delivery'),
  'paperwork': ('बने हुए रिकॉर्ड', 'तयार नोंदी', 'Paperwork generated'),
  'weight': ('वज़न', 'वजन', 'Weight'),
  'checkups': ('ANC चेकअप', 'ANC तपासण्या', 'ANC check-ups'),
  'retry': ('फिर कोशिश करें', 'पुन्हा प्रयत्न करा', 'Try again'),
  'urgent': ('तुरंत', 'तातडीचे', 'Urgent'),
  'high': ('ज़्यादा जोखिम', 'जास्त धोका', 'High risk'),
  'normal': ('सामान्य', 'सामान्य', 'Normal'),
  'notice_saved': ('विज़िट सेव हो गई ✓', 'भेट सेव्ह झाली ✓', 'Visit saved ✓'),
  'notice_idle': (
    'देर तक कोई आवाज़ नहीं आई, विज़िट बंद की गई (सेव नहीं हुई)',
    'बराच वेळ आवाज नाही, भेट बंद केली (सेव्ह झाली नाही)',
    'Visit ended after no reply for a while (not saved)',
  ),
  'notice_max_duration': (
    'समय-सीमा पूरी, विज़िट बंद की गई (सेव नहीं हुई)',
    'वेळेची मर्यादा संपली, भेट बंद केली (सेव्ह झाली नाही)',
    'Visit time limit reached (not saved)',
  ),
  'notice_hidden': (
    'ऐप बंद रहने से विज़िट बंद की गई (सेव नहीं हुई)',
    'अ‍ॅप बंद राहिल्याने भेट बंद केली (सेव्ह झाली नाही)',
    'Visit ended because the app was in the background (not saved)',
  ),
  'start': ('विज़िट शुरू करें', 'भेट सुरू करा', 'Start visit'),
  'manual': ('मैन्युअल कनेक्ट', 'मॅन्युअल कनेक्ट', 'Connect manually'),
};

/// Native name shown in the language picker.
String languageName(AppLanguage l) => switch (l) {
  AppLanguage.hi => 'हिंदी',
  AppLanguage.mr => 'मराठी',
  AppLanguage.en => 'English',
};

extension AppLanguageText on AppLanguage {
  /// The word in this language only.
  String tr(String key) {
    final (hi, mr, en) = _t[key]!;
    return switch (this) {
      AppLanguage.hi => hi,
      AppLanguage.mr => mr,
      AppLanguage.en => en,
    };
  }

  /// "local · English" for Hindi/Marathi, English alone for English.
  String bi(String key) => this == AppLanguage.en
      ? tr(key)
      : '${tr(key)} · ${AppLanguage.en.tr(key)}';
}
