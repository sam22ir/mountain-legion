extends Node
## Every word the player reads, in each language. Tr.t("key") gives the current one.

signal changed

const LANGS := ["en", "ar", "fr"]
const NAMES := {"en": "English", "ar": "العربية", "fr": "Français"}

const TEXT := {
	"title": ["Mountain Legion", "فيلق الجبل", "La Légion des montagnes"],
	"title_sub": ["Chapter one: Ash", "الفصل الأول: رماد", "Chapitre un : Cendres"],
	"play": ["Begin", "ابدأ", "Commencer"], "continue": ["Continue", "متابعة", "Continuer"], "again": ["Try again", "أعد المحاولة", "Réessayer"],
	"restart": ["Start over", "من البداية", "Recommencer"], "resume": ["Resume", "العودة للعبة", "Reprendre"], "pause": ["Paused", "توقف", "Pause"],
	"sound": ["Sound", "الصوت", "Son"], "language": ["Language", "اللغة", "Langue"], "on": ["On", "يعمل", "Oui"], "off": ["Off", "مغلق", "Non"], "skip": ["Skip", "تخطّ", "Passer"],
	"dead": ["Idir has fallen", "سقط إيدير", "Idir est tombé"], "dead_sub": ["The mountain remembers.", "الجبل لا ينسى.", "La montagne se souvient."],
	"won": ["You reached the mountain", "وصلت إلى الجبل", "Tu as atteint la montagne"],
	"won_sub": ["Yanis is free. Tomorrow the whole valley will know your name.", "يانيس حر. غدًا سيعرف الوادي كله اسمك.", "Yanis est libre. Demain, toute la vallée connaîtra ton nom."],
	"stat_time": ["Time", "الوقت", "Temps"], "stat_shots": ["Shots fired", "الطلقات", "Tirs"], "stat_kills": ["Soldiers down", "الجنود الذين سقطوا", "Soldats à terre"],
	"stat_quiet": ["Never seen", "دون أن يراك أحد", "Jamais vu"], "stat_letters": ["Letters found", "الرسائل", "Lettres trouvées"],
	# Buttons and prompts
	"do_talk": ["Talk", "تكلّم", "Parler"], "do_take": ["Take", "خذ", "Prendre"], "do_knife": ["Knife", "سكين", "Couteau"], "do_charge": ["Place charge", "ضع المتفجرات", "Poser la charge"],
	"do_free": ["Break the lock", "اكسر القفل", "Briser le verrou"], "do_read": ["Read", "اقرأ", "Lire"], "do_swap": ["Take gun", "خذ السلاح", "Prendre l'arme"],
	"got_ammo": ["+%d rounds", "+%d طلقات", "+%d cartouches"], "got_grenade": ["+%d grenades", "+%d قنابل", "+%d grenades"], "got_bandage": ["+%d bandages", "+%d ضمادات", "+%d bandages"],
	"empty": ["No ammunition", "لا ذخيرة", "Plus de munitions"], "checkpoint": ["Progress saved", "تم الحفظ", "Progression sauvegardée"],
	"radio_call": ["They are calling for help on the radio!", "إنهم يطلبون النجدة بالراديو!", "Ils appellent des renforts par radio !"], "came": ["More soldiers at the gate!", "جنود جدد عند البوابة!", "D'autres soldats à la porte !"],
	"seen": ["Seen!", "كشفوك!", "Repéré !"],
	"quiet": ["Hidden", "مختبئ", "Caché"],
	# Goals
	"g_talk": ["Find Si Lakhdar by the well", "ابحث عن سي لخضر قرب البئر", "Retrouve Si Lakhdar près du puits"],
	"g_bridge": ["Cross the bridge. Deal with the guards", "اعبر الجسر وتخلّص من الحراس", "Traverse le pont. Occupe-toi des gardes"],
	"g_ridge": ["Meet the others on the ridge", "التحق بالآخرين على التلة", "Rejoins les autres sur la crête"],
	"g_wait": ["Hide by the road and wait for the patrol", "اختبئ قرب الطريق وانتظر الدورية", "Cache-toi près de la route et attends la patrouille"],
	"g_ambush": ["Ambush the patrol", "انصب كمينًا للدورية", "Attaque la patrouille"],
	"g_radio": ["Get into the outpost and blow up the radio", "تسلّل إلى المركز وفجّر الراديو", "Entre dans le poste et fais sauter la radio"],
	"g_run": ["Get clear of the charge!", "ابتعد عن المتفجرات!", "Éloigne-toi de la charge !"],
	"g_brother": ["Free Yanis from the cell", "حرّر يانيس من الزنزانة", "Libère Yanis de la cellule"],
	"g_cave": ["Lead Yanis to the cave in the north-west", "خذ يانيس إلى المغارة شمال غرب", "Mène Yanis à la grotte, au nord-ouest"],
	# Hints
	"h_move_touch": ["Left thumb to move. A small push walks quietly", "الإبهام الأيسر للحركة. الدفع الخفيف مشي بهدوء", "Pouce gauche pour bouger. Doucement, tu marches sans bruit"],
	"h_move_pc": ["WASD to move, Shift to sprint, C to crouch", "WASD للحركة، Shift للركض، C للانحناء", "WASD pour bouger, Maj pour courir, C pour s'accroupir"],
	"h_aim_touch": ["Right thumb to aim. Push to the edge to fire", "الإبهام الأيمن للتصويب. ادفع إلى الحافة لتطلق", "Pouce droit pour viser. Pousse au bord pour tirer"],
	"h_aim_pc": ["Mouse to aim, left button to fire, R to reload", "الفأرة للتصويب، الزر الأيسر للإطلاق، R للتلقيم", "Souris pour viser, clic gauche pour tirer, R pour recharger"],
	"h_hide": ["Crouch in bushes and tall grass: they will not see you", "انحنِ بين الشجيرات والعشب العالي ولن يروك", "Accroupis-toi dans les buissons et l'herbe haute : ils ne te verront pas"],
	"h_knife": ["Come up behind a guard, crouched, and use the knife", "اقترب من الحارس من الخلف منحنيًا واستعمل السكين", "Approche un garde par-derrière, accroupi, et sers-toi du couteau"],
	"h_cover": ["Low walls stop bullets while you crouch", "الجدران المنخفضة تحميك من الرصاص وأنت منحنٍ", "Les murets arrêtent les balles quand tu es accroupi"],
	"h_gap": ["The wire is cut on the west side", "السلك مقطوع من الجهة الغربية", "Le barbelé est coupé du côté ouest"],
	# People
	"idir": ["Idir", "إيدير", "Idir"], "lakhdar": ["Si Lakhdar", "سي لخضر", "Si Lakhdar"], "meziane": ["Meziane", "مزيان", "Meziane"], "yanis": ["Yanis", "يانيس", "Yanis"], "sergeant": ["Sergeant", "الرقيب", "Sergent"],
	"t_open_1": ["They came at dawn. By noon, Tala was smoke.", "جاؤوا مع الفجر. وعند الظهر كانت تالة دخانًا.", "Ils sont venus à l'aube. À midi, Tala n'était plus que fumée."],
	"t_open_2": ["I was up on the hill with the goats. I saw all of it.", "كنت على التل مع الماعز. رأيت كل شيء.", "J'étais sur la colline avec les chèvres. J'ai tout vu."],
	"t_l_1": ["You are the shepherd's boy. Idir.", "أنت ابن الراعي. إيدير.", "Tu es le fils du berger. Idir."],
	"t_i_1": ["They took my brother.", "أخذوا أخي.", "Ils ont pris mon frère."],
	"t_l_2": ["Then he is at the outpost, past the road. Alive, if they think he knows something.", "إذن هو في المركز، وراء الطريق. حيّ، ما داموا يظنون أنه يعرف شيئًا.", "Alors il est au poste, après la route. Vivant, s'ils croient qu'il sait quelque chose."],
	"t_l_3": ["This rifle was mine in another people's war. Five rounds. Make each one count.", "هذه البندقية كانت لي في حرب ناس آخرين. خمس طلقات. لا تضيّع واحدة.", "Ce fusil était le mien dans la guerre des autres. Cinq cartouches. Que chacune compte."],
	"t_l_4": ["Two guards at the bridge. Take them quietly. I will be on the ridge.", "حارسان عند الجسر. تخلّص منهما بهدوء. سأنتظرك على التلة.", "Deux gardes au pont. Sans bruit. Je serai sur la crête."],
	"t_r_1": ["So the boy crossed the bridge.", "إذن عبر الفتى الجسر.", "Alors le petit a passé le pont."],
	"t_r_2": ["A patrol comes down the road from the east. Five men and a sergeant.", "دورية قادمة على الطريق من الشرق. خمسة رجال ورقيب.", "Une patrouille arrive par la route, de l'est. Cinq hommes et un sergent."],
	"t_r_3": ["We shoot when you shoot. Not before. Let them come close.", "نطلق حين تطلق. ليس قبل ذلك. دعهم يقتربون.", "On tire quand tu tires. Pas avant. Laisse-les approcher."],
	"t_a_1": ["Good. Take what they carried. The army that burned your house pays for your bullets now.", "جيد. خذ ما كانوا يحملون. الجيش الذي أحرق بيتك يدفع ثمن رصاصك الآن.", "Bien. Prends ce qu'ils portaient. L'armée qui a brûlé ta maison paie tes balles, maintenant."],
	"t_a_2": ["The outpost calls for help by radio. Here is a charge. Kill the radio first, then get your brother.", "المركز يطلب النجدة بالراديو. هذه متفجرات. أسكت الراديو أولًا، ثم خذ أخاك.", "Le poste appelle des renforts par radio. Voici une charge. La radio d'abord, ton frère ensuite."],
	"t_a_3": ["You are not coming?", "ألا تأتون معي؟", "Vous ne venez pas ?"],
	"t_a_4": ["Three men are a battle. One man is a shadow. We will hold the forest for you.", "ثلاثة رجال معركة. رجل واحد ظل. سنحمي لك الغابة.", "Trois hommes, c'est une bataille. Un seul, c'est une ombre. On tient la forêt pour toi."],
	"t_y_1": ["Idir? They said everyone was dead.", "إيدير؟ قالوا إن الجميع ماتوا.", "Idir ? Ils disaient que tout le monde était mort."],
	"t_y_2": ["Not everyone. Can you run?", "ليس الجميع. هل تستطيع الركض؟", "Pas tout le monde. Tu peux courir ?"],
	"t_y_3": ["Behind you. Always.", "وراءك. دائمًا.", "Derrière toi. Toujours."],
	"t_c_1": ["This morning you kept goats.", "هذا الصباح كنت ترعى الماعز.", "Ce matin, tu gardais des chèvres."],
	"t_c_2": ["And tomorrow?", "وغدًا؟", "Et demain ?"],
	"t_c_3": ["Tomorrow, you are the mountain.", "غدًا أنت الجبل.", "Demain, tu es la montagne."],
	"letter_1": ["\"Mother, the figs are late this year. Yanis says it is because you are not here to scold them.\"", "«أمي، تأخر التين هذا العام. يانيس يقول لأنك لست هنا لتوبّخيه.»", "« Mère, les figues tardent cette année. Yanis dit que c'est parce que tu n'es plus là pour les gronder. »"],
	"letter_2": ["\"Order 14: any village within a day's walk of an attack is to be considered hostile.\"", "«الأمر 14: كل قرية على مسيرة يوم من أي هجوم تُعتبر معادية.»", "« Ordre 14 : tout village à moins d'un jour de marche d'une attaque sera considéré comme hostile. »"],
	"letter_3": ["\"They told us we were bringing roads and schools. I have been here a year. I have built one fence.\"", "«قالوا لنا إننا نجلب الطرق والمدارس. مضت سنة وأنا هنا. لم أبنِ سوى سياج.»", "« On nous avait dit qu'on apportait des routes et des écoles. Un an que je suis ici. J'ai construit une clôture. »"],
}

var lang := "en"


func _ready() -> void:
	var c := ConfigFile.new()
	if c.load("user://settings.cfg") == OK:
		lang = c.get_value("game", "lang", "en")
	else:
		var sys := OS.get_locale_language()
		lang = sys if LANGS.has(sys) else "en"


func t(key: String) -> String:
	return TEXT[key][LANGS.find(lang)] if TEXT.has(key) else key


func set_lang(l: String) -> void:
	lang = l
	var c := ConfigFile.new()
	c.load("user://settings.cfg")
	c.set_value("game", "lang", l)
	c.save("user://settings.cfg")
	changed.emit()


func rtl() -> bool:
	return lang == "ar"
