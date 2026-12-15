/// The settings and the questions of the form module (brief, section
/// 13.2.16). Pure Dart.
///
/// The data is in `curriculum/music/form.yaml`. [FormConfig.parse]
/// validates the data and gives all the errors in one
/// `MusicDataException`.
library;

import 'dart:math';

import 'module_rules.dart';
import 'music_yaml_reader.dart';
import 'tune.dart';

/// The task types of the form module.
abstract final class FormTasks {
  static const String sameNew = 'same_new';
  static const String whichForm = 'which_form';
  static const String questionAnswer = 'question_answer';
  static const String finishForm = 'finish_form';
  static const String buildForm = 'build_form';

  static const Set<String> all = {
    sameNew,
    whichForm,
    questionAnswer,
    finishForm,
    buildForm,
  };
}

/// The felt shape of a phrase.
enum PhraseShape { circle, square, triangle, diamond }

/// One phrase: a bar of a tune with a shape and a color.
class Phrase {
  const Phrase({
    required this.id,
    required this.shape,
    required this.color,
    required this.notes,
  });

  final String id;
  final PhraseShape shape;
  final int color;
  final Tune notes;

  Phrase withNotes(Tune notes) =>
      Phrase(id: id, shape: shape, color: color, notes: notes);
}

final RegExp _formPattern = RegExp(r'^[a-d]{2,8}$');

/// All the settings of the form module. See `form.yaml`.
class FormConfig {
  const FormConfig({
    required this.adaptive,
    required this.mastery,
    required this.bpm,
    required this.velocity,
    required this.phrases,
    required this.hearSameNew,
    required this.hearSandwich,
    this.hearRondo = const [],
    required this.hearQuestion,
    required this.hearAnswer,
    required this.sameChanges,
    required this.sameRatio,
    required this.formSteps,
    required this.lastEighths,
    required this.questions,
    required this.answers,
    required this.finishForms,
    required this.finishOptions,
    required this.buildSlots,
    required this.buildMinDifferent,
  });

  final AdaptiveRule adaptive;
  final MasteryRule mastery;
  final int bpm;
  final int velocity;
  final List<Phrase> phrases;
  final List<String> hearSameNew;
  final List<String> hearSandwich;

  /// The rondo: the first phrase comes back between new phrases (ABACA).
  final List<String> hearRondo;
  final Tune hearQuestion;
  final Tune hearAnswer;
  final List<int> sameChanges;
  final double sameRatio;
  final List<List<String>> formSteps;
  final List<int> lastEighths;
  final List<Tune> questions;
  final List<Tune> answers;
  final List<String> finishForms;
  final List<int> finishOptions;
  final int buildSlots;
  final int buildMinDifferent;

  /// The phrase with [id], or the first phrase.
  Phrase phrase(String id) =>
      phrases.firstWhere((p) => p.id == id, orElse: () => phrases.first);

