/// Ordinary English a pilot talks in: never heard as a misspelt name. The
/// fuzzy pass once read "make money" as the commodity Maze, "popular" as the
/// Polar cooler, "starter" as Star EX and "station" as Stanton. A name said
/// right still matches, being matched exactly first; only a mishearing that
/// comes out as one of these words is no longer guessed at.
library;

import '../../domain/lore/exploration.dart' show singularWord;

/// True when [word] (normalized), its singular or the verb it is a form of
/// ("visited", "mining", "visits") is ordinary English. "visited" once read as
/// the ship 85X Limited, two letters off "limited".
bool isEverydayWord(String word) =>
    _everyday.contains(word) ||
    _everyday.contains(singularWord(word)) ||
    _verbStems(word).any(_everyday.contains);

/// What [word] would be without an -ed or -ing ending ("visited" -> "visit",
/// "mined" -> "mine", "stopped" -> "stop"); only for a word long enough that
/// the ending is one.
Iterable<String> _verbStems(String word) sync* {
  for (final ending in const ['ed', 'ing']) {
    if (word.length < ending.length + 3 || !word.endsWith(ending)) continue;
    final stem = word.substring(0, word.length - ending.length);
    yield stem;
    yield '${stem}e';
    final n = stem.length;
    if (n > 2 && stem[n - 1] == stem[n - 2]) yield stem.substring(0, n - 1);
  }
}

final Set<String> _everyday = _words.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toSet();

