/// Builds and verifies `assets/cryptogram_texts/texts.json` (§13).
///
///   dart run tool/build_cryptogram_corpus.dart
///
/// Every line below is original, written to the generation spec in §13. That is
/// deliberate: original text has no attribution problem and no licence, and
/// unlike a quotation it can be written to fit the constraints exactly rather
/// than hoping a famous line happens to comply.
///
/// The tool is the gate, not the author's good intentions — a line that breaks
/// any rule is reported and dropped rather than shipped.
library;

import 'dart:convert';
import 'dart:io';

import 'package:puzzle_app/games/cryptogram/cryptogram_generator.dart';

/// Original aphorisms, observations and wordplay. No proper nouns anywhere, so
/// the Easy tier's "no proper nouns" rule holds for every tier.
const List<String> sources = [
  'A locked door teaches patience to everyone except the person holding a key.',
  'The quietest room in any house is the one where somebody is thinking hard.',
  'Every map is a confident lie about a landscape that keeps changing shape.',
  'A question asked twice is usually a different question the second time.',
  'The best tool in a workshop is the one you remember buying for something else.',
  'Nothing ages faster than a plan written down on the evening before it starts.',
  'A garden forgives neglect for exactly one season and then begins to argue.',
  'The shortest path between two ideas is rarely the one drawn on the diagram.',
  'People who never lose an argument are usually the ones nobody argues with.',
  'A borrowed book comes home carrying the reading habits of another person.',
  'The weight of a decision is measured long after the decision has been made.',
  'Every clock in an empty house seems to tick a little louder than it should.',
  'A recipe is a story about what worked once for somebody in another kitchen.',
  'The hardest part of learning anything is forgetting what you already knew.',
  'A river never argues with a mountain but it always wins in the end anyway.',
  'Good handwriting is a promise that the writer expected to be read by someone.',
  'The last person to leave a party always knows the most about what happened.',
  'A puzzle you cannot solve is only a puzzle you have not yet looked at sideways.',
  'Silence in a conversation is where most of the actual thinking gets finished.',
  'Every shortcut has a toll booth hidden somewhere further along the same road.',
  'The most useful advice usually arrives about a week later than you wanted it.',
  'A well made chair disappears completely the moment somebody sits down on it.',
  'Old photographs lie about the weather but they are honest about the haircuts.',
  'The sound of rain on a roof is the oldest argument for staying exactly here.',
  'A word repeated often enough begins to sound like a stranger in your mouth.',
  'Every generous person has quietly decided that counting favours is exhausting.',
  'The best fences are the ones both neighbours forgot they agreed to build.',
  'A journey remembered is never quite the journey that was actually taken.',
  'Knowing the name of a bird tells you nothing about how it decides to fly.',
  'The kitchen is the only room where everybody stands even when chairs exist.',
  'A promise kept quietly is worth more than a promise announced very loudly.',
  'Every language has a word that no other language has bothered to invent yet.',
  'The oldest tree in a forest survived by growing slower than all its neighbours.',
  'A stopped clock is right more often than a watch that runs a minute fast.',
  'The trouble with good luck is that it looks exactly like skill from outside.',
  'Everybody thinks they are a patient driver until they are the passenger.',
  'A song you cannot remember the name of will follow you around all afternoon.',
  'The first draft exists only so the second draft has something to argue with.',
  'A house makes different noises depending on who is awake to listen to them.',
  'Nobody has ever finished a jigsaw and wanted to leave it on the table forever.',
  'The person who waters the office plants is holding the whole place together.',
  'A staircase you climb every day becomes invisible until one step goes wrong.',
  'Bread dough is the only thing improved by being ignored for several hours.',
  'The wisest answer to a difficult question often begins with a long pause.',
  'A key that opens nothing is still too heavy to throw away with the rubbish.',
  'Every crowded street has one person walking as though the street were empty.',
  'The difference between a hobby and a job is who gets to decide when to stop.',
  'A cold morning makes philosophers of everybody waiting for the same bus.',
  'Somebody once had to be the first person to try eating a very strange plant.',
  'The library is quiet because everyone inside is listening to somebody else.',
  'A gate left open long enough stops being a gate and becomes a gap in a wall.',
  'The talent for finding lost things belongs to whoever did not lose them.',
  'Every workshop smells like the last thing that went slightly wrong in it.',
  'A long walk turns most problems into a shorter list of smaller problems.',
  'The moon looks bigger near the horizon and nobody is entirely sure why.',
  'A sentence with too many words in it is usually hiding a missing thought.',
  'The neighbour with the loudest opinions has the quietest garden of them all.',
  'Everything mended with care is stronger and uglier than it was originally.',
  'A candle is a very inefficient way of measuring how long a conversation was.',
  'The best directions include one landmark that has not existed for a decade.',
  'A tune whistled badly is still recognisable to everyone within earshot.',
  'The last slice of anything belongs to whoever asks about it least often.',
  'A ladder is the only furniture that everybody agrees should be borrowed.',
  'Every family has one drawer that no reasonable person would open on purpose.',
  'The trick to carrying something heavy is knowing where you plan to put it.',
  'A shadow proves the light is coming from somewhere you forgot to look at.',
  'Nobody folds a map the way it was folded when they first unfolded it.',
  'The oldest joke in any workplace is still funny to whoever started it.',
  'A window facing north gives the most honest light for looking at colours.',
  'The reason mountains look close is that nothing near them is very large.',
  'A conversation about the weather is never actually about the weather.',
  'Every good teacher was once thoroughly confused by the thing they teach.',
  'A stone skipped across water is a brief argument with the surface tension.',
  'The best soup is made from whatever was about to become slightly too old.',
  'A path worn across grass is the honest opinion of everybody who walked it.',
  'Nothing sharpens memory like needing to describe a room you have left.',
  'The strongest knot is the one you can also untie without a sharp knife.',
  'A quiet person in a meeting is either bored or about to change everything.',
  'Every antique was once somebody complaining about the price of new things.',
  'The hardest word to read aloud is the one you have only ever seen written.',
  'A well aimed question does more damage than an entire hour of shouting.',
  'The floor of a forest is busier than the branches anybody looks up at.',
  'A drawer that sticks in summer will slide open perfectly by late autumn.',
  'Everyone owns at least one tool bought for a job never actually attempted.',
  'The last light of an evening makes ordinary buildings look briefly important.',
  'A bicycle left outside overnight learns something new about the weather.',
  'Nobody remembers the middle of a long journey but everybody argues about it.',
  'The smell of a bakery travels further than any advertisement ever written.',
  'A promise made on a good day should be checked again on an ordinary one.',
  'Every river has a name upstream that nobody downstream has ever heard.',
  'The person reading the instructions aloud is rarely the person holding them.',
  'A pile of firewood is a very slow argument in favour of planning ahead.',
  'The corner shop knows more about the street than the street knows itself.',
  'A whisper carries further in a quiet room than a shout does in a busy one.',
  'Everything looks solvable at the beginning and again just before the end.',
  'The best chair in any house belongs to whichever animal found it first.',
  'A closed notebook contains more possibilities than an open one ever will.',
  'Nobody untangles a long cord without inventing at least one brand new word.',
  'The wind gets its personality entirely from whatever it happens to blow past.',
  'A cup of tea gone cold is a very accurate record of a good conversation.',
  'Every honest apology contains at least one sentence nobody wanted to say.',
  'The steadiest hand in the room belongs to whoever is not being watched.',
  'A road built straight across a valley never lasts as long as one that bends.',
  'Somebody has to make the first mistake before anybody learns the rule.',
  'The lock on a garden shed is mostly there to remind you where you keep things.',
  'A crowded shelf is a much better argument than an entirely empty one.',
  'Every well swept floor is somebody quietly deciding the day will be alright.',
  'The difference between noise and music is whoever gets to choose the volume.',
  'A pencil beats a keyboard whenever the thought is not finished being thought.',
  'Nothing looks quite as abandoned as a swing moving with nobody sitting on it.',
  'The best bridge is the one nobody notices while they are walking across it.',
  'A well told story leaves out more than a badly told story ever includes.',
  'Every heavy door teaches somebody the exact angle at which it swings shut.',
  'The kettle is the only appliance that announces its own success out loud.',
  'A garden wall is a conversation between two people who never quite meet.',
  'Nobody sharpens a knife because they need it sharper than it already is.',
  'The oldest building on a street is usually the one holding the corner up.',
  'A letter written and never sent still changes the person who wrote it.',
  'Everything that folds flat was designed by somebody who moved house often.',
  'The quietest hour of a city is the one nobody has ever agreed to name.',
  'A borrowed umbrella never returns home in the same condition it departed.',
  'Every locked room puzzle has a window that somebody forgot to mention.',
  'The best measurement is the one taken twice by two different people.',
  'A rope coiled properly is a favour done for whoever needs it in a hurry.',
  'Nobody notices good lighting but everybody complains about the bad kind.',
  'The path of least resistance eventually becomes the path everybody takes.',
  'A room full of clocks is a room where nobody agrees what time it really is.',
  'Every good hiding place was discovered by somebody looking for something else.',
  'The trouble with a shortcut is that it works exactly once before it spreads.',
  'A wall covered in ivy is losing an argument it agreed to have years ago.',
  'Somebody always knows where the spare key is and it is never who you expect.',
  'The last page of a notebook is the hardest one anybody ever writes on.',
  'A good fire needs less wood and more patience than most people believe.',
  'Every marketplace has a stall selling something nobody can quite identify.',
  'The width of a footpath is decided by how friendly the town wants to be.',
  'A shed roof teaches more about rain than any amount of watching the sky.',
  'Nothing sounds emptier than a house where the furniture has just left.',
  'The best knot for a swing is the one checked by somebody who worries.',
  'A long queue is a compliment nobody in the queue wants to be paying.',
  'Every kitchen drawer eventually becomes a museum of forgotten intentions.',
  'The strongest opinions about a road belong to people who never drive it.',
  'A bell rung once is a question and a bell rung twice is an instruction.',
  'Nobody arranges a bookshelf without reading at least two of the books.',
  'The finest chairs are the ones repaired more often than they were used.',
  'A puddle reflects the sky more honestly than the sky reflects anything.',
  'Every good workshop has a jar of screws that belong to nothing at all.',
  'The hour before a journey is longer than the first hour of the journey.',
  'A garden gate that squeaks is doing half the work of a guard dog nicely.',
  'Somebody built the first staircase without knowing anybody would climb it.',
  'The quietest argument in a house is the one about where things belong.',
  'A worn doorstep is the most honest visitor book any building ever keeps.',
  'Everything urgent looks smaller from the far side of a decent night sleep.',
  'The best pocket is the one you check twice before leaving any building.',
  'A field left alone for one summer forgets it was ever a field at all.',
  'Nobody has ever hung a picture straight on the very first attempt made.',
  'The oldest tool in the drawer is usually the one still doing its job.',
  'A conversation held while walking goes further than one held sitting down.',
  'Every abandoned nest is a small compliment paid to a nearby hedge or tree.',
  'The shape of a hill is an argument between weather and whatever is under it.',
  'A chimney tells the whole street exactly how the evening is going indoors.',
  'Nothing improves a room faster than moving one heavy thing somewhere else.',
  'The best question in any meeting is the one somebody asks apologetically.',
  'A wooden spoon outlives every other object bought in the same afternoon.',
  'Every quiet street has one gate that everybody uses and nobody owns.',
  'The last warm day of a year is never recognised until it is well past.',
  'A pattern noticed once cannot be unnoticed for the rest of the afternoon.',
  'Somebody decided which side of the road everybody would agree to drive on.',
  'The heaviest luggage contains the things you were least likely to need.',
  'A hedge cut straight is a promise the gardener may come to regret later.',
  'Every workshop floor holds one washer that will be needed within a month.',
  'The best view from a window is the one you stop noticing after a week.',
  'A well laid table changes how a meal tastes before anybody has eaten.',
  'Nothing measures a friendship like helping somebody move heavy furniture.',
  'The quietest kind of courage is starting something you might not finish.',
  'A clock that chimes wrong becomes the most reliable thing in a household.',
  'Every path through a wood was first walked by an animal with better sense.',
  'The colour of a door says more about a street than the door itself does.',
  'A book left face down open is a promise to return before the day ends.',
  'Somebody has to decide when a building stops being new and becomes old.',
  'The best repairs are visible because whoever made them was not ashamed.',
  'A pile of leaves is autumn asking whether anybody feels like being young.',
  'Every good bread crust is an argument for waiting longer than you wanted.',
  'The most crowded shelf in a house is the one nearest the front door.',
  'A window left open changes the sound of a room more than the temperature.',
  'Nobody agrees where a garden ends but everybody knows where it begins.',
  'The oldest wall on a farm was built by somebody clearing a single field.',
  'A well worn handle shows exactly how everybody before you held the thing.',
  'Every honest workshop is untidy in a way that only makes sense to one person.',
  'The first frost settles the argument about whether summer is really over.',
  'A quiet engine is the loudest possible compliment to whoever built it.',
  'Nothing teaches geometry faster than carrying a table through a doorway.',
  'The best evenings are the ones nobody thought to make any plans about.',
  'A drawer full of keys is a house remembering every door it ever had.',
  'Every long wall has a gate somewhere that somebody swears was always there.',
  'The sound of a distant train makes any town feel slightly larger at night.',
  'A well made pocket knife becomes an argument for carrying fewer things.',
  'Somebody put the first bench beside the first path and improved both.',
  'The trouble with tidy handwriting is that it hides how fast you were.',
  'A cold kitchen in the morning is a promise about the rest of the day.',
  'Every good hedge was planted by somebody who never sat in its shade.',
  'The quietest shop on a street usually has the thing you actually needed.',
  'A ladder against a wall changes what everybody thinks about the building.',
  'Nothing else in a house works as hard for as long as the front doorstep.',
  'The best walking stick is the one chosen from a hedge on the way out.',
  'A room lit by one lamp is a smaller and much more agreeable room.',
  'Every roof learns the shape of the wind that blows across it most often.',
  'The last thing packed is always the first thing needed on arrival.',
  'A garden in winter shows you exactly how it was designed years ago.',
  'Nobody polishes a floor for themselves alone and everybody knows why.',
  'The strongest coffee in a house is made by whoever slept the worst.',
  'A note left on a table carries more weight than the same words spoken.',
  'Every well used map develops a fold precisely where the trouble starts.',
];