  /// Parses and validates the form settings. Throws a
  /// `MusicDataException` with all the errors that it finds.
  static FormConfig parse(String text, {String name = 'form.yaml'}) {
    final r = MusicYamlReader(name);
    final doc = r.load(text);
    final phrases = <Phrase>[];
    for (final (i, m) in r.maps(doc, 'phrases', name, minLength: 3).indexed) {
      final where = 'phrase ${i + 1}';
      final shape = PhraseShape.values
          .where((s) => s.name == m['shape'])
          .firstOrNull;
      if (shape == null) r.error(where, 'unknown shape "${m['shape']}"');
      phrases.add(
        Phrase(
          id: r.id(m, where),
          shape: shape ?? PhraseShape.circle,
          color: r.color(m, where),
          notes: r.tune(m, 'notes', where),
        ),
      );
    }
    final ids = {for (final p in phrases) p.id};
    final hear = r.map(doc, 'hear_it', 'hear_it');
    List<String> phraseIds(String key) {
      final list = r.ids(hear, key, 'hear_it', minLength: 2);
      for (final id in list) {
        if (!ids.contains(id)) r.error('hear_it', 'unknown phrase "$id"');
      }
      return list;
    }

    final tasks = r.map(doc, 'tasks', 'tasks');
    final same = r.map(tasks, 'same_new', 'tasks');
    final which = r.map(tasks, 'which_form', 'tasks');
    final qa = r.map(tasks, 'question_answer', 'tasks');
    final finish = r.map(tasks, 'finish_form', 'tasks');
    final build = r.map(tasks, 'build_form', 'tasks');
    String formWhere(String form) => 'form "$form"';
    bool validForm(Object? form) {
      if (form is! String || !_formPattern.hasMatch(form)) return false;
      final letters = form.split('').toSet().length;
      return letters <= phrases.length;
    }

    final steps = <List<String>>[];
    final rawSteps = which['steps'];
    if (rawSteps is List && rawSteps.isNotEmpty) {
      for (final step in rawSteps) {
        if (step is List && step.length >= 2 && step.every(validForm)) {
          final forms = [for (final f in step) f as String];
          if (forms.toSet().length != forms.length) {
            r.error('which_form', 'the plans of a step must be different');
          }
          steps.add(forms);
        } else {
          r.error(
            'which_form',
            'each step must be a list of 2 plans or '
                'more (letters a to d)',
          );
        }
      }
    } else {
      r.error('which_form', '"steps" must be a list');
    }
    final finishForms = <String>[];
    final rawFinish = finish['forms'];
    if (rawFinish is List && rawFinish.isNotEmpty) {
      for (final f in rawFinish) {
        if (!validForm(f)) {
          r.error('finish_form', 'a plan must be 2 to 8 letters a to d');
          continue;
        }
        final form = f as String;
        if (!form
            .substring(0, form.length - 1)
            .contains(form[form.length - 1])) {
          r.error(formWhere(form), 'the last letter must be an earlier letter');
        }
        finishForms.add(form);
      }
    } else {
      r.error('finish_form', '"forms" must be a list');
    }
    final questions = r.tunes(qa, 'questions', 'question_answer');
    final answers = r.tunes(qa, 'answers', 'question_answer');
    for (final t in answers) {
      if (t.isNotEmpty &&
          questions.any((q) => q.isNotEmpty && q.last.key == t.last.key)) {
        r.error(
          'question_answer',
          'a question and an answer end on the '
              'same note',
        );
      }
    }
    final config = FormConfig(
      adaptive: AdaptiveRule.read(r, doc),
      mastery: MasteryRule.read(r, doc, FormTasks.all),
      bpm: r.integer(doc, 'bpm', name, min: 40, max: 240),
      velocity: r.midi(doc, 'velocity', name),
      phrases: phrases,
      hearSameNew: phraseIds('same_new'),
      hearSandwich: phraseIds('sandwich'),
      hearRondo: phraseIds('rondo'),
      hearQuestion: r.tune(hear, 'question', 'hear_it', minLength: 2),
      hearAnswer: r.tune(hear, 'answer', 'hear_it', minLength: 2),
      sameChanges: r.ints(same, 'changes', 'same_new', max: 8),
      sameRatio: r.number(same, 'same_ratio', 'same_new', max: 1),
      formSteps: steps,
      lastEighths: r.ints(
        qa,
        'last_eighths',
        'question_answer',
        min: 1,
        max: 16,
      ),
      questions: questions,
      answers: answers,
      finishForms: finishForms,
      finishOptions: r.ints(
        finish,
        'options',
        'finish_form',
        min: 2,
        max: max(2, phrases.length),
      ),
      buildSlots: r.integer(build, 'slots', 'build_form', min: 3, max: 8),
      buildMinDifferent: r.integer(
        build,
        'min_different',
        'build_form',
        min: 2,
        max: 4,
      ),
    );
    r.check();
    return config;
  }
}

/// Gives a random different phrase to each letter of [form].
Map<String, Phrase> castForm(String form, List<Phrase> phrases, Random r) {
  final letters = form.split('').toSet().toList()..sort();
  final picked = pickDistinct(phrases, letters.length, r);
  return {for (var i = 0; i < letters.length; i++) letters[i]: picked[i]};
}

/// The phrases of [form] in order.
List<Phrase> formPhrases(String form, Map<String, Phrase> cast) => [
  for (final letter in form.split('')) cast[letter]!,
];

/// A question of "Same or new?". Option 0 is "the same", option 1 is
/// "new".
class SameNewQuestion {
  const SameNewQuestion(this.first, this.second, this.same);

  final Phrase first;
  final Phrase second;
  final bool same;

  int get answer => same ? 0 : 1;
}