const _words = '''
able about above accept across act action active actually add afford after again against age ago agree ahead aim air alive all allow almost alone along already also always amount and angry animal another answer any anyone anything appear apply area arm armor arrive art ask attack avoid away
back bad bag balance ball band bank bar base basic be bear beat beautiful because become bed before begin behind believe best better between big bill bit black blade blood blow blue board boat body bomb bond bone book boost border born borrow boss both bottom bounty box boy brain branch brave bread break breathe brief bright bring broken brother brown build burn business busy but button buy
cabin call calm camp can cap capital captain car card care carry case cash cast catch cause cell center chain chair chance change charge chart chase cheap check chest chief child choice choose circle city claim class clean clear climb clock close cloth cloud club coast coat code coin cold collect color combat come comfort command common company compare complete computer condition connect consider contain control cook cool copper copy core corner correct cost could count country couple course court cover craft crash crazy cream create credit crew crime cross crowd crown crush cry cup current curve cut
damage dance danger dare dark data date day dead deal dear death debt decide deep defend degree deliver demand deny depend depth describe desert design desk destroy detail develop device die diet differ dig dinner direct dirt discover dish distance divide dock doctor dog door double doubt down draft drag draw dream dress drift drill drink drive drop dry due dust duty
each ear early earn earth ease east easy eat edge effect effort egg either electric element else empty end enemy energy engine enjoy enough enter entire equal escape even evening event ever every evil exact example except excite exercise exist exit expect expert explain explore express extra eye
face fact fail faint fair faith fall false fame family famous fan far farm fashion fast fat fate father fault favor fear feature feed feel fellow female fence few field fight figure file fill film final find fine finger finish fire firm first fish fit fix flag flame flash flat flavor flight float floor flow flower fly focus fog fold follow food fool foot force foreign forest forget forgive form fortune forward found frame free fresh friend from front fruit fuel full fun fund funny fur future
gain game gap garage garden gas gate gather gear general gentle gift girl give glad glass glory glove glue goal god gold good govern grab grace grade grain grand grant grass grave gray great green greet grey grind grip ground group grow guard guess guest guide guilt gun guy
habit hair half hall hammer hand handle hang happen happy harbor hard harm hat hate have head heal health heap hear heart heat heaven heavy height hell hello help here hero hide high hill hire history hit hobby hold hole holiday home honest honor hook hope horn horse hospital host hot hotel hour house how huge human humor hunger hunt hurry hurt
ice idea ideal ill image imagine impact import improve inch income increase indeed industry inform inner input inside insist instead insurance intend interest into invite iron island issue item
jacket job join joke journey joy judge juice jump junior jury just justice
keen keep kettle key kick kill kind king kiss kitchen knee knife knock know
labor lack ladder lady lake lamp land language large last late laugh launch law lay lead leader leaf league lean learn least leather leave left leg legal lemon lend length less lesson let letter level liberty library license lid lie life lift light like limb limit line link lion lip liquid list listen little live load loan local lock log lone lonely long look loose lord lose loss lost lot loud love lovely low loyal luck lunch
machine mad magic mail main major make male man manage manner many map march mark market marry mass master match mate material matter may meal mean measure meat medal medical meet melt member memory mend mention menu mercy mere merit message metal method middle might mild mile military milk mill mind mine minor minute mirror miss mistake mix model modern moment money monitor month mood moon moral more morning most mother motion motor mount mountain mouse mouth move much mud music must mutual my mystery
nail name narrow nation native natural nature navy near neat neck need needle neighbor neither nerve nest net network never new news next nice night noble nod noise none noon nor normal north nose note nothing notice noun novel now number nurse nut
obey object observe obtain obvious occur ocean odd offer office officer often oil old on once one onion only onto open operate opinion oppose option orange orbit order ordinary organ origin other ought our out outer output outside oven over owe own owner
pace pack page pain paint pair pale pan panel paper parade parent park part partner party pass past paste path patient pattern pause pay peace peak pear pearl pen pencil people pepper perfect perform perhaps period permit person pet phone photo phrase piano pick picture pie piece pig pile pilot pin pine pink pipe pitch pity place plain plan plane planet plant plate play pleasant please pleasure plenty plot plow plug plus pocket poem poet point poison pole police policy polish polite pool poor popular port position positive possess possible post pot potato pound pour powder power practice praise pray prefer prepare presence present preserve press pretend pretty prevent price pride priest primary prince print prior prison private prize probable problem proceed process produce product profit program progress project promise proof proper property propose protect proud prove provide public pull pulse pump punch pupil pure purple purpose push put puzzle
quality quantity quarrel quarter queen quest question quick quiet quit quite
race rack radio rage rail rain raise rally ramp ranch range rank rapid rare rate rather raw ray reach react read ready real reason recall receive recent recipe reckon record recover red reduce refer reflect refuse regard region regret regular reject relate relax release relief rely remain remark remedy remember remind remote remove rent repair repeat replace reply report request require rescue research reserve resist resource respect respond rest result retain retire return reveal revenge reverse review reward rhythm rib ribbon rice rich rid ride ridge rifle right rigid rim ring riot rip ripe rise risk rival river road roar roast rob robe rock rod role roll roof room root rope rose rot rough round route row royal rub rubber rude rug ruin rule run rural rush rust
sack sacred sad saddle safe safety sail saint sake salad salary sale salt same sample sand satisfy sauce save say scale scan scar scarce scare scarf scene scent schedule scheme school science scissors scope score scorn scout scrap scratch scream screen screw sea seal search season seat second secret section sector secure see seed seek seem seize seldom select self sell send senior sense sentence separate series serious serve service session set settle several severe sew shade shadow shake shall shame shape share sharp shave she shed sheep sheet shelf shell shelter shield shift shine ship shirt shock shoe shoot shop shore short shot should shoulder shout shove show shower shut shy sick side siege sigh sight sign signal silence silk silly silver similar simple sin since sing single sink sir sister sit site situation size skate ski skill skin skirt skull sky slab slack slam slap slate slave sleep sleeve slender slice slide slight slim sling slip slope slot slow small smart smash smell smile smoke smooth snake snap sneak snow so soak soap sob social society sock soda sofa soft soil solar soldier sole solid solve some son song soon sore sorry sort soul sound soup sour source south space spade span spare spark speak spear special speech speed spell spend sphere spice spider spike spill spin spirit spit splash split spoil sponsor spoon sport spot spray spread spring spy square squeeze stable stack staff stage stain stair stake stale stalk stall stamp stand standard star stare start starter state station statue status stay steady steak steal steam steel steep steer stem step stereo stick stiff still sting stir stock stomach stone stool stop storage store storm story stove straight strain strand strange strap straw stray stream street strength stress stretch strict stride strike string strip stripe strive stroke strong struck structure struggle stubborn student studio study stuff stumble stun stupid style subject submit subtle succeed success such suck sudden suffer sugar suggest suit sum summer summit sun super supper supply support suppose supreme sure surface surge surgeon surname surpass surplus surprise surround survey survive suspect swallow swamp swan swarm sway swear sweat sweep sweet swell swift swim swing switch sword symbol sympathy system
table tablet tackle tact tail tailor take tale talent talk tall tame tan tank tap tape target tariff task taste tax taxi tea teach team tear tease tech tedious teeth tell temper temple tempt ten tenant tend tender tennis tense tent term terrible test text than thank that theater theft their them theme then theory there therefore these they thick thief thigh thin thing think third thirst thirty this thorn thorough those though thought thread threat three thrill thrive throat throne through throw thrust thumb thunder thus ticket tide tidy tie tiger tight tile till timber time tin tiny tip tire title toad toast tobacco today toe together toil toilet token tomato tomb tone tongue tonight too tool tooth top topic torch torture toss total touch tough tour tow toward towel tower town toy trace track trade tradition traffic tragedy trail train trait traitor tram tramp trance transfer transform trap trash travel tray treasure treat treaty tree tremble trend trial triangle tribe trick trifle trigger trim trip triumph troop trophy trouble truck true trumpet trunk trust truth try tub tube tuck tug tumble tune tunnel turf turkey turn turtle tutor twelve twenty twice twig twin twist two type tyrant
ugly ultimate umbrella unable uncle under understand union unique unit unite unity universe unknown unless unlike until unusual up upon upper upset urban urge urgent us usage use useful usual utmost utter
vacant vacation vague vain valid valley value valve van vanish vapor variety various vary vast vault vegetable vehicle veil vein velocity velvet vendor venture verb verge verify verse version vertical very vessel veteran via vibrate vice victim victory video view vigor village vine violate violent violet violin virtue virus visa visible vision visit visual vital vivid voice void volume vote vow voyage
wade wage wagon waist wait wake walk wall wallet wander want war ward warm warn wash waste watch water wave wax way weak wealth weapon wear weary weather weave web wed wedding wedge weed week weep weigh weight weird welcome weld welfare well west wet whale wharf what wheat wheel when where whether which while whim whip whirl whisper whistle white who whole whom whose why wicked wide widow width wield wife wig wild will willing win wind window wine wing wink winner winter wipe wire wisdom wise wish wit witch with withdraw within without witness wolf woman wonder wood wool word work worker world worm worry worse worship worst worth would wound wrap wreck wrench wrestle wretch wrist write writer wrong
yard yarn year yell yellow yes yesterday yet yield yoke young your youth
zeal zebra zero zinc zone zoo
am is are was were been being do does did done doing get gets got getting gotten
go goes going gone make makes made making take takes took taken taking give gives
gave given say says said tell told ask asked want wants wanted need needs needed
buy buys bought buying sell sells sold selling find finds found finding know knows
knew think thought see saw seen come came use used using work worked working look
looked looking try tried trying leave call called earn earned earning spend spent
pay paid paying fly flies flew flown flying ship shipped bought started starting
fighting repairing refueling mining trading hauling salvaging exploring landing
popular cheapest best most more less better worse first last next rich poor money
credit credits supplies supply starter beginner newbie noob
''';