Future<void> main() async {
  final gen = CryptogramGenerator(loadCorpus: () async => '[]');

  final clean = <String>[];
  final problems = <String, List<String>>{};

  for (final raw in sources) {
    final text = raw.trim();
    final issues = CryptogramGenerator.textProblems(text);
    if (issues.isNotEmpty) {
      problems[text] = issues;
      continue;
    }
    clean.add(text);
  }

  // Split by length into equal thirds rather than fixed character bands, so
  // every tier is filled no matter how the lines happened to come out.
  final assigned = CryptogramGenerator.assignTiers(clean);
  final accepted = <Map<String, dynamic>>[
    for (var i = 0; i < assigned.length; i++)
      {
        'id': 'o${i.toString().padLeft(4, '0')}',
        'text': assigned[i]['text'],
        'tier': assigned[i]['tier'],
        'source': 'original',
      },
  ];

  stdout.writeln('accepted ${accepted.length} of ${sources.length}');
  if (problems.isNotEmpty) {
    stdout.writeln('rejected:');
    problems.forEach((text, issues) {
      stdout.writeln('  ${issues.join('; ')}');
      stdout.writeln('    "$text"');
    });
  }

  final byTier = <String, int>{};
  for (final entry in accepted) {
    final tier = entry['tier'] as String;
    byTier[tier] = (byTier[tier] ?? 0) + 1;
  }
  stdout.writeln('by tier: $byTier');

  for (final tier in gen.tiers) {
    final have = byTier[tier.id] ?? 0;
    if (have < tier.levelCount) {
      stderr.writeln('FAIL ${tier.id}: $have texts for ${tier.levelCount} '
          'levels. Every level needs its own text.');
      exitCode = 1;
    }
  }

  final file = File('assets/cryptogram_texts/texts.json');
  await file.parent.create(recursive: true);
  await file.writeAsString(
    '${const JsonEncoder.withIndent('  ').convert(accepted)}\n',
  );
  stdout.writeln('wrote ${file.path}');
}