/// Makes a question of "Same or new?". A [change] of 0 gives another
/// phrase. A [change] of n changes n notes of the phrase (it keeps its
/// shape, because the child must hear the change).
SameNewQuestion sameNewQuestion(
  List<Phrase> phrases,
  int change,
  double sameRatio,
  Random r,
) {
  final first = phrases[r.nextInt(phrases.length)];
  if (r.nextDouble() < sameRatio) return SameNewQuestion(first, first, true);
  if (change == 0) {
    final others = [
      for (final p in phrases)
        if (p.id != first.id) p,
    ];
    return SameNewQuestion(first, others[r.nextInt(others.length)], false);
  }
  var notes = first.notes;
  final changed = <int>{};
  for (var attempt = 0; changed.length < change && attempt < 50; attempt++) {
    final (index, next) = changeOneNote(notes, 2 + r.nextInt(2), r);
    if (changed.contains(index)) continue;
    changed.add(index);
    notes = next;
  }
  return SameNewQuestion(first, first.withNotes(notes), false);
}

/// A question of "Which plan?".
class FormQuestion {
  const FormQuestion(this.options, this.answer, this.cast);

  final List<String> options;
  final int answer;
  final Map<String, Phrase> cast;

  String get form => options[answer];
}

/// Makes a question of "Which plan?" with the plans of [step].
FormQuestion formQuestion(List<String> step, List<Phrase> phrases, Random r) {
  final options = [...step]..shuffle(r);
  final letters = options.join().split('').toSet().join();
  return FormQuestion(
    options,
    r.nextInt(options.length),
    castForm(letters, phrases, r),
  );
}

/// A question of "Question or answer?". Option 0 is "a question", option
/// 1 is "an answer".
class EndingQuestion {
  const EndingQuestion(this.tune, this.isAnswer);

  final Tune tune;
  final bool isAnswer;

  int get answer => isAnswer ? 1 : 0;
}

/// Makes a question of "Question or answer?". The last note is
/// [lastEighths] long.
EndingQuestion endingQuestion(
  List<Tune> questions,
  List<Tune> answers,
  int lastEighths,
  Random r,
) {
  final isAnswer = r.nextBool();
  final pool = isAnswer ? answers : questions;
  final tune = [...pool[r.nextInt(pool.length)]];
  tune[tune.length - 1] = tune.last.withEighths(lastEighths);
  return EndingQuestion(tune, isAnswer);
}

/// A question of "Finish the song": the plan, its phrases, the phrases to
/// try for the last place, and the index of the correct one.
class FinishFormQuestion {
  const FinishFormQuestion(this.form, this.cast, this.choices, this.answer);

  final String form;
  final Map<String, Phrase> cast;
  final List<Phrase> choices;
  final int answer;

  /// The phrases of the plan without the last one.
  List<Phrase> get start =>
      formPhrases(form.substring(0, form.length - 1), cast);

  /// The phrases of the plan with [choice] in the last place.
  List<Phrase> ending(int choice) => [...start, choices[choice]];
}

/// Makes a question of "Finish the song" with [count] phrases to try.
FinishFormQuestion finishFormQuestion(
  List<String> forms,
  List<Phrase> phrases,
  int count,
  Random r,
) {
  final form = forms[r.nextInt(forms.length)];
  final cast = castForm(form, phrases, r);
  final correct = cast[form[form.length - 1]]!;
  final others = pickDistinct(
    [
      for (final p in phrases)
        if (p.id != correct.id) p,
    ],
    count - 1,
    r,
  );
  final choices = [correct, ...others]..shuffle(r);
  return FinishFormQuestion(form, cast, choices, choices.indexOf(correct));
}

/// The result of the check of "Build a song".
enum BuildFormCheck { ok, empty, ends, contrast }

/// Checks the slots of "Build a song": each slot has a phrase, the first
/// and the last phrases are the same, and the song has [minDifferent]
/// different phrases or more. A value is an index into the phrases, or -1.
BuildFormCheck checkBuildForm(List<int> values, int minDifferent) {
  if (values.any((v) => v < 0)) return BuildFormCheck.empty;
  if (values.first != values.last) return BuildFormCheck.ends;
  if (values.toSet().length < minDifferent) return BuildFormCheck.contrast;
  return BuildFormCheck.ok;
}
