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
	"sound": ["Sound", "الصوت", "Son"], "picture": ["Graphics", "الرسوم", "Image"], "auto": ["Auto", "تلقائي", "Auto"], "sharp": ["Sharp", "دقيقة", "Nette"], "fast": ["Fast", "سريعة", "Rapide"],
	"words": ["Language", "اللغة", "Langue"], "engine": ["Engine", "المحرّك", "Moteur"], "engine_new": ["New", "جديد", "Nouveau"], "engine_old": ["Classic", "قديم", "Classique"],
	"engine_note": ["Close the game and open it again to change the engine", "أغلق اللعبة وافتحها من جديد لتغيير المحرّك", "Fermez puis rouvrez le jeu pour changer de moteur"],
	"b_title": ["Buttons", "الأزرار", "Boutons"], "b_change": ["Customise", "تخصيص", "Modifier"], "b_all": ["All buttons", "كل الأزرار", "Tous les boutons"],
	"b_size": ["Size", "الحجم", "Taille"], "b_see": ["Visibility", "الوضوح", "Visibilité"], "b_left": ["Left-handed", "لليد اليسرى", "Gaucher"], "b_right": ["Right-handed", "لليد اليمنى", "Droitier"],
	"b_reset": ["Reset this", "إعادة هذا الزر", "Réinitialiser"], "b_reset_all": ["Reset all", "إعادة الكل", "Tout réinitialiser"], "b_done": ["Done", "تم", "Terminé"],
	"b_how": ["Drag a button to move it. Tap empty space to change all of them.", "اسحب الزر لتحريكه. المس مكانًا فارغًا لتغيير الكل.", "Glisse un bouton pour le déplacer. Touche un endroit vide pour les changer tous."],
	"b_crowded": ["The red buttons are touching each other", "الأزرار الحمراء متلاصقة", "Les boutons rouges se touchent"],
	"b_fire": ["Shoot", "إطلاق", "Tirer"], "b_fire_l": ["Shoot (second)", "إطلاق (ثانٍ)", "Tirer (second)"], "b_low": ["Crouch", "انحناء", "S'accroupir"], "b_roll": ["Roll", "تدحرج", "Roulade"],
	"b_load": ["Reload", "تلقيم", "Recharger"], "b_grenade": ["Grenade", "قنبلة", "Grenade"], "b_bandage": ["Bandage", "ضمادة", "Pansement"], "b_swap": ["Change gun", "تبديل السلاح", "Changer d'arme"],
	"b_act": ["Take, talk, knife", "أخذ، كلام، سكين", "Prendre, parler, couteau"], "b_ord_go": ["Order: stay or follow", "أمر: ابقَ أو اتبعني", "Ordre : reste ou suis-moi"], "b_ord_hit": ["Order: attack", "أمر: هجوم", "Ordre : attaque"],
	"b_pause": ["Pause", "توقف", "Pause"], "b_map": ["Map", "الخريطة", "Carte"],
	"aim": ["Aim", "التصويب", "Visée"], "aim_lock": ["Lock-on", "تلقائي", "Verrouillée"], "aim_free": ["Manual", "يدوي", "Manuelle"],
	"hard": ["Level", "المستوى", "Niveau"], "hard_0": ["Story", "قصة", "Histoire"], "hard_1": ["Fighter", "مقاتل", "Combattant"], "hard_2": ["Legend", "أسطورة", "Légende"],
	"map": ["The valley", "الوادي", "La vallée"], "back": ["Back", "رجوع", "Retour"],
	"gear": ["Gear", "العتاد", "Équipement"], "gear_have": ["%d supplies", "%d مؤونة", "%d provisions"], "gear_buy": ["Buy (%d)", "خذ (%d)", "Prendre (%d)"], "got_gear": ["+%d supplies for your gear", "+%d مؤونة لعتادك", "+%d provisions pour l'équipement"],
	"u_steady": ["Steady hands", "يد ثابتة", "Main sûre"], "u_steady_do": ["The aim turns gold sooner", "يصير التصويب ذهبيًا أسرع", "La visée devient dorée plus vite"],
	"u_bolt": ["Quick bolt", "ترباس سريع", "Culasse rapide"], "u_bolt_do": ["Shoot again and reload faster", "إطلاق وتلقيم أسرع", "Tirer et recharger plus vite"],
	"u_coat": ["Thick kachabia", "قشابية سميكة", "Kachabia épaisse"], "u_coat_do": ["Every hit hurts less", "كل إصابة تؤلم أقل", "Chaque coup fait moins mal"],
	"u_steps": ["Soft soles", "نعل خفيف", "Semelles souples"], "u_steps_do": ["Quieter, and faster while crouched", "أهدأ، وأسرع وأنت منحنٍ", "Plus silencieux, plus rapide accroupi"],
	"u_medic": ["Clean bandages", "ضمادات نظيفة", "Pansements propres"], "u_medic_do": ["A bandage heals more", "الضمادة تشفي أكثر", "Un pansement soigne davantage"],
	"u_pouch": ["Deep pouch", "جراب عميق", "Grande sacoche"], "u_pouch_do": ["More rounds from bodies, start with grenades", "رصاص أكثر من القتلى، وتبدأ ومعك قنابل", "Plus de cartouches sur les corps, des grenades dès le départ"],
	"s_truck": ["The supply truck", "شاحنة المؤونة", "Le camion"], "s_prisoner": ["The prisoner", "الأسير", "Le prisonnier"], "s_farm": ["The farm", "المزرعة", "La ferme"],
	"m_truck": ["A supply truck has stopped on the road", "شاحنة مؤونة واقفة على الطريق", "Un camion de ravitaillement est arrêté sur la route"],
	"m_truck_do": ["Blow up the truck, or stop its guards: %d left", "فجّر الشاحنة أو اقضِ على حراسها: بقي %d", "Fais sauter le camion ou élimine ses gardes : %d"],
	"m_prisoner": ["They are holding a farmer in the ruin", "يحتجزون فلاحًا في الخربة", "Ils retiennent un paysan dans la ruine"], "m_prisoner_do": ["Free the farmer", "حرّر الفلاح", "Libère le paysan"],
	"m_prisoner_tells": ["He marked the hidden caches on your map", "علّم لك المخابئ على الخريطة", "Il a marqué les caches sur ta carte"],
	"m_farm": ["Soldiers are coming to burn the farm!", "جنود قادمون لحرق المزرعة!", "Des soldats viennent brûler la ferme !"], "m_farm_do": ["Save the farm: %d soldiers, burnt %d%%", "أنقذ المزرعة: %d جنود، احترق %d%%", "Sauve la ferme : %d soldats, brûlée à %d%%"],
	"m_farm_lost": ["The farm is lost", "ضاعت المزرعة", "La ferme est perdue"], "m_done": ["Well done!", "أحسنت!", "Bien joué !"],
	"loading": ["Loading", "جارٍ التحميل", "Chargement"], "language": ["Language", "اللغة", "Langue"], "on": ["On", "يعمل", "Oui"], "off": ["Off", "مغلق", "Non"], "skip": ["Skip", "تخطّ", "Passer"],
	"dead": ["Mourad has fallen", "سقط مراد", "Mourad est tombé"], "dead_sub": ["The mountain remembers.", "الجبل لا ينسى.", "La montagne se souvient."],
	"film_skip": ["Skip", "تخطّي", "Passer"], "film_ch": ["Chapter one", "الفصل الأول", "Chapitre un"], "film_ch_low": ["Smoke over Tala", "دخان فوق تالة", "Fumée sur Tala"], "officer": ["Captain", "النقيب", "Capitaine"],
	"film_end": ["End of chapter one", "نهاية الفصل الأول", "Fin du chapitre un"],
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
	"whistle": ["The officer has called the others!", "الضابط نادى البقية!", "L'officier a appelé les autres !"],
	"officer_down": ["Officer down. They hesitate!", "سقط الضابط. إنهم يترددون!", "Officier à terre. Ils hésitent !"],
	"do_come": ["Come with me", "تعال معي", "Viens avec moi"], "comes": ["%s comes with you", "%s معك الآن", "%s vient avec toi"],
	"ord_stay": ["Hold here", "ابقوا هنا", "Restez ici"], "ord_follow": ["Follow me", "اتبعوني", "Suivez-moi"], "ord_hit": ["Take him!", "عليك به!", "Occupe-toi de lui !"],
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
	"h_aim_touch": ["The nearest enemy is marked. Red button to shoot, right stick to pick another", "أقرب عدو عليه علامة. الزر الأحمر للإطلاق، والعصا اليمنى لاختيار غيره", "L'ennemi le plus proche est marqué. Bouton rouge pour tirer, stick droit pour en choisir un autre"],
	"h_aim_pc": ["Mouse to aim, left button to fire, R to reload", "الفأرة للتصويب، الزر الأيسر للإطلاق، R للتلقيم", "Souris pour viser, clic gauche pour tirer, R pour recharger"],
	"h_hide": ["Crouch in bushes and tall grass: they will not see you", "انحنِ بين الشجيرات والعشب العالي ولن يروك", "Accroupis-toi dans les buissons et l'herbe haute : ils ne te verront pas"],
	"h_knife": ["Come up behind a guard, crouched, and use the knife", "اقترب من الحارس من الخلف منحنيًا واستعمل السكين", "Approche un garde par-derrière, accroupi, et sers-toi du couteau"],
	"h_cover": ["Low walls stop bullets while you crouch", "الجدران المنخفضة تحميك من الرصاص وأنت منحنٍ", "Les murets arrêtent les balles quand tu es accroupi"],
	"h_nade": ["Grenade! Run or roll out of the red ring", "قنبلة! اجرِ أو تدحرج خارج الدائرة الحمراء", "Grenade ! Cours ou roule hors du cercle rouge"],
	"h_come": ["Talk to Meziane if you want him with you", "كلّم مزيان إن أردته معك", "Parle à Meziane si tu veux qu'il t'accompagne"],
	"h_orders": ["Top left: hold or follow, and attack the marked man", "أعلى اليسار: ابقَ أو اتبعني، وهاجم العدو المعلّم", "En haut à gauche : rester ou suivre, et attaquer l'homme marqué"],
	"h_map": ["The map, top right, shows what else needs you in the valley", "الخريطة، أعلى اليمين، تُريك من يحتاجك أيضًا في الوادي", "La carte, en haut à droite, montre qui d'autre a besoin de toi"],
	"h_gap": ["The wire is cut on the west side", "السلك مقطوع من الجهة الغربية", "Le barbelé est coupé du côté ouest"],
	# People
	"mourad": ["Mourad", "مراد", "Mourad"], "lakhdar": ["Si Lakhdar", "سي لخضر", "Si Lakhdar"], "meziane": ["Meziane", "مزيان", "Meziane"], "yanis": ["Yanis", "يانيس", "Yanis"], "sergeant": ["Sergeant", "الرقيب", "Sergent"],
	"t_open_1": ["They came at dawn. By noon, Tala was smoke.", "جاو مع الفجر. وكي وصل نص النهار، تالة ولات دخان.", "Ils sont venus à l'aube. À midi, Tala n'était plus que fumée."],
	"t_open_2": ["I was up on the hill with the goats. I saw all of it.", "كنت فوق الجبل مع المعيز. شفت كلش.", "J'étais sur la colline avec les chèvres. J'ai tout vu."],
	"t_open_3": ["They took Yanis with them. He looked back. Only once.", "وداو يانيس معاهم. تلفت لورا، مرة وحدة برك.", "Ils ont emmené Yanis. Il s'est retourné. Une seule fois."],
	"t_l_1": ["You are the shepherd's boy. Mourad.", "نتا ولد الراعي. مراد.", "Tu es le fils du berger. Mourad."],
	"t_i_1": ["They took my brother.", "داو خويا.", "Ils ont pris mon frère."],
	"t_l_2": ["Then he is at the outpost, past the road. Alive, if they think he knows something.", "راه في المركز، من ورا الطريق. مازال حي، إذا راهم يحسبوه يعرف حاجة.", "Alors il est au poste, après la route. Vivant, s'ils croient qu'il sait quelque chose."],
	"t_l_3": ["This rifle was mine in another people's war. Five rounds. Make each one count.", "هاد المكحلة كانت تاعي، في حرب ناس وحدخرين. خمس قرطاسات. ما تضيع حتى وحدة.", "Ce fusil était le mien dans la guerre des autres. Cinq cartouches. Que chacune compte."],
	"t_i_2": ["I have never shot at a man.", "عمري ما تيريت على راجل.", "Je n'ai jamais tiré sur un homme."],
	"t_l_5": ["Good. The day it comes easy, give me back my rifle.", "مليح. نهار تولي ساهلة عليك، رجعلي مكحلتي.", "Bien. Le jour où ce sera facile, rends-moi mon fusil."],
	"t_l_4": ["Two guards at the bridge. Take them quietly. I will be on the ridge.", "زوج عساسين عند القنطرة. بلا حس. نستناك فوق الكدية.", "Deux gardes au pont. Sans bruit. Je serai sur la crête."],
	"t_r_1": ["So the boy crossed the bridge.", "إيه... الصغير قطع القنطرة.", "Alors le petit a passé le pont."],
	"t_r_2": ["A patrol comes down the road from the east. Five men and a sergeant.", "دورية جاية من الشرق، مع الطريق. خمسة عساكر وسرجان.", "Une patrouille arrive par la route, de l'est. Cinq hommes et un sergent."],
	"t_r_3": ["We shoot when you shoot. Not before. Let them come close.", "نضربو كي تضرب نتا. ماشي قبل. خليهم يقربو.", "On tire quand tu tires. Pas avant. Laisse-les approcher."],
	"t_a_1": ["Good. Take what they carried. The army that burned your house pays for your bullets now.", "مليح. ادي واش كانو رافدين. اللي حرقو دارك، هوما اللي يخلصو قرطاسك ضرك.", "Bien. Prends ce qu'ils portaient. L'armée qui a brûlé ta maison paie tes balles, maintenant."],
	"t_a_2": ["The outpost calls for help by radio. Here is a charge. Kill the radio first, then get your brother.", "المركز يعيط للنجدة بالراديو. هاك هاد البارود. سكت الراديو اللول، ومن بعد جيب خوك.", "Le poste appelle des renforts par radio. Voici une charge. La radio d'abord, ton frère ensuite."],
	"t_a_3": ["You are not coming?", "ما تجيوش معايا؟", "Vous ne venez pas ?"],
	"t_a_4": ["Three men are a battle. One man is a shadow. We will hold the forest for you.", "ثلاثة رجال، معركة. راجل واحد، ظل. حنا نحرسولك الغابة.", "Trois hommes, c'est une bataille. Un seul, c'est une ombre. On tient la forêt pour toi."],
	"t_y_1": ["Mourad? They said everyone was dead.", "مراد؟ قالولي كامل ماتو.", "Mourad ? Ils disaient que tout le monde était mort."],
	"t_y_2": ["Not everyone. Can you run?", "ماشي كامل. تقدر تجري؟", "Pas tout le monde. Tu peux courir ?"],
	"t_y_3": ["Behind you. Always.", "موراك. ديما.", "Derrière toi. Toujours."],
	"t_c_1": ["This morning you kept goats.", "اليوم الصباح، كنت ترعى المعيز.", "Ce matin, tu gardais des chèvres."],
	"t_c_2": ["And tomorrow?", "وغدوة؟", "Et demain ?"],
	"t_c_3": ["Tomorrow, you are the mountain.", "غدوة، نتا هو الجبل.", "Demain, tu es la montagne."],
	"t_c_4": ["They will come back.", "راح يرجعو.", "Ils reviendront."],
	"t_c_5": ["Let them. We are here.", "خليهم يرجعو. حنا هنا.", "Qu'ils viennent. Nous sommes là."],
	"t_o_1": ["Bring me the shepherd.", "جيبولي الراعي.", "Amenez-moi le berger."],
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
